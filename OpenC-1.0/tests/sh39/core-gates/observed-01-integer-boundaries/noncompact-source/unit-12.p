import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh39LifetimeRelay {
    usize library; usize memory_api; usize job_api; usize child; usize thread;
    usize input; usize input_child; usize output; usize output_child; usize errors; usize errors_child;
    usize output_file; usize errors_file; usize journal_file;
    ptr byte scratch; ptr byte arguments; ptr byte setup;
    DBuffer stdout; DBuffer stderr; DBuffer checkpoints;
    usize stdout_written; usize stderr_written; usize completed; usize worker_exit;
    bool relay_in_job; bool worker_in_job; bool output_closed; bool errors_closed; bool exited;
}

unsafe Sh39LifetimeRelay sh39_lifetime_relay_create() {
    Sh39LifetimeRelay result = Sh39LifetimeRelay{library = 0, memory_api = 0, job_api = 0, child = 0, thread = 0,
        input = 0, input_child = 0, output = 0, output_child = 0, errors = 0, errors_child = 0,
        output_file = 0, errors_file = 0, journal_file = 0,
        scratch = memory.alloc(65536), arguments = memory.alloc(48), setup = memory.alloc(512),
        stdout = d_buffer_create(4194305), stderr = d_buffer_create(4194305), checkpoints = d_buffer_create(524288),
        stdout_written = 0, stderr_written = 0, completed = 0, worker_exit = 0,
        relay_in_job = false, worker_in_job = false, output_closed = false, errors_closed = false, exited = false};
    d_put_byte(result.checkpoints, 91); return result;
}

unsafe void sh39_lifetime_relay_destroy(ptr byte owner) {
    ref Sh39LifetimeRelay relay = *reinterpret(ptr Sh39LifetimeRelay, owner);
    if relay.child != 0 && !relay.exited { sh39_capture_kill_root(relay.child, 90); sh39_capture_wait(relay.child, 5000); }
    sh39_capture_close_handle(relay.input); sh39_capture_close_handle(relay.input_child);
    sh39_capture_close_handle(relay.output); sh39_capture_close_handle(relay.output_child);
    sh39_capture_close_handle(relay.errors); sh39_capture_close_handle(relay.errors_child);
    sh39_capture_close_handle(relay.thread); sh39_capture_close_handle(relay.child);
    sh39_capture_close_handle(relay.output_file); sh39_capture_close_handle(relay.errors_file); sh39_capture_close_handle(relay.journal_file);
    if relay.library != 0 { sh28_platform_library_close(relay.library); }
    memory.free(relay.scratch); memory.free(relay.arguments); memory.free(relay.setup);
    d_buffer_destroy(relay.stdout); d_buffer_destroy(relay.stderr); d_buffer_destroy(relay.checkpoints);
}

unsafe bool sh39_lifetime_relay_write(usize handle, ptr byte data, usize length) {
    usize cursor = 0;
    while cursor < length {
        usize count = length - cursor; if count > 65536 { count = 65536; } u32 written = 0;
        if sh39_capture_write(handle, data + cursor, cast(u32, count), &written, null) == 0 || written == 0 || written > count { return false; }
        cursor = cursor + written;
    }
    return true;
}

unsafe usize sh39_lifetime_relay_file(text filename) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return 0; } scope memory.free(wide);
    usize handle = sh39_capture_open(wide, 1073741824, 1, null, 1, 128, 0);
    if handle == ~cast(usize, 0) { return 0; } return handle;
}

unsafe bool sh39_lifetime_relay_in_job(ref Sh39LifetimeRelay relay, usize process_handle) {
    sh28_u32(relay.setup, 496, 0); memory.store_usize(relay.arguments, process_handle); memory.store_usize(relay.arguments + 8, 0);
    memory.store_usize(relay.arguments + 16, sh28_address(relay.setup + 496));
    return sh39_capture_call(relay.job_api, relay.arguments, 3) != 0 && memory.load_usize(relay.setup + 496) != 0;
}

unsafe bool sh39_lifetime_relay_start(ref Sh39LifetimeRelay relay, text compiler, text directory) {
    if relay.scratch == null || relay.arguments == null || relay.setup == null || !relay.stdout.ok || !relay.stderr.ok || !relay.checkpoints.ok { return false; }
    usize cursor = 0; while cursor < 512 { *(relay.setup + cursor) = cast(byte, 0); cursor = cursor + 1; }
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library); if !opened.ok { return false; } relay.library = library;
    usize memory_api; status memory_found = sh28_platform_symbol(library, "K32GetProcessMemoryInfo", out memory_api); if !memory_found.ok { return false; } relay.memory_api = memory_api;
    usize job_api; status job_found = sh28_platform_symbol(library, "IsProcessInJob", out job_api); if !job_found.ok { return false; } relay.job_api = job_api;
    relay.relay_in_job = sh39_lifetime_relay_in_job(relay, ~cast(usize, 0)); if !relay.relay_in_job { return false; }
    relay.output_file = sh39_lifetime_relay_file(sh39_library_join(directory, "worker-stdout.bin"));
    relay.errors_file = sh39_lifetime_relay_file(sh39_library_join(directory, "worker-stderr.bin"));
    relay.journal_file = sh39_lifetime_relay_file(sh39_library_join(directory, "checkpoints.jsonl"));
    if relay.output_file == 0 || relay.errors_file == 0 || relay.journal_file == 0 { return false; }
    sh28_u32(relay.setup, 0, 24); sh28_u32(relay.setup, 16, 1);
    if sh39_capture_pipe(&relay.input_child, &relay.input, relay.setup, 16384) == 0 || sh39_capture_inherit(relay.input, 1, 0) == 0 { return false; }
    if sh39_capture_pipe(&relay.output, &relay.output_child, relay.setup, 16384) == 0 || sh39_capture_inherit(relay.output, 1, 0) == 0 { return false; }
    if sh39_capture_pipe(&relay.errors, &relay.errors_child, relay.setup, 16384) == 0 || sh39_capture_inherit(relay.errors, 1, 0) == 0 { return false; }
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, compiler); d_put(command, " --sh28-session-worker");
    ptr byte wide = sh28_platform_utf16(d_buffer_text(command)); d_buffer_destroy(command); if wide == null { return false; } scope memory.free(wide);
    ptr byte cwd = sh28_platform_utf16(directory); if cwd == null { return false; } scope memory.free(cwd);
    ptr byte startup = relay.setup + 32; ptr byte information = relay.setup + 144;
    sh28_u32(startup, 0, 104); sh28_u32(startup, 60, 256);
    memory.store_usize(startup + 80, relay.input_child); memory.store_usize(startup + 88, relay.output_child); memory.store_usize(startup + 96, relay.errors_child);
    i32 created = sh39_capture_create_process(null, wide, null, null, 1, 134217728, null, cwd, startup, information);
    sh39_capture_close_handle(relay.input_child); relay.input_child = 0; sh39_capture_close_handle(relay.output_child); relay.output_child = 0;
    sh39_capture_close_handle(relay.errors_child); relay.errors_child = 0;
    if created == 0 { return false; } relay.child = memory.load_usize(information); relay.thread = memory.load_usize(information + 8);
    relay.worker_in_job = sh39_lifetime_relay_in_job(relay, relay.child); return relay.worker_in_job;
}

unsafe bool sh39_lifetime_relay_drain(ref Sh39LifetimeRelay relay, ref bool progressed) {
    if !sh39_capture_drain(relay.output, relay.scratch, relay.stdout, relay.output_closed, progressed) ||
        !sh39_capture_drain(relay.errors, relay.scratch, relay.stderr, relay.errors_closed, progressed) || relay.stdout.length + relay.stderr.length > 4194304 { return false; }
    usize length = relay.stdout.length - relay.stdout_written;
    if length != 0 && (!sh39_lifetime_relay_write(relay.output_file, relay.stdout.data + relay.stdout_written, length) ||
        !sh39_lifetime_relay_write(sh39_capture_standard(-11), relay.stdout.data + relay.stdout_written, length)) { return false; }
    relay.stdout_written = relay.stdout.length; length = relay.stderr.length - relay.stderr_written;
    if length != 0 && (!sh39_lifetime_relay_write(relay.errors_file, relay.stderr.data + relay.stderr_written, length) ||
        !sh39_lifetime_relay_write(sh39_capture_standard(-12), relay.stderr.data + relay.stderr_written, length)) { return false; }
    relay.stderr_written = relay.stderr.length;
    if !relay.exited && sh39_capture_wait(relay.child, 0) == 0 {
        u32 code = 0; if sh39_capture_exit(relay.child, &code) == 0 { return false; } relay.worker_exit = cast(usize, code); relay.exited = true;
    }
    return true;
}

unsafe i32 sh39_lifetime_relay_frame(ref DBuffer bytes, ref usize cursor, ref bool done, ref usize code) {
    done = false; if cursor > bytes.length { return -1; } if bytes.length - cursor < 16 { return 0; }
    if *(bytes.data + cursor) != cast(byte, 83) || *(bytes.data + cursor + 1) != cast(byte, 72) ||
        *(bytes.data + cursor + 2) != cast(byte, 50) || *(bytes.data + cursor + 3) != cast(byte, 56) { return -1; }
    usize version = 0; usize kind = 0; usize length = 0;
    if !sh39_lifetime_worker_word(bytes, cursor + 4, version) || !sh39_lifetime_worker_word(bytes, cursor + 8, kind) ||
        !sh39_lifetime_worker_word(bytes, cursor + 12, length) || version != 1 || kind < 2 || kind > 6 || length > 1048576 { return -1; }
    if length > bytes.length - cursor - 16 { return 0; } cursor = cursor + 16;
    if kind == 5 { if length != 4 || !sh39_lifetime_worker_word(bytes, cursor, code) { return -1; } done = true; }
    cursor = cursor + length; return 1;
}

unsafe bool sh39_lifetime_relay_sample(ref Sh39LifetimeRelay relay, usize code) {
    ptr byte counters = relay.setup + 192; sh28_u32(counters, 0, 80); memory.store_usize(relay.arguments, relay.child);
    memory.store_usize(relay.arguments + 8, sh28_address(counters)); memory.store_usize(relay.arguments + 16, 80);
    if sh39_capture_call(relay.memory_api, relay.arguments, 3) == 0 { return false; }
    DBuffer checkpoint = d_buffer_create(512); d_put(checkpoint, "{\"cell\":"); d_put_usize(checkpoint, relay.completed);
    d_put(checkpoint, ",\"done\":"); d_put_usize(checkpoint, code); d_put(checkpoint, ",\"private_bytes\":"); d_put_usize(checkpoint, memory.load_usize(counters + 72));
    d_put(checkpoint, ",\"peak_private_bytes\":"); d_put_usize(checkpoint, memory.load_usize(counters + 64));
    d_put(checkpoint, ",\"working_set_bytes\":"); d_put_usize(checkpoint, memory.load_usize(counters + 16));
    d_put(checkpoint, ",\"peak_working_set_bytes\":"); d_put_usize(checkpoint, memory.load_usize(counters + 8));
    d_put(checkpoint, ",\"sampled_before_next_request\":true}");
    if relay.completed != 0 { d_put_byte(relay.checkpoints, 44); } d_put_raw(relay.checkpoints, checkpoint.data, checkpoint.length);
    d_put_byte(checkpoint, 10); bool okay = checkpoint.ok && relay.checkpoints.ok && sh39_lifetime_relay_write(relay.journal_file, checkpoint.data, checkpoint.length);
    d_buffer_destroy(checkpoint); relay.completed = relay.completed + 1; return okay;
}

unsafe i32 sh39_lifetime_worker_relay_command() {
    if process.argument_count() != 5 { return 64; }
    text compiler = process.argument(2); text input = process.argument(3); text directory = process.argument(4);
    if !sh39_capture_text_valid(compiler) || !sh39_capture_text_valid(input) || !sh39_capture_text_valid(directory) { return 64; }
    DBuffer requests = sh39_library_read(input, 262144); ptr byte requests_owner = reinterpret(ptr byte, &requests); scope d_buffer_destroy_owner(requests_owner);
    Sh39LifetimeRelay relay = sh39_lifetime_relay_create(); ptr byte relay_owner = reinterpret(ptr byte, &relay); scope sh39_lifetime_relay_destroy(relay_owner);
    usize started = process.monotonic_milliseconds(); bool okay = requests.ok && sh39_lifetime_relay_start(relay, compiler, directory);
    usize input_cursor = 0; usize output_cursor = 0;
    while okay && input_cursor < requests.length && !relay.exited {
        usize version = 0; usize kind = 0; usize length = 0;
        if requests.length - input_cursor < 16 || !span_equals_ascii(d_buffer_text(requests), input_cursor, 4, "SH28") ||
            !sh39_lifetime_worker_word(requests, input_cursor + 4, version) || !sh39_lifetime_worker_word(requests, input_cursor + 8, kind) ||
            !sh39_lifetime_worker_word(requests, input_cursor + 12, length) || version != 1 || kind != 1 || length > 65536 || length > requests.length - input_cursor - 16 { okay = false; break; }
        if !sh39_lifetime_relay_write(relay.input, requests.data + input_cursor, length + 16) { break; } input_cursor = input_cursor + length + 16;
        bool done = false; usize code = 0;
        while okay && !done {
            bool progressed = false; okay = sh39_lifetime_relay_drain(relay, progressed); if !okay { break; }
            i32 frame = 1;
            while frame == 1 && !done { frame = sh39_lifetime_relay_frame(relay.stdout, output_cursor, done, code); }
            if frame < 0 { okay = false; break; }
            if done { okay = sh39_lifetime_relay_sample(relay, code); }
            if relay.exited && relay.output_closed && !done { break; }
            if process.monotonic_milliseconds() - started >= 120000 { okay = false; break; }
            if !done && !progressed { sh39_capture_sleep(1); }
        }
        if !done { break; }
    }
    sh39_capture_close_handle(relay.input); relay.input = 0;
    while okay && !(relay.exited && relay.output_closed && relay.errors_closed) {
        bool progressed = false; okay = sh39_lifetime_relay_drain(relay, progressed);
        if process.monotonic_milliseconds() - started >= 120000 { okay = false; break; }
        if okay && !progressed { sh39_capture_sleep(1); }
    }
    d_put_byte(relay.checkpoints, 93); DBuffer state = d_buffer_create(524800);
    d_put(state, "{\"schema\":\"openc.sh39.worker_relay.v1\",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"relay_in_job_before_worker_launch\":"); native_put_bool(state, relay.relay_in_job);
    d_put(state, ",\"worker_in_inherited_job\":"); native_put_bool(state, relay.worker_in_job); d_put(state, ",\"creation_flags\":134217728,\"breakaway_requested\":false,\"worker_exit_code\":");
    if relay.exited { d_put_usize(state, relay.worker_exit); } else { d_put(state, "null"); }
    d_put(state, ",\"combined_output_bytes\":"); d_put_usize(state, relay.stdout.length + relay.stderr.length);
    d_put(state, ",\"completed_cells\":"); d_put_usize(state, relay.completed); d_put(state, ",\"checkpoints\":"); d_put(state, d_buffer_text(relay.checkpoints));
    d_put(state, ",\"status\":"); bool success = okay && relay.exited && relay.output_closed && relay.errors_closed && relay.checkpoints.ok; sh39_put_status(state, success); d_put(state, "}\n");
    bool written = state.ok && sh39_library_write(sh39_library_join(directory, "relay.json"), state); d_buffer_destroy(state);
    if success && written { return 0; } return 90;
}
