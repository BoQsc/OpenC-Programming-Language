import system.memory;
import system.process;
import system.text;

// Every child starts suspended, enters a KILL_ON_JOB_CLOSE job, then resumes.
// Parent pipe endpoints use PIPE_NOWAIT: even a non-reading program cannot
// block either UI. Input is queued with a fixed 256 KiB cap and retried.
struct Sh28Child {
    usize process; usize job; usize input; usize output; usize pty;
    usize control_thread; ptr byte control_data;
    Sh28Bytes pending; Sh28Bytes read; usize input_at; usize exit_code;
    usize exit_seen;
    bool running; bool eof; bool cancelled; bool failed;
}
unsafe Sh28Child sh28_child() {
    return Sh28Child{process = 0, job = 0, input = 0, output = 0, pty = 0, control_thread = 0, control_data = null,
        pending = sh28_bytes(262144), read = sh28_bytes(65536), input_at = 0,
        exit_code = 0, exit_seen = 0, running = false, eof = false, cancelled = false, failed = false};
}
unsafe void sh28_child_cancel(ref Sh28Host h, ref Sh28Child child) {
    if child.job != 0 { sh28_os(h, 23, child.job, 130, 0, 0, 0, 0); }
    child.cancelled = true;
}
unsafe void sh28_child_close(ref Sh28Host h, ref Sh28Child child) {
    if child.running { sh28_child_cancel(h, child); }
    sh28_close(h, child.job); child.job = 0;
    sh28_close(h, child.input); child.input = 0;
    sh28_close(h, child.process); child.process = 0;
    // ClosePseudoConsole may synchronously flush. Closing the read endpoint
    // first breaks its writer so an unread full buffer cannot deadlock close.
    sh28_close(h, child.output); child.output = 0;
    if child.pty != 0 {
        if child.control_thread != 0 { memory.store_usize(child.control_data + 24, 1); }
        else { sh28_os(h, 19, child.pty, 0, 0, 0, 0, 0); }
        child.pty = 0;
    }
    sh28_terminal_control_reap(h, child);
    usize tries = 0;
    while child.control_thread != 0 && tries < 10 {
        sh28_os(h, 9, 1, 0, 0, 0, 0, 0); sh28_terminal_control_reap(h, child); tries = tries + 1;
    }
    child.running = false; sh28_clear(child.pending); child.input_at = 0;
}
unsafe void sh28_child_free(ref Sh28Host h, ref Sh28Child child) {
    sh28_child_close(h, child); sh28_free(child.pending); sh28_free(child.read);
}
unsafe void sh28_quote(ref Sh28Bytes command, text value) {
    // CommandLineToArgvW-compatible quoting, including trailing backslashes.
    sh28_put(command, "\""); usize i = 0; usize slashes = 0;
    while i < text.byte_length(value) {
        u8 b = sh28_byte(value, i); i = i + 1;
        if b == 92 { slashes = slashes + 1; }
        else {
            usize copies = slashes; if b == 34 { copies = copies * 2 + 1; }
            while copies > 0 { sh28_octet(command, 92); copies = copies - 1; }
            sh28_octet(command, b); slashes = 0;
        }
    }
    slashes = slashes * 2; while slashes > 0 { sh28_octet(command, 92); slashes = slashes - 1; }
    sh28_put(command, "\"");
}
unsafe bool sh28_pipe(ref Sh28Host h, bool input, ref usize parent, ref usize child, ptr byte security) {
    Sh28Bytes name = sh28_bytes(256); sh28_put(name, "\\\\.\\pipe\\openc-sh28-");
    sh28_number(name, sh28_os(h, 26, 0, 0, 0, 0, 0, 0)); sh28_put(name, "-");
    sh28_number(name, sh28_os(h, 27, 0, 0, 0, 0, 0, 0)); sh28_put(name, "-");
    h.pipe_serial = h.pipe_serial + 1; sh28_number(name, h.pipe_serial);
    if input { sh28_put(name, "-in"); } else { sh28_put(name, "-out"); }
    Sh28Bytes wide = sh28_wide(sh28_view(name)); sh28_free(name);
    usize access = 1; usize client_access = 1073741824;
    if input { access = 2; client_access = 2147483648; }
    parent = sh28_os12(h, 10, sh28_address(wide.data), access | 524288, 1, 1, 65536, 65536, 0, 0, 0, 0, 0, 0);
    if cast(usize, parent) == ~cast(usize, 0) || cast(usize, parent) == 0 { sh28_free(wide); parent = 0; return false; }
    child = sh28_os12(h, 11, sh28_address(wide.data), client_access, 0, sh28_address(security), 3, 0, 0, 0, 0, 0, 0, 0);
    sh28_free(wide);
    if cast(usize, child) == ~cast(usize, 0) || cast(usize, child) == 0 { sh28_close(h, cast(usize, parent)); parent = 0; child = 0; return false; }
    sh28_os(h, 12, cast(usize, parent), 0, 0, 0, 0, 0); return true;
}
unsafe bool sh28_child_start(ref Sh28Host h, ref Sh28Child child, text command, bool terminal, usize cols, usize rows) {
    return sh28_child_start_environment(h, child, command, terminal, cols, rows, 0);
}
unsafe bool sh28_child_start_environment(ref Sh28Host h, ref Sh28Child child, text command, bool terminal, usize cols, usize rows, usize environment) {
    sh28_child_close(h, child); child.failed = false; child.eof = false; child.cancelled = false; child.exit_seen = 0;
    if child.control_thread != 0 { child.failed = true; return false; }
    ptr byte setup = memory.alloc(1024); scope memory.free(setup); sh28_workbench_zero(setup, 1024);
    sh28_u32(setup, 0, 24); sh28_u32(setup, 16, 1);
    usize child_in = 0; usize child_out = 0;
    if !sh28_pipe(h, true, child.input, child_in, setup) { child.failed = true; return false; }
    if !sh28_pipe(h, false, child.output, child_out, setup) { sh28_close(h, child_in); sh28_child_close(h, child); child.failed = true; return false; }
    bool okay = true;
    if terminal {
        usize result = sh28_os(h, 17, cols | (rows << 16), child_in, child_out, 0, sh28_address(setup + 32), 0);
        if cast(u32, result) != 0 { okay = false; }
        child.pty = memory.load_usize(setup + 32);
    }
    // Query and allocate exactly one process attribute.
    sh28_os(h, 14, 0, 1, 0, sh28_address(setup + 40), 0, 0);
    usize attribute_size = memory.load_usize(setup + 40);
    if attribute_size == 0 || attribute_size > 65536 { okay = false; attribute_size = 128; }
    ptr byte attributes = memory.alloc(attribute_size); scope memory.free(attributes); sh28_workbench_zero(attributes, attribute_size);
    bool initialized = sh28_os(h, 14, sh28_address(attributes), 1, 0, sh28_address(setup + 40), 0, 0) != 0;
    if !initialized { okay = false; }
    if initialized {
        usize attr = 131074; usize value = sh28_address(setup + 48); usize bytes = 16;
        memory.store_usize(setup + 48, child_in); memory.store_usize(setup + 56, child_out);
        if terminal { attr = 131094; value = child.pty; bytes = 8; }
        if sh28_os12(h, 15, sh28_address(attributes), 0, attr, value, bytes, 0, 0, 0, 0, 0, 0, 0) == 0 { okay = false; }
    }
    child.job = sh28_os(h, 20, 0, 0, 0, 0, 0, 0);
    sh28_u32(setup, 144, 8192);
    if child.job == 0 || sh28_os(h, 21, child.job, 9, sh28_address(setup + 128), 144, 0, 0) == 0 { okay = false; }
    sh28_u32(setup, 320, 112); memory.store_usize(setup + 320 + 104, sh28_address(attributes));
    // Explicit null standard handles prevent Windows copying a redirected
    // parent's handles into a ConPTY child (microsoft/terminal #11276).
    sh28_u32(setup, 380, 256);
    usize flags = 524292; usize inherit = 0;
    if !terminal {
        flags = flags | 134217728; inherit = 1; sh28_u32(setup, 380, 256);
        memory.store_usize(setup + 320 + 80, child_in); memory.store_usize(setup + 320 + 88, child_out); memory.store_usize(setup + 320 + 96, child_out);
    }
    if environment != 0 { flags = flags | 1024; }
    Sh28Bytes wide_command = sh28_wide(command);
    if okay {
        okay = sh28_os12(h, 13, 0, sh28_address(wide_command.data), 0, 0, inherit, flags, environment, 0, sh28_address(setup + 320), sh28_address(setup + 448), 0, 0) != 0;
    }
    sh28_free(wide_command);
    if initialized { sh28_os(h, 16, sh28_address(attributes), 0, 0, 0, 0, 0); }
    sh28_close(h, child_in); sh28_close(h, child_out);
    if okay {
        child.process = memory.load_usize(setup + 448); usize thread = memory.load_usize(setup + 456);
        if sh28_os(h, 22, child.job, child.process, 0, 0, 0, 0) == 0 {
            sh28_os(h, 57, child.process, 1, 0, 0, 0, 0); okay = false;
        } else { sh28_os(h, 24, thread, 0, 0, 0, 0, 0); }
        sh28_close(h, thread);
    }
    if !okay { sh28_child_close(h, child); child.failed = true; return false; }
    child.running = true; child.exit_code = 259;
    if terminal { sh28_terminal_control_start(h, child); }
    return true;
}
unsafe i32 sh28_snippet_environment_order(ptr byte entry) {
    text prefix = "OPENC_INTERNAL_SNIPPET_";
    usize index = 0;
    while index < text.byte_length(prefix) {
        usize value = sh28_read16(entry, index * 2);
        if value >= 97 && value <= 122 { value = value - 32; }
        usize expected = cast(usize, sh28_byte(prefix, index));
        if value < expected { return -1; }
        if value > expected { return 1; }
        index = index + 1;
    }
    return 0;
}
unsafe void sh28_snippet_environment_value(ref Sh28Bytes environment, text name, text value) {
    Sh28Bytes entry = sh28_bytes(text.byte_length(name) + text.byte_length(value) + 2);
    sh28_put(entry, name); sh28_put(entry, "="); sh28_put(entry, value);
    Sh28Bytes wide = sh28_wide(sh28_view(entry)); sh28_free(entry);
    if !wide.ok { environment.ok = false; }
    usize index = 0;
    while index < wide.length { sh28_octet(environment, cast(u8, *(wide.data + index))); index = index + 1; }
    sh28_free(wide);
}
unsafe bool sh28_snippet_start(ref Sh28Host h, ref Sh28Child child, text source, usize cols, usize rows) {
    sh28_host_bind(h, 212, "kernel32.dll", "GetEnvironmentStringsW");
    sh28_host_bind(h, 213, "kernel32.dll", "FreeEnvironmentStringsW");
    sh28_host_bind(h, 214, "kernel32.dll", "GetSystemDirectoryW");
    ptr byte inherited = sh28_pointer(sh28_os(h, 212, 0, 0, 0, 0, 0, 0));
    if inherited == null { return false; }
    Sh28Bytes environment = sh28_bytes(262144);
    usize offset = 0; bool inserted = false;
    while offset < 262140 && sh28_read16(inherited, offset) != 0 {
        usize start = offset;
        while offset < 262140 && sh28_read16(inherited, offset) != 0 { offset = offset + 2; }
        if offset >= 262140 { environment.ok = false; break; }
        offset = offset + 2;
        i32 order = sh28_snippet_environment_order(inherited + start);
        if !inserted && order > 0 {
            sh28_snippet_environment_value(environment, "OPENC_INTERNAL_SNIPPET_EXE", process.executable_path());
            sh28_snippet_environment_value(environment, "OPENC_INTERNAL_SNIPPET_FILE", source);
            inserted = true;
        }
        if order != 0 {
            while start < offset { sh28_octet(environment, cast(u8, *(inherited + start))); start = start + 1; }
        }
    }
    if offset >= 262140 { environment.ok = false; }
    sh28_os(h, 213, sh28_address(inherited), 0, 0, 0, 0, 0);
    if !inserted {
        sh28_snippet_environment_value(environment, "OPENC_INTERNAL_SNIPPET_EXE", process.executable_path());
        sh28_snippet_environment_value(environment, "OPENC_INTERNAL_SNIPPET_FILE", source);
    }
    sh28_octet(environment, 0); sh28_octet(environment, 0);
    ptr byte system = memory.alloc(65536);
    if system == null { sh28_free(environment); return false; }
    usize units = sh28_os(h, 214, sh28_address(system), 32768, 0, 0, 0, 0);
    Sh28Bytes broker = sh28_bytes(131072);
    if units == 0 || units >= 32768 { broker.ok = false; }
    else { sh28_from_wide(broker, system, units); sh28_put(broker, "\\cmd.exe"); }
    memory.free(system);
    Sh28Bytes command = sh28_bytes(131072); sh28_quote(command, sh28_view(broker));
    sh28_put(command, " /d /q /v:off /s /c \"\"%OPENC_INTERNAL_SNIPPET_EXE%\" --sh28-run-snippet \"%OPENC_INTERNAL_SNIPPET_FILE%\"\"");
    bool started = false;
    if environment.ok && broker.ok && command.ok {
        started = sh28_child_start_environment(h, child, sh28_view(command), true, cols, rows, sh28_address(environment.data));
    }
    sh28_free(command); sh28_free(broker); sh28_free(environment);
    return started;
}
unsafe bool sh28_child_input(ref Sh28Child child, text input) {
    if !child.running || child.input == 0 { return false; }
    if child.input_at == child.pending.length { sh28_clear(child.pending); child.input_at = 0; }
    usize n = text.byte_length(input); if n > child.pending.capacity - child.pending.length { return false; }
    sh28_put(child.pending, input); return true;
}
unsafe void sh28_child_eof(ref Sh28Host h, ref Sh28Child child) {
    if child.input_at != child.pending.length { child.eof = true; return; }
    sh28_close(h, child.input); child.input = 0; child.eof = true;
}
unsafe void sh28_child_tick(ref Sh28Host h, ref Sh28Child child) {
    sh28_terminal_control_reap(h, child); sh28_clear(child.read); if child.process == 0 { return; }
    usize budget = 65536;
    while budget > 0 && child.output != 0 {
        sh28_workbench_zero(h.scratch, 16);
        if sh28_os(h, 6, child.output, 0, 0, 0, sh28_address(h.scratch), 0) == 0 { break; }
        usize available = sh28_read32(h.scratch, 0); if available == 0 { break; } if available > budget { available = budget; }
        if sh28_os(h, 4, child.output, sh28_address(child.read.data + child.read.length), available, sh28_address(h.scratch + 8), 0, 0) == 0 { break; }
        usize count = sh28_read32(h.scratch, 8); if count == 0 { break; }
        child.read.length = child.read.length + count; budget = budget - count;
    }
    if child.input != 0 && child.input_at < child.pending.length {
        usize count = child.pending.length - child.input_at; if count > 4096 { count = 4096; }
        sh28_workbench_zero(h.scratch, 8);
        sh28_os(h, 5, child.input, sh28_address(child.pending.data + child.input_at), count, sh28_address(h.scratch), 0, 0);
        child.input_at = child.input_at + sh28_read32(h.scratch, 0);
    }
    if child.eof && child.input_at == child.pending.length && child.input != 0 { sh28_child_eof(h, child); }
    sh28_workbench_zero(h.scratch, 8);
    if sh28_os(h, 25, child.process, sh28_address(h.scratch), 0, 0, 0, 0) != 0 {
        child.exit_code = sh28_read32(h.scratch, 0);
        // 259 is also a legal program exit code. The wait state, rather than
        // the STILL_ACTIVE numeric value, decides whether the process lives.
        child.running = sh28_os(h, 81, child.process, 0, 0, 0, 0, 0) == 258;
        if !child.running && child.control_thread != 0 {
            // Close on the control thread while this event loop continues to
            // drain ConPTY's final asynchronous output. Process exit alone
            // does not mean the terminal has flushed its last bytes.
            memory.store_usize(child.control_data + 24, 1); child.pty = 0; child.running = true;
        } else if !child.running && child.pty != 0 {
            // Old bootstrap seeds have no terminal callback hook. Preserve a
            // drain grace period for focused tests; shipping uses the thread.
            usize now = sh28_os(h, 27, 0, 0, 0, 0, 0, 0);
            if child.exit_seen == 0 { child.exit_seen = now; }
            if now - child.exit_seen < 100 { child.running = true; }
        }
        if !child.running && child.output != 0 {
            sh28_workbench_zero(h.scratch, 8);
            if sh28_os(h, 6, child.output, 0, 0, 0, sh28_address(h.scratch), 0) != 0 && sh28_read32(h.scratch, 0) > 0 {
                child.running = true; // drain every final byte before completion
            }
        }
    }
}
unsafe void sh28_child_resize(ref Sh28Host h, ref Sh28Child child, usize cols, usize rows) {
    if child.pty != 0 && child.running {
        if child.control_thread != 0 {
            memory.store_usize(child.control_data + 16, cols | (rows << 16));
            memory.store_usize(child.control_data + 8, 1);
        } else { sh28_os(h, 18, child.pty, cols | (rows << 16), 0, 0, 0, 0); }
    }
}
