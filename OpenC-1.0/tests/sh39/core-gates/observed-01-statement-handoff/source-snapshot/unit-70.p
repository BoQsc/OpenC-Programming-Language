import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39ScriptObservation {
    bool guarded;
    bool prompt_observed;
    bool exit_observed;
    i32 exit_code;
    usize process_id;
    usize private_bytes;
    usize job_private_bytes;
    usize working_set_bytes;
    usize elapsed_milliseconds;
    usize elapsed_ticks;
    usize ticks_per_second;
    DBuffer stdout;
    DBuffer stderr;
}

unsafe Sh28Host sh39_scripting_host() {
    Sh28Host host = Sh28Host{api = memory.alloc(2048), libraries = memory.alloc(768), args = memory.alloc(128), scratch = memory.alloc(4096), pipe_serial = 0};
    sh28_workbench_zero(host.api, 2048); sh28_workbench_zero(host.libraries, 768); sh28_workbench_zero(host.scratch, 4096);
    sh28_host_bind(host, 0, "kernel32.dll", "CloseHandle");
    sh28_host_bind(host, 5, "kernel32.dll", "WriteFile");
    sh28_host_bind(host, 9, "kernel32.dll", "Sleep");
    sh28_host_bind(host, 10, "kernel32.dll", "CreateNamedPipeW");
    sh28_host_bind(host, 11, "kernel32.dll", "CreateFileW");
    sh28_host_bind(host, 12, "kernel32.dll", "ConnectNamedPipe");
    sh28_host_bind(host, 13, "kernel32.dll", "CreateProcessW");
    sh28_host_bind(host, 20, "kernel32.dll", "CreateJobObjectW");
    sh28_host_bind(host, 21, "kernel32.dll", "SetInformationJobObject");
    sh28_host_bind(host, 22, "kernel32.dll", "AssignProcessToJobObject");
    sh28_host_bind(host, 23, "kernel32.dll", "TerminateJobObject");
    sh28_host_bind(host, 24, "kernel32.dll", "ResumeThread");
    sh28_host_bind(host, 25, "kernel32.dll", "GetExitCodeProcess");
    sh28_host_bind(host, 26, "kernel32.dll", "GetCurrentProcessId");
    sh28_host_bind(host, 27, "kernel32.dll", "GetTickCount64");
    sh28_host_bind(host, 200, "kernel32.dll", "WaitForSingleObject");
    sh28_host_bind(host, 201, "kernel32.dll", "K32GetProcessMemoryInfo");
    sh28_host_bind(host, 202, "kernel32.dll", "QueryInformationJobObject");
    sh28_host_bind(host, 203, "kernel32.dll", "GetFileSizeEx");
    sh28_host_bind(host, 204, "kernel32.dll", "GetEnvironmentStringsW");
    sh28_host_bind(host, 205, "kernel32.dll", "FreeEnvironmentStringsW");
    sh28_host_bind(host, 206, "kernel32.dll", "GetSystemDirectoryW");
    return host;
}

unsafe i32 sh39_scripting_environment_order(ptr byte entry, text name) {
    usize index = 0;
    while index < text.byte_length(name) {
        usize actual = sh28_read16(entry, index * 2);
        if actual >= 97 && actual <= 122 { actual = actual - 32; }
        usize expected = cast(usize, byte_at_or_zero(name, index));
        if actual < expected { return -1; }
        if actual > expected { return 1; }
        index = index + 1;
    }
    if sh28_read16(entry, index * 2) == 61 { return 0; }
    return 1;
}

unsafe Sh28Bytes sh39_scripting_environment(ref Sh28Host host) {
    Sh28Bytes result = sh28_bytes(262144);
    ptr byte inherited = sh28_pointer(sh28_os(host, 204, 0, 0, 0, 0, 0, 0));
    if inherited == null { result.ok = false; return result; }
    ptr byte system = memory.alloc(65536);
    usize units = sh28_os(host, 206, sh28_address(system), 32768, 0, 0, 0, 0);
    Sh28Bytes system_path = sh28_bytes(131072);
    if units == 0 || units >= 32768 { result.ok = false; }
    else { sh28_from_wide(system_path, system, units); }
    memory.free(system);
    usize offset = 0;
    bool inserted = false;
    while result.ok && offset < 262140 && sh28_read16(inherited, offset) != 0 {
        usize start = offset;
        while offset < 262140 && sh28_read16(inherited, offset) != 0 { offset = offset + 2; }
        if offset >= 262140 { result.ok = false; break; }
        offset = offset + 2;
        i32 order = sh39_scripting_environment_order(inherited + start, "PATH");
        if !inserted && order >= 0 {
            sh28_snippet_environment_value(result, "PATH", sh28_view(system_path));
            inserted = true;
        }
        if order != 0 && sh39_scripting_environment_order(inherited + start, "OPENC_HOME") != 0 &&
            sh39_scripting_environment_order(inherited + start, "OPENC_ROOT") != 0 {
            while start < offset { sh28_octet(result, cast(u8, *(inherited + start))); start = start + 1; }
        }
    }
    if offset >= 262140 { result.ok = false; }
    if !inserted { sh28_snippet_environment_value(result, "PATH", sh28_view(system_path)); }
    sh28_octet(result, 0); sh28_octet(result, 0);
    sh28_os(host, 205, sh28_address(inherited), 0, 0, 0, 0, 0);
    sh28_free(system_path);
    return result;
}

unsafe usize sh39_scripting_open(ref Sh28Host host, text filename, bool writing, ptr byte security) {
    Sh28Bytes wide = sh28_wide(filename);
    usize access = 2147483648;
    usize creation = 3;
    if writing { access = 1073741824; creation = 1; }
    usize handle = sh28_os12(host, 11, sh28_address(wide.data), access, 7, sh28_address(security), creation, 128, 0, 0, 0, 0, 0, 0);
    sh28_free(wide);
    if handle == ~cast(usize, 0) { return 0; }
    return handle;
}

unsafe DBuffer sh39_scripting_read_raw(text filename) {
    ptr byte data;
    usize length;
    status loaded = file.read_bytes_raw(filename, out data, out length);
    if !loaded.ok { DBuffer failed = d_buffer_create(1); failed.ok = false; return failed; }
    DBuffer result = DBuffer{data = data, length = length, capacity = length, ok = length <= 4194304};
    return result;
}

unsafe Sh39ScriptObservation sh39_scripting_observe_prompt(ref Sh28Host host, text command, text directory, text label, ref DBuffer input, text prompt, usize timeout) {
    Sh39ScriptObservation observed = Sh39ScriptObservation{guarded = false, prompt_observed = false, exit_observed = false,
        exit_code = 0, process_id = 0, private_bytes = 0, job_private_bytes = 0, working_set_bytes = 0,
        elapsed_milliseconds = 0, elapsed_ticks = 0, ticks_per_second = 0,
        stdout = d_buffer_create(1), stderr = d_buffer_create(1)};
    ptr byte setup = memory.alloc(512);
    scope memory.free(setup);
    sh28_workbench_zero(setup, 512);
    sh28_u32(setup, 0, 24); sh28_u32(setup, 16, 1);
    text input_path = sh39_workflow_join(directory, "stdin.bin");
    status input_written = file.write_bytes(input_path, input.data, input.length);
    if !input_written.ok { return observed; }
    text stdout_path = sh39_workflow_join(directory, text.concat(label, ".stdout.bin"));
    text stderr_path = sh39_workflow_join(directory, text.concat(label, ".stderr.bin"));
    usize stdout_handle = sh39_scripting_open(host, stdout_path, true, setup);
    usize stderr_handle = sh39_scripting_open(host, stderr_path, true, setup);
    usize input_handle = 0;
    usize input_parent = 0;
    bool okay = stdout_handle != 0 && stderr_handle != 0 && input.ok;
    if prompt == "" { input_handle = sh39_scripting_open(host, input_path, false, setup); }
    else { okay = okay && input.length <= 8192 && sh28_pipe(host, true, input_parent, input_handle, setup); }
    okay = okay && input_handle != 0;
    usize job = sh28_os(host, 20, 0, 0, 0, 0, 0, 0);
    sh28_u32(setup, 48, 8960);
    memory.store_usize(setup + 144, 268435456); memory.store_usize(setup + 152, 268435456);
    okay = okay && job != 0 && sh28_os(host, 21, job, 9, sh28_address(setup + 32), 144, 0, 0) != 0;
    sh28_u32(setup, 192, 104); sh28_u32(setup, 252, 256);
    memory.store_usize(setup + 272, input_handle); memory.store_usize(setup + 280, stdout_handle); memory.store_usize(setup + 288, stderr_handle);
    Sh28Bytes wide_command = sh28_wide(command);
    Sh28Bytes wide_directory = sh28_wide(directory);
    Sh28Bytes environment = sh39_scripting_environment(host);
    okay = okay && wide_command.ok && wide_directory.ok && environment.ok;
    if okay {
        okay = sh28_os12(host, 13, 0, sh28_address(wide_command.data), 0, 0, 1, 134218756,
            sh28_address(environment.data), sh28_address(wide_directory.data), sh28_address(setup + 192), sh28_address(setup + 304), 0, 0) != 0;
    }
    sh28_free(wide_command); sh28_free(wide_directory); sh28_free(environment);
    sh28_close(host, input_handle);
    usize child = memory.load_usize(setup + 304);
    usize thread = memory.load_usize(setup + 312);
    observed.process_id = sh28_read32(setup, 320);
    if okay { okay = sh28_os(host, 22, job, child, 0, 0, 0, 0) != 0; }
    if okay { okay = sh28_os(host, 24, thread, 0, 0, 0, 0, 0) != 4294967295; }
    sh28_close(host, thread);
    sh28_host_bind(host, 220, "kernel32.dll", "QueryPerformanceFrequency");
    sh28_host_bind(host, 221, "kernel32.dll", "QueryPerformanceCounter");
    if sh28_os(host, 220, sh28_address(setup + 472), 0, 0, 0, 0, 0) == 0 ||
        sh28_os(host, 221, sh28_address(setup + 480), 0, 0, 0, 0, 0) == 0 { okay = false; }
    observed.ticks_per_second = memory.load_usize(setup + 472);
    if observed.ticks_per_second == 0 { okay = false; }
    usize started = process.monotonic_milliseconds();
    bool finished = false;
    bool supplied = prompt == "";
    while okay && !finished {
        usize waited = sh28_os(host, 200, child, 0, 0, 0, 0, 0);
        if waited == 0 { finished = true; }
        else if waited != 258 { okay = false; }
        if !finished {
            sh28_u32(setup, 352, 80);
            if sh28_os(host, 201, child, sh28_address(setup + 352), 80, 0, 0, 0) == 0 { okay = false; }
            usize private_bytes = memory.load_usize(setup + 424);
            usize working_set = memory.load_usize(setup + 360);
            if private_bytes > observed.private_bytes { observed.private_bytes = private_bytes; }
            if working_set > observed.working_set_bytes { observed.working_set_bytes = working_set; }
            if private_bytes > 268435456 || working_set > 67108864 { okay = false; }
        }
        if sh28_os(host, 203, stdout_handle, sh28_address(setup + 440), 0, 0, 0, 0) == 0 ||
            sh28_os(host, 203, stderr_handle, sh28_address(setup + 448), 0, 0, 0, 0) == 0 { okay = false; }
        if memory.load_usize(setup + 440) + memory.load_usize(setup + 448) > 4194304 { okay = false; }
        if !supplied && memory.load_usize(setup + 440) >= text.byte_length(prompt) {
            DBuffer visible = sh39_scripting_read_raw(stdout_path);
            if visible.ok && starts_with_ascii(d_buffer_text(visible), 0, prompt) {
                observed.prompt_observed = true;
                okay = okay && sh28_os(host, 5, input_parent, sh28_address(input.data), input.length, sh28_address(setup + 456), 0, 0) != 0 &&
                    sh28_read32(setup, 456) == input.length;
                sh28_close(host, input_parent); input_parent = 0; supplied = true;
            }
            d_buffer_destroy(visible);
        }
        if process.monotonic_milliseconds() - started > timeout { okay = false; }
        if !finished && okay { sh28_os(host, 9, 10, 0, 0, 0, 0, 0); }
    }
    observed.elapsed_milliseconds = process.monotonic_milliseconds() - started;
    if sh28_os(host, 221, sh28_address(setup + 488), 0, 0, 0, 0, 0) == 0 { okay = false; }
    usize start_ticks = memory.load_usize(setup + 480); usize end_ticks = memory.load_usize(setup + 488);
    if end_ticks < start_ticks { okay = false; } else { observed.elapsed_ticks = end_ticks - start_ticks; }
    if !finished && job != 0 { sh28_os(host, 23, job, 70, 0, 0, 0, 0); }
    if job != 0 && sh28_os(host, 202, job, 9, sh28_address(setup + 32), 144, 0, 0) != 0 {
        observed.job_private_bytes = memory.load_usize(setup + 168);
        if observed.job_private_bytes > 268435456 { okay = false; }
    } else { okay = false; }
    if !okay && child != 0 {
        sh28_host_bind(host, 218, "kernel32.dll", "TerminateProcess");
        sh28_os(host, 218, child, 70, 0, 0, 0, 0); sh28_os(host, 200, child, 5000, 0, 0, 0, 0);
    }
    if child != 0 && sh28_os(host, 200, child, 0, 0, 0, 0, 0) == 0 &&
        sh28_os(host, 25, child, sh28_address(setup + 464), 0, 0, 0, 0) != 0 {
        observed.exit_code = reinterpret(i32, cast(u32, sh28_read32(setup, 464))); observed.exit_observed = true;
    } else { okay = false; }
    sh28_close(host, job); sh28_close(host, child); sh28_close(host, input_parent);
    sh28_close(host, stdout_handle); sh28_close(host, stderr_handle);
    d_buffer_destroy(observed.stdout); d_buffer_destroy(observed.stderr);
    observed.stdout = sh39_scripting_read_raw(stdout_path);
    observed.stderr = sh39_scripting_read_raw(stderr_path);
    observed.guarded = okay && finished && supplied && observed.exit_observed && observed.stdout.ok && observed.stderr.ok;
    return observed;
}

unsafe bool sh39_scripting_temporaries(ref Sh28Host host, ref DBuffer names) {
    sh28_host_bind(host, 214, "kernel32.dll", "GetTempPathW");
    ptr byte wide = memory.alloc(65536);
    usize units = sh28_os(host, 214, 32768, sh28_address(wide), 0, 0, 0, 0);
    if units == 0 || units >= 32768 { memory.free(wide); return false; }
    Sh28Bytes directory = sh28_bytes(131072); sh28_from_wide(directory, wide, units); memory.free(wide);
    Sh28Bytes pattern = sh28_wide(sh39_workflow_join(sh28_view(directory), "openc-sh28-*")); sh28_free(directory);
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    if !sh39_directory_api(api) { sh28_free(pattern); return false; }
    scope sh28_platform_library_close(api.library);
    ptr byte data = memory.alloc(592); ptr byte arguments = memory.alloc(16);
    if data == null || arguments == null { memory.free(data); memory.free(arguments); sh28_free(pattern); return false; }
    scope memory.free(data); scope memory.free(arguments);
    write_usize(arguments, 0, sh28_address(pattern.data)); write_usize(arguments, 8, sh28_address(data));
    usize handle = sh28_platform_call(api.first, arguments, 2);
    sh28_free(pattern);
    if handle == ~cast(usize, 0) { return sh28_platform_call(api.error, null, 0) == 2; }
    bool okay = true;
    bool more = true;
    while okay && more {
        DBuffer name = d_buffer_create(1041);
        okay = sh39_wide_name(data, name);
        d_put(names, "\n"); d_put(names, d_buffer_text(name)); d_put(names, "\n");
        okay = okay && names.ok; d_buffer_destroy(name);
        write_usize(arguments, 0, handle); write_usize(arguments, 8, sh28_address(data));
        more = sh28_platform_call(api.next, arguments, 2) != 0;
        if !more && sh28_platform_call(api.error, null, 0) != 18 { okay = false; }
    }
    write_usize(arguments, 0, handle); sh28_platform_call(api.close, arguments, 1);
    return okay;
}

unsafe bool sh39_scripting_no_new_temporaries(text before, text after) {
    NativeCursor cursor = NativeCursor{value = 0};
    while cursor.value < text.byte_length(after) {
        TextSpan span = native_next_line(after, cursor);
        if span.length != 0 {
            DBuffer marker = d_buffer_create(span.length + 3);
            d_put(marker, "\n"); d_put(marker, project_slice(after, span.start, span.length)); d_put(marker, "\n");
            bool existed = native_contains(before, d_buffer_text(marker)); d_buffer_destroy(marker);
            if !existed { return false; }
        }
    }
    return true;
}

unsafe void sh39_scripting_observation_free(ref Sh39ScriptObservation observed) {
    d_buffer_destroy(observed.stdout); d_buffer_destroy(observed.stderr);
}

unsafe bool sh39_scripting_environment_save(ref Sh28Host host, text name, ref DBuffer saved, ref bool existed) {
    sh28_host_bind(host, 209, "kernel32.dll", "GetEnvironmentVariableW");
    sh28_host_bind(host, 210, "kernel32.dll", "SetEnvironmentVariableW");
    sh28_host_bind(host, 211, "kernel32.dll", "SetLastError");
    sh28_host_bind(host, 212, "kernel32.dll", "GetLastError");
    Sh28Bytes wide = sh28_wide(name);
    sh28_os(host, 211, 0, 0, 0, 0, 0, 0);
    usize units = sh28_os(host, 209, sh28_address(wide.data), sh28_address(saved.data), saved.capacity / 2, 0, 0, 0);
    usize error = sh28_os(host, 212, 0, 0, 0, 0, 0, 0);
    existed = units != 0 || error != 203;
    sh28_free(wide);
    if units >= saved.capacity / 2 || (units == 0 && error != 0 && error != 203) { return false; }
    saved.length = (units + 1) * 2;
    *(saved.data + units * 2) = cast(byte, 0); *(saved.data + units * 2 + 1) = cast(byte, 0);
    return true;
}

unsafe bool sh39_scripting_environment_set(ref Sh28Host host, text name, ptr byte value) {
    Sh28Bytes wide = sh28_wide(name);
    bool okay = sh28_os(host, 210, sh28_address(wide.data), sh28_address(value), 0, 0, 0, 0) != 0;
    sh28_free(wide); return okay;
}

unsafe Sh39ScriptObservation sh39_scripting_observe(ref Sh28Host host, text command, text directory, text label, ref DBuffer input, text prompt, usize timeout) {
    if prompt != "" { return sh39_scripting_observe_prompt(host, command, directory, label, input, prompt, timeout); }
    DBuffer saved_path = d_buffer_create(65536);
    DBuffer saved_home = d_buffer_create(65536);
    DBuffer saved_root = d_buffer_create(65536);
    bool had_path = false; bool had_home = false; bool had_root = false;
    bool saved = sh39_scripting_environment_save(host, "PATH", saved_path, had_path) &&
        sh39_scripting_environment_save(host, "OPENC_HOME", saved_home, had_home) &&
        sh39_scripting_environment_save(host, "OPENC_ROOT", saved_root, had_root);
    ptr byte system = memory.alloc(65536);
    usize units = sh28_os(host, 206, sh28_address(system), 32768, 0, 0, 0, 0);
    bool configured = saved && units > 0 && units < 32768;
    if configured {
        configured = sh39_scripting_environment_set(host, "PATH", system) &&
            sh39_scripting_environment_set(host, "OPENC_HOME", null) && sh39_scripting_environment_set(host, "OPENC_ROOT", null);
    }
    memory.free(system);
    Sh39Capture capture = sh39_capture_create(4194304);
    bool captured = false;
    if configured { captured = sh39_process_capture(command, directory, d_buffer_text(input), timeout, capture); }
    bool restored = true;
    if saved {
        ptr byte path_value = null; if had_path { path_value = saved_path.data; }
        ptr byte home_value = null; if had_home { home_value = saved_home.data; }
        ptr byte root_value = null; if had_root { root_value = saved_root.data; }
        bool path_restored = sh39_scripting_environment_set(host, "PATH", path_value);
        bool home_restored = sh39_scripting_environment_set(host, "OPENC_HOME", home_value);
        bool root_restored = sh39_scripting_environment_set(host, "OPENC_ROOT", root_value);
        restored = path_restored && home_restored && root_restored;
    }
    d_buffer_destroy(saved_path); d_buffer_destroy(saved_home); d_buffer_destroy(saved_root);
    Sh39ScriptObservation result = Sh39ScriptObservation{guarded = captured && restored && capture.launched && capture.complete && capture.exit_observed && capture.guarded_before_execution &&
        !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded,
        prompt_observed = false, exit_observed = capture.exit_observed, exit_code = capture.exit_code, process_id = 0,
        private_bytes = capture.peak_private, job_private_bytes = capture.peak_job_private, working_set_bytes = capture.peak_working_set,
        elapsed_milliseconds = capture.elapsed_ms, elapsed_ticks = capture.elapsed_ticks, ticks_per_second = capture.ticks_per_second,
        stdout = capture.output, stderr = capture.errors};
    text stdout_path = sh39_workflow_join(directory, text.concat(label, ".stdout.bin"));
    text stderr_path = sh39_workflow_join(directory, text.concat(label, ".stderr.bin"));
    status output_written = file.write_bytes(stdout_path, result.stdout.data, result.stdout.length);
    status errors_written = file.write_bytes(stderr_path, result.stderr.data, result.stderr.length);
    result.guarded = result.guarded && input.ok && output_written.ok && errors_written.ok;
    return result;
}
