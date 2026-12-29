import system.memory;
import system.process;
import system.text;

unsafe bool sh39_windows_backend_gate_user(text function, ptr byte arguments, usize count, ref usize returned) {
    status called = sh39_core_extra_call("user32.dll", function, arguments, count, returned); return called.ok;
}

struct Sh39WindowsBackendOwned { usize handle; bool destroyed; }
unsafe bool sh39_windows_backend_gate_destroy(ref Sh39WindowsBackendOwned owned) {
    if owned.handle == 0 { return owned.destroyed; } usize returned = 0; usize[1] arguments = {owned.handle};
    bool passed = sh39_windows_backend_gate_user("DestroyWindow", reinterpret(ptr byte, &arguments), 1, returned) && returned != 0;
    if passed { owned.handle = 0; owned.destroyed = true; } return passed;
}
unsafe void sh39_windows_backend_gate_cleanup(ptr byte owner) {
    ref Sh39WindowsBackendOwned owned = *reinterpret(ptr Sh39WindowsBackendOwned, owner); sh39_windows_backend_gate_destroy(owned);
}
unsafe bool sh39_windows_backend_gate_hidden(usize handle) {
    if handle == 0 { return false; } usize returned = 0; usize[1] arguments = {handle};
    if !sh39_windows_backend_gate_user("IsWindowVisible", reinterpret(ptr byte, &arguments), 1, returned) || returned != 0 { return false; }
    u32 pid = 0; usize[2] owner = {handle, sh28_address(reinterpret(ptr byte, &pid))};
    if !sh39_windows_backend_gate_user("GetWindowThreadProcessId", reinterpret(ptr byte, &owner), 2, returned) || returned == 0 { return false; }
    status current = sh39_host_call("GetCurrentProcessId", null, 0, returned); return current.ok && cast(usize, pid) == returned;
}

unsafe bool sh39_windows_backend_gate_error(ref DBuffer expected) {
    ptr byte wide = memory.alloc(65536); if wide == null { return false; } scope memory.free(wide);
    usize returned = 0; usize[7] arguments = {4608, 0, 2, 0, sh28_address(wide), 32768, 0};
    status formatted = sh39_host_call("FormatMessageW", reinterpret(ptr byte, &arguments), 7, returned);
    if !formatted.ok || returned == 0 || returned >= 32768 { return false; }
    while returned != 0 {
        usize last = sh39_host_number(wide, (returned - 1) * 2, 2); if last != 10 && last != 13 { break; } returned = returned - 1;
    }
    Sh28Bytes decoded = sh28_bytes(returned * 4 + 1); sh28_from_wide(decoded, wide, returned);
    bool passed = decoded.ok && decoded.length != 0; if passed { d_put(expected, "error="); d_put(expected, sh28_view(decoded)); }
    sh28_free(decoded); return passed && expected.ok;
}

unsafe bool sh39_windows_backend_gate_case(text executable, text directory, text title, usize units, bool long_title,
    ref DBuffer rows, ref Sh39CoreRun run) {
    usize user_library; status opened = sh28_platform_library_open("user32.dll", out user_library); if !opened.ok { return false; }
    scope sh28_platform_library_close(user_library);
    ptr byte class_name = sh28_platform_utf16("STATIC"); ptr byte caption = sh28_platform_utf16(title);
    if class_name == null || caption == null { memory.free(class_name); memory.free(caption); return false; }
    scope memory.free(class_name); scope memory.free(caption);
    usize[12] create = {0, sh28_address(class_name), sh28_address(caption), 0, 0, 0, 1, 1, 0, 0, 0, 0}; usize returned = 0;
    bool created = sh39_windows_backend_gate_user("CreateWindowExW", reinterpret(ptr byte, &create), 12, returned) && returned != 0;
    Sh39WindowsBackendOwned owned = Sh39WindowsBackendOwned{handle = returned, destroyed = false};
    ptr byte owner = reinterpret(ptr byte, &owned); scope sh39_windows_backend_gate_cleanup(owner);
    bool hidden_before = created && sh39_windows_backend_gate_hidden(owned.handle);
    DBuffer expected_error = d_buffer_create(65536); bool formatted = sh39_windows_backend_gate_error(expected_error);
    DBuffer command = d_buffer_create(262144); sh39_host_quote(command, executable); d_put_byte(command, 32); d_put_usize(command, owned.handle); d_put_byte(command, 32);
    if long_title { sh39_host_quote(command, "--long"); } else { sh39_host_quote(command, title); }
    Sh39Capture capture = sh39_capture_create(2097152); ptr byte capture_owner = reinterpret(ptr byte, &capture); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = hidden_before && formatted && sh39_core_run(command, directory, 30000, 268435456, 67108864, 2097152, capture, run.observations) && capture.exit_code == 0;
    DBuffer expected_title = d_buffer_create(65536); d_put(expected_title, "title="); d_put(expected_title, title);
    bool matches = ran && native_contains(d_buffer_text(capture.output), "unicode PASS") && native_contains(d_buffer_text(capture.output), "SH28-WINDOWS-NATIVE PASS") &&
        native_contains(d_buffer_text(capture.output), d_buffer_text(expected_title)) && native_contains(d_buffer_text(capture.output), d_buffer_text(expected_error));
    bool hidden_after = created && sh39_windows_backend_gate_hidden(owned.handle);
    bool destroyed = sh39_windows_backend_gate_destroy(owned);
    DBuffer label = d_buffer_create(64); d_put(label, "owned_hidden_title_"); d_put_usize(label, units);
    bool passed = created && hidden_before && matches && hidden_after && destroyed;
    sh39_platform_check(run.checks, d_buffer_text(label), passed);
    if rows.length != 0 { d_put_byte(rows, 44); } d_put(rows, "{\"title_units\":"); d_put_usize(rows, units);
    d_put(rows, ",\"owned_and_hidden_before\":"); native_put_bool(rows, hidden_before); d_put(rows, ",\"owned_and_hidden_after\":"); native_put_bool(rows, hidden_after);
    d_put(rows, ",\"destroyed\":"); native_put_bool(rows, destroyed); d_put(rows, ",\"status\":"); sh39_put_status(rows, passed); d_put_byte(rows, 125);
    d_buffer_destroy(expected_error); d_buffer_destroy(command); d_buffer_destroy(expected_title); d_buffer_destroy(label); return passed && rows.ok;
}

unsafe bool sh39_windows_backend_gate_alone(text executable, ref DBuffer rows, ref Sh39CoreRun run) {
    text directory = sh39_library_join(run.output, "copied-alone"); text copied = sh39_library_join(directory, "windows.exe");
    DBuffer digest = d_buffer_create(65); bool ready = sh39_library_mkdir(directory) && cli_workflow_sha256(executable, digest) && sh39_content_gate_copy(executable, copied) &&
        sh39_hash_matches(copied, d_buffer_text(digest)) && sh39_windows_backend_gate_imports(copied);
    sh39_platform_check(run.checks, "copied_alone_image_identity_and_imports", ready);
    bool passed = ready;
    if ready {
        passed = sh39_windows_backend_gate_case(copied, directory, "", 0, false, rows, run) && passed;
        passed = sh39_windows_backend_gate_case(copied, directory, "OpenC Україна 世界 🙂", 19, false, rows, run) && passed;
        DBuffer long_title = d_buffer_create(32760); usize index = 0; while index < 32760 { d_put_byte(long_title, 88); index = index + 1; }
        passed = long_title.ok && sh39_windows_backend_gate_case(copied, directory, d_buffer_text(long_title), 32760, true, rows, run) && passed;
        d_buffer_destroy(long_title);
    }
    bool only_image = ready && sh39_content_gate_only(directory, "windows.exe\n") && sh39_hash_matches(copied, d_buffer_text(digest));
    sh39_platform_check(run.checks, "copied_alone_only_windows_exe_and_unchanged", only_image);
    bool removed = sh39_benchmark_portfolio_remove_tree(run.output, "copied-alone", 0); sh39_platform_check(run.checks, "owned_alone_directory_removed", removed);
    d_buffer_destroy(digest); sh28_platform_release_text(directory); sh28_platform_release_text(copied); return passed && only_image && removed;
}
