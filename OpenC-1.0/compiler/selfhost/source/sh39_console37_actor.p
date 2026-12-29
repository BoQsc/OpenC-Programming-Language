import system.file;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_console37_hidden() {
    usize returned = 0;
    usize[1] arguments = {0};
    status detached = sh39_host_call("FreeConsole", null, 0, returned);
    if !detached.ok { return false; }
    status allocated = sh39_host_call("AllocConsole", null, 0, returned);
    if !allocated.ok || returned == 0 { return false; }
    status found = sh39_host_call("GetConsoleWindow", null, 0, returned);
    if !found.ok || returned == 0 { return false; }
    usize window = returned; usize user;
    status loaded = sh28_platform_library_open("user32.dll", out user); if !loaded.ok { return false; }
    scope sh28_platform_library_close(user);
    usize visible = sh39_platform_abi_export(user, "IsWindowVisible"); if visible == 0 { return false; }
    arguments[0] = window;
    if sh28_platform_call(visible, reinterpret(ptr byte, &arguments), 1) != 0 { return false; }
    u32[2] processes = {0, 0}; usize[2] members = {sh28_address(reinterpret(ptr byte, &processes)), 2};
    status listed = sh39_host_call("GetConsoleProcessList", reinterpret(ptr byte, &members), 2, returned);
    if !listed.ok || returned != 1 { return false; }
    status identified = sh39_host_call("GetCurrentProcessId", null, 0, returned);
    return identified.ok && cast(usize, processes[0]) == returned;
}

unsafe bool sh39_console37_input() {
    ptr byte name = sh28_platform_utf16("CONIN$"); if name == null { return false; } scope memory.free(name);
    usize input = sh39_capture_open(name, cast(u32, 3221225472), 3, null, 3, 0, 0);
    if input == ~cast(usize, 0) { return false; } scope sh39_capture_close_handle(input);
    ptr byte value = sh28_platform_utf16("Ada 世界🙂\r\rlast\r"); if value == null { return false; } scope memory.free(value);
    usize units = 0;
    while *(value + units * 2) != cast(byte, 0) || *(value + units * 2 + 1) != cast(byte, 0) { units = units + 1; if units > 128 { return false; } }
    DBuffer events = d_buffer_create(units * 40); if events.data == null { return false; }
    ptr byte events_owner = reinterpret(ptr byte, &events); scope d_buffer_destroy_owner(events_owner);
    usize index = 0;
    while index < events.capacity { *(events.data + index) = cast(byte, 0); index = index + 1; }
    index = 0;
    while index < units {
        usize offset = 0; usize character = sh39_host_number(value, index * 2, 2);
        while offset < 2 {
            ptr byte event = events.data + (index * 2 + offset) * 20;
            *(event + 0) = cast(byte, 1); sh28_u32(event, 4, 1 - offset);
            *(event + 8) = cast(byte, 1); if character == 13 { *(event + 10) = cast(byte, 13); }
            *(event + 14) = *(value + index * 2); *(event + 15) = *(value + index * 2 + 1);
            offset = offset + 1;
        }
        index = index + 1;
    }
    u32 written = 0; usize returned = 0;
    usize[4] arguments = {input, sh28_address(events.data), units * 2, sh28_address(reinterpret(ptr byte, &written))};
    status injected = sh39_host_call("WriteConsoleInputW", reinterpret(ptr byte, &arguments), 4, returned);
    return injected.ok && returned != 0 && cast(usize, written) == units * 2;
}

unsafe bool sh39_console37_child(text program, bool script, ref usize peak_private, ref usize peak_ws, ref i32 exit_code) {
    DBuffer command = d_buffer_create(32768); ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    if script { sh39_host_quote(command, process.executable_path()); d_put(command, " script "); }
    sh39_host_quote(command, program);
    ptr byte wide = sh28_platform_utf16(d_buffer_text(command)); if wide == null || !command.ok { memory.free(wide); return false; } scope memory.free(wide);
    DBuffer state = d_buffer_create(512); if state.data == null { return false; } ptr byte state_owner = reinterpret(ptr byte, &state); scope d_buffer_destroy_owner(state_owner);
    usize index = 0; while index < 512 { *(state.data + index) = cast(byte, 0); index = index + 1; }
    usize job = sh39_capture_create_job(null, null); if job == 0 { return false; } scope sh39_capture_close_handle(job);
    sh28_u32(state.data, 16, 8960); memory.store_usize(state.data + 112, 268435456); memory.store_usize(state.data + 120, 268435456);
    if sh39_capture_limits(job, 9, state.data, 144) == 0 { return false; }
    ptr byte startup = state.data + 144; ptr byte information = state.data + 256; ptr byte counters = state.data + 288;
    sh28_u32(startup, 0, 104); sh28_u32(startup, 60, 1);
    if sh39_capture_create_process(null, wide, null, null, 1, 4, null, null, startup, information) == 0 { return false; }
    usize child = memory.load_usize(information); usize thread = memory.load_usize(information + 8);
    scope sh39_capture_close_handle(child); scope sh39_capture_close_handle(thread);
    if sh39_capture_assign(job, child) == 0 { sh39_capture_kill_root(child, 1); sh39_capture_wait(child, 5000); return false; }
    if sh39_capture_resume(thread) != 1 { sh39_capture_kill(job, 1); sh39_capture_wait(child, 5000); return false; }
    usize started = process.monotonic_milliseconds(); bool completed = false; bool valid = true;
    while valid && !completed {
        sh28_u32(counters, 0, 80); usize returned = 0;
        usize[3] arguments = {child, sh28_address(counters), 80};
        status measured = sh39_host_call("K32GetProcessMemoryInfo", reinterpret(ptr byte, &arguments), 3, returned);
        if !measured.ok || returned == 0 { valid = false; }
        usize private_bytes = memory.load_usize(counters + 72); usize working_set = memory.load_usize(counters + 8);
        if private_bytes > peak_private { peak_private = private_bytes; } if working_set > peak_ws { peak_ws = working_set; }
        if peak_private > 268435456 || peak_ws > 67108864 || process.monotonic_milliseconds() - started >= 20000 { valid = false; }
        if sh39_capture_wait(child, 5) == 0 {
            u32 observed = 0; valid = sh39_capture_exit(child, &observed) != 0 && valid;
            exit_code = reinterpret(i32, observed); completed = true;
        }
    }
    if !valid || !completed { sh39_capture_kill(job, 1); sh39_capture_wait(child, 5000); }
    return valid && completed;
}

unsafe i32 sh39_console37_actor_command() {
    if process.argument_count() != 4 { return 64; }
    text program = process.argument(2); text mode = process.argument(3);
    if (mode != "native" && mode != "script") || program == "" { return 64; }
    usize peak_private = 0; usize peak_ws = 0; i32 exit_code = -1;
    bool hidden = sh39_console37_hidden(); bool input = hidden && sh39_console37_input();
    bool completed = input && sh39_console37_child(program, mode == "script", peak_private, peak_ws, exit_code);
    usize returned = 0; sh39_host_call("FreeConsole", null, 0, returned);
    text result; status loaded = file.read_text("console-result.txt", out result);
    bool content = false; if loaded.ok { content = result == "Ada 世界🙂\n\nlast"; sh28_platform_release_text(result); }
    bool passed = completed && exit_code == 0 && content;
    DBuffer report = d_buffer_create(2048); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.console_observation.v1\",\"hidden_owned_console\":"); native_put_bool(report, hidden);
    d_put(report, ",\"unicode_input_written\":"); native_put_bool(report, input); d_put(report, ",\"child_completed\":"); native_put_bool(report, completed);
    d_put(report, ",\"child_exit_zero\":"); native_put_bool(report, exit_code == 0); d_put(report, ",\"exact_result\":"); native_put_bool(report, content);
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, peak_private); d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, peak_ws);
    d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    if !report.ok || !sh39_write_new("console-observation.json", d_buffer_text(report)) { return 1; }
    if passed { return 0; } return 1;
}
