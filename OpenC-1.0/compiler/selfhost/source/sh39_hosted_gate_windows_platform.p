import system.memory;
import system.process;
import system.text;

unsafe bool sh39_hosted_windows_user(text name, ptr byte arguments, usize count, ref usize returned) {
    status called = sh39_core_extra_call("user32.dll", name, arguments, count, returned); return called.ok;
}

unsafe usize sh39_hosted_windows_hidden(text title) {
    ptr byte kind = sh28_platform_utf16("STATIC"); ptr byte caption = sh28_platform_utf16(title);
    if kind == null || caption == null { memory.free(kind); memory.free(caption); return 0; }
    scope memory.free(kind); scope memory.free(caption);
    usize handle = 0; usize[12] arguments = {0, sh28_address(kind), sh28_address(caption), 0, 0, 0, 1, 1, 0, 0, 0, 0};
    if !sh39_hosted_windows_user("CreateWindowExW", reinterpret(ptr byte, &arguments), 12, handle) || handle == 0 { return 0; }
    usize returned = 0; arguments[0] = handle;
    if !sh39_hosted_windows_user("IsWindowVisible", reinterpret(ptr byte, &arguments), 1, returned) || returned != 0 {
        sh39_hosted_windows_user("DestroyWindow", reinterpret(ptr byte, &arguments), 1, returned); return 0;
    }
    return handle;
}

unsafe bool sh39_hosted_windows_destroy(usize handle) {
    usize returned = 0; usize[1] arguments = {handle};
    return handle != 0 && sh39_hosted_windows_user("DestroyWindow", reinterpret(ptr byte, &arguments), 1, returned) && returned != 0;
}

unsafe bool sh39_hosted_windows_error(ref DBuffer expected) {
    ptr byte wide = memory.alloc(65536); if wide == null { return false; } scope memory.free(wide);
    usize returned = 0; usize[7] arguments = {4608, 0, 2, 0, sh28_address(wide), 32768, 0};
    status formatted = sh39_host_call("FormatMessageW", reinterpret(ptr byte, &arguments), 7, returned);
    if !formatted.ok || returned == 0 || returned >= 32768 { return false; }
    while returned != 0 {
        usize last = sh39_host_number(wide, (returned - 1) * 2, 2); if last != 10 && last != 13 { break; } returned = returned - 1;
    }
    Sh28Bytes decoded = sh28_bytes(returned * 4 + 1); sh28_from_wide(decoded, wide, returned);
    bool passed = decoded.ok && decoded.length != 0; if passed { d_put(expected, sh28_view(decoded)); }
    sh28_free(decoded); return passed && expected.ok;
}

struct Sh39HostedWindowsDialog { usize pid; bool completed; bool valid; DBuffer titles; usize windows_seen; usize empty_enumerations; }
unsafe usize sh39_hosted_windows_dialog_address() { return 0; }

// EnumDesktopWindows invokes this export synchronously on the calling thread.
// It receives only our never-activated desktop, and posts only to the child PID.
export unsafe i32 sh39_hosted_windows_dialog_callback(usize window, usize address) {
    ref Sh39HostedWindowsDialog dialog = *reinterpret(ptr Sh39HostedWindowsDialog, sh28_pointer(address));
    if dialog.completed { return 1; }
    u32 pid = 0; usize returned = 0;
    usize[4] arguments = {window, sh28_address(reinterpret(ptr byte, &pid)), 0, 0};
    if !sh39_hosted_windows_user("GetWindowThreadProcessId", reinterpret(ptr byte, &arguments), 2, returned) || returned == 0 { dialog.valid = false; return 1; }
    if cast(usize, pid) != dialog.pid { return 1; }
    ptr byte wide = memory.alloc(2048); if wide == null { dialog.valid = false; return 1; } scope memory.free(wide);
    arguments[1] = sh28_address(wide); arguments[2] = 128;
    if !sh39_hosted_windows_user("GetClassNameW", reinterpret(ptr byte, &arguments), 3, returned) || returned == 0 || returned >= 128 { dialog.valid = false; return 1; }
    Sh28Bytes kind = sh28_bytes(513); sh28_from_wide(kind, wide, returned);
    bool is_dialog = kind.ok && sh28_view(kind) == "#32770"; sh28_free(kind); if !is_dialog { return 1; }
    dialog.windows_seen = dialog.windows_seen + 1;
    arguments[2] = 1024;
    if !sh39_hosted_windows_user("GetWindowTextW", reinterpret(ptr byte, &arguments), 3, returned) || returned >= 1024 { dialog.valid = false; return 1; }
    Sh28Bytes title = sh28_bytes(4097); sh28_from_wide(title, wide, returned);
    DBuffer marker = d_buffer_create(title.length + 3); d_put(marker, "\n"); d_put(marker, sh28_view(title)); d_put(marker, "\n");
    if !native_contains(d_buffer_text(dialog.titles), d_buffer_text(marker)) { d_put(dialog.titles, d_buffer_text(marker)); }
    if title.ok && sh28_view(title) == "SH28 isolated parity" {
        arguments[1] = 16; arguments[2] = 0; arguments[3] = 0;
        if sh39_hosted_windows_user("PostMessageW", reinterpret(ptr byte, &arguments), 4, returned) && returned != 0 { dialog.completed = true; }
        else { dialog.valid = false; }
    }
    dialog.valid = dialog.valid && title.ok && marker.ok && dialog.titles.ok;
    d_buffer_destroy(marker); sh28_free(title); return 1;
}

unsafe bool sh39_hosted_windows_completed_contract() {
    Sh39HostedWindowsDialog dialog = Sh39HostedWindowsDialog{pid = 1, completed = true, valid = true,
        titles = d_buffer_create(1), windows_seen = 1, empty_enumerations = 0};
    usize attempt = 0; bool passed = dialog.titles.ok;
    while attempt < 64 {
        i32 result = sh39_hosted_windows_dialog_callback(0, sh28_address(reinterpret(ptr byte, &dialog)));
        passed = result == 1 && dialog.completed && dialog.valid && dialog.windows_seen == 1 &&
            dialog.empty_enumerations == 0 && dialog.titles.ok && dialog.titles.length == 0 && passed;
        attempt = attempt + 1;
    }
    d_buffer_destroy(dialog.titles); return passed;
}

unsafe void sh39_hosted_windows_desktop_close(ptr byte owner) {
    usize handle = memory.load_usize(owner); if handle != 0 { usize result = 0; usize[1] arguments = {handle}; sh39_hosted_windows_user("CloseDesktop", reinterpret(ptr byte, &arguments), 1, result); }
}

unsafe bool sh39_hosted_windows_private(text command, text directory, ref Sh39Capture result, ref Sh39HostedWindowsDialog dialog) {
    usize tick; usize frequency; status timed = sh39_host_ticks(out tick, out frequency); if !timed.ok { return false; }
    usize pid = 0; status identified = sh39_host_call("GetCurrentProcessId", null, 0, pid); if !identified.ok || pid == 0 { return false; }
    DBuffer name = d_buffer_create(128); d_put(name, "sh39-parity-"); d_put_usize(name, pid); d_put(name, "-"); d_put_usize(name, tick);
    ptr byte wide_name = sh28_platform_utf16(d_buffer_text(name)); d_buffer_destroy(name); if wide_name == null { return false; } scope memory.free(wide_name);
    usize desktop = 0; usize[6] create_desktop = {sh28_address(wide_name), 0, 0, 0, 268435456, 0};
    if !sh39_hosted_windows_user("CreateDesktopW", reinterpret(ptr byte, &create_desktop), 6, desktop) || desktop == 0 { return false; }
    ptr byte desktop_owner = reinterpret(ptr byte, &desktop); scope sh39_hosted_windows_desktop_close(desktop_owner);
    // CreateDesktopW is never followed by SwitchDesktop or a foreground API.
    usize callback = sh39_hosted_windows_dialog_address(); if callback == 0 { return false; }
    ptr byte state = memory.alloc(512); ptr byte scratch = memory.alloc(65536);
    ptr byte wide_command = sh28_platform_utf16(command); ptr byte wide_directory = sh28_platform_utf16(directory); ptr byte nul = sh28_platform_utf16("NUL");
    if state == null || scratch == null || wide_command == null || wide_directory == null || nul == null {
        memory.free(state); memory.free(scratch); memory.free(wide_command); memory.free(wide_directory); memory.free(nul); return false;
    }
    scope memory.free(state); scope memory.free(scratch); scope memory.free(wide_command); scope memory.free(wide_directory); scope memory.free(nul);
    usize offset = 0; while offset < 512 { *(state + offset) = cast(byte, 0); offset = offset + 1; }
    sh28_u32(state, 0, 24); sh28_u32(state, 16, 1);
    usize input = sh39_capture_open(nul, 2147483648, 3, state, 3, 0, 0); if input == ~cast(usize, 0) { return false; } scope sh39_capture_close_handle(input);
    usize output_read = 0; usize output_write = 0; usize error_read = 0; usize error_write = 0;
    if sh39_capture_pipe(&output_read, &output_write, state, 16384) == 0 { return false; }
    scope sh39_capture_close_handle(output_read);
    if sh39_capture_inherit(output_read, 1, 0) == 0 { sh39_capture_close_handle(output_write); return false; }
    if sh39_capture_pipe(&error_read, &error_write, state, 16384) == 0 { sh39_capture_close_handle(output_write); return false; }
    scope sh39_capture_close_handle(error_read);
    if sh39_capture_inherit(error_read, 1, 0) == 0 { sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); return false; }
    usize job = sh39_capture_create_job(null, null);
    if job == 0 { sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); return false; } scope sh39_capture_close_handle(job);
    ptr byte limits = state + 32; sh28_u32(limits, 16, 8960); memory.store_usize(limits + 112, 268435456); memory.store_usize(limits + 120, 268435456);
    if sh39_capture_limits(job, 9, limits, 144) == 0 { sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); return false; }
    ptr byte startup = state + 176; ptr byte information = state + 288;
    sh28_u32(startup, 0, 104); memory.store_usize(startup + 16, sh28_address(wide_name)); sh28_u32(startup, 60, 256);
    memory.store_usize(startup + 80, input); memory.store_usize(startup + 88, output_write); memory.store_usize(startup + 96, error_write);
    usize started = process.monotonic_milliseconds();
    i32 launched = sh39_capture_create_process(null, wide_command, null, null, 1, 134217732, null, wide_directory, startup, information);
    if launched == 0 { result.launch_error = sh39_capture_error(); }
    sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); if launched == 0 { return false; }
    result.launched = true; result.isolated = true; result.ticks_per_second = frequency;
    usize child = memory.load_usize(information); usize thread = memory.load_usize(information + 8); dialog.pid = sh39_host_number(information, 16, 4);
    scope sh39_capture_close_handle(child); scope sh39_capture_close_handle(thread);
    if sh39_capture_assign(job, child) == 0 { sh39_capture_kill_root(child, 1); sh39_capture_wait(child, 5000); return false; }
    result.guarded_before_execution = true;
    if sh39_capture_resume(thread) != 1 { sh39_capture_kill(job, 1); sh39_capture_wait(child, 5000); return false; }
    bool good = true; bool exited = false; bool output_closed = false; bool error_closed = false;
    while good && !(exited && output_closed && error_closed) {
        bool progressed = false;
        good = sh39_capture_drain(output_read, scratch, result.output, output_closed, progressed) && sh39_capture_drain(error_read, scratch, result.errors, error_closed, progressed);
        if !result.output.ok || !result.errors.ok { result.output_exceeded = true; good = false; }
        ptr byte counters = state + 320; sh28_u32(counters, 0, 80); usize returned = 0;
        usize[5] query = {child, sh28_address(counters), 80, 0, 0}; status sampled = sh39_host_call("K32GetProcessMemoryInfo", reinterpret(ptr byte, &query), 3, returned);
        if !sampled.ok || returned == 0 { good = false; }
        usize private_bytes = memory.load_usize(counters + 72); usize working = memory.load_usize(counters + 8);
        if private_bytes > result.peak_private { result.peak_private = private_bytes; } if working > result.peak_working_set { result.peak_working_set = working; }
        query[0] = job; query[1] = 9; query[2] = sh28_address(limits); query[3] = 144; query[4] = 0;
        sampled = sh39_host_call("QueryInformationJobObject", reinterpret(ptr byte, &query), 5, returned);
        if !sampled.ok || returned == 0 { good = false; }
        usize job_private = memory.load_usize(limits + 136); if job_private > result.peak_job_private { result.peak_job_private = job_private; }
        if result.peak_private > 268435456 || result.peak_job_private > 268435456 || result.peak_working_set > 67108864 { result.memory_exceeded = true; good = false; }
        usize[3] enumerate = {desktop, callback, sh28_address(reinterpret(ptr byte, &dialog))};
        if !sh39_hosted_windows_user("EnumDesktopWindows", reinterpret(ptr byte, &enumerate), 3, returned) || !dialog.valid { good = false; }
        if returned == 0 { dialog.empty_enumerations = dialog.empty_enumerations + 1; }
        result.elapsed_ms = process.monotonic_milliseconds() - started;
        if result.elapsed_ms >= 20000 { result.timed_out = true; good = false; }
        if !exited && sh39_capture_wait(child, 0) == 0 {
            u32 code = 0; if sh39_capture_exit(child, &code) == 0 { good = false; }
            result.exit_code = reinterpret(i32, code); result.exit_observed = true; exited = true; sh39_capture_kill(job, code);
        }
        if good && !progressed && !exited { sh39_capture_wait(child, 5); }
    }
    if !good { sh39_capture_kill(job, 124); sh39_capture_wait(child, 5000); }
    if !result.exit_observed && sh39_capture_wait(child, 0) == 0 { u32 code = 0; if sh39_capture_exit(child, &code) != 0 { result.exit_code = reinterpret(i32, code); result.exit_observed = true; } }
    usize final_tick; usize final_frequency; status finished = sh39_host_ticks(out final_tick, out final_frequency);
    if !finished.ok || final_tick < tick || final_frequency != frequency { good = false; } else { result.elapsed_ticks = final_tick - tick; }
    result.complete = good && exited && output_closed && error_closed; return result.complete && dialog.completed;
}
