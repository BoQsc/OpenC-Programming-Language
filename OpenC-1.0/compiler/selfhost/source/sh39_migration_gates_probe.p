import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_migration_probe_denied(text executable, text arguments, bool search, ref usize error) {
    error = 0;
    if !sh39_capture_text_valid(executable) || !sh39_capture_text_valid(arguments) { return false; }
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, executable); d_put(command, arguments);
    ptr byte application = null; if !search { application = sh28_platform_utf16(executable); }
    ptr byte wide = null; if command.ok { wide = sh28_platform_utf16(d_buffer_text(command)); } d_buffer_destroy(command);
    ptr byte state = memory.alloc(160);
    if wide == null || state == null || (!search && application == null) { memory.free(application); memory.free(wide); memory.free(state); return false; }
    scope memory.free(application); scope memory.free(wide); scope memory.free(state);
    usize cursor = 0; while cursor < 160 { *(state + cursor) = cast(byte, 0); cursor = cursor + 1; }
    sh28_u32(state, 0, 104);
    bool launched = sh39_capture_create_process(application, wide, null, null, 0, 134217732, null, null, state, state + 112) != 0;
    if !launched { error = sh39_capture_error(); return error == 2 || error == 3 || error == 5 || error == 367 || error == 1260; }
    usize child = memory.load_usize(state + 112); usize thread = memory.load_usize(state + 120);
    sh39_capture_kill_root(child, 1); sh39_capture_wait(child, 5000);
    sh39_capture_close_handle(thread); sh39_capture_close_handle(child); return false;
}

unsafe bool sh39_migration_probe_unreadable(ref Sh39FilesHost host, text filename, ref usize error) {
    error = 0;
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    usize handle = sh39_capture_open(wide, 2147483648, 7, null, 3, 128, 0);
    if handle != ~cast(usize, 0) { sh39_capture_close_handle(handle); return false; }
    error = sh39_files_os(host, 12, 0, 0, 0, 0, 0, 0, 0, 0); return error == 5;
}

unsafe bool sh39_migration_probe_environment(ref Sh39FilesHost host) {
    text[7] names = {"PATH", "COMSPEC", "PYTHONHOME", "PYTHONPATH", "PSModulePath", "OPENC_HOME", "OPENC_ROOT"};
    usize index = 0; bool okay = true;
    while index < 7 {
        DBuffer bytes = d_buffer_create(65536); bool existed = false;
        bool read = sh39_files_environment_get(host, names[index], bytes, existed);
        okay = read && existed && bytes.length == 2 && *(bytes.data) == cast(byte, 0) && *(bytes.data + 1) == cast(byte, 0) && okay;
        d_buffer_destroy(bytes); index = index + 1;
    }
    return okay;
}

unsafe bool sh39_migration_probe_write(ref Sh39FilesHost host, text directory) {
    text filename = sh39_library_join(directory, "migration-write-control.bin");
    DBuffer expected = d_buffer_create(64); d_put(expected, "SH39 isolated write 世界🙂"); d_put_byte(expected, 0); d_put_byte(expected, 255);
    bool written = sh39_files_write(host, filename, expected);
    DBuffer actual = sh39_files_read(host, filename, 128); bool equal = written && sh39_library_same(expected, actual);
    d_buffer_destroy(actual); d_buffer_destroy(expected);
    bool removed = false;
    if written {
        ptr byte wide = sh28_platform_utf16(filename);
        if wide != null { removed = sh39_files_os(host, 13, sh28_address(wide), 0, 0, 0, 0, 0, 0, 0) != 0; } memory.free(wide);
    }
    return equal && removed;
}

unsafe bool sh39_migration_probe_system(ref Sh39FilesHost host, ref DBuffer system) {
    usize address; status found = sh28_platform_symbol(host.kernel, "GetSystemDirectoryW", out address); if !found.ok { return false; }
    ptr byte wide = memory.alloc(65536); if wide == null { return false; } scope memory.free(wide);
    usize[2] arguments = {sh28_address(wide), 32768}; usize units = sh28_platform_call(address, reinterpret(ptr byte, &arguments), 2);
    if units == 0 || units >= 32768 || system.length != 0 || system.capacity < 131073 { return false; }
    usize bytes = sh39_files_os(host, 18, 65001, 128, sh28_address(wide), units, sh28_address(system.data), system.capacity - 1, 0, 0);
    if bytes == 0 || bytes >= system.capacity { return false; } system.length = bytes; return system.ok;
}

unsafe i32 sh39_migration_isolation_probe_command() {
    if process.argument_count() != 5 || process.argument(0) != "tool" || process.argument(1) != "migration-isolation-probe" { return 64; }
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    DBuffer report = d_buffer_create(16384); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    text image = process.executable_path(); DBuffer own_image = sh39_library_read(image, 33554432);
    bool readable = own_image.ok && own_image.length >= 256 && *(own_image.data) == cast(byte, 77) && *(own_image.data + 1) == cast(byte, 90);
    d_buffer_destroy(own_image);
    bool writable = host.ok && sh39_migration_probe_write(host, process.argument(2));
    usize original_error = 0; usize project_error = 0;
    bool original_denied = host.ok && sh39_migration_probe_unreadable(host, process.argument(3), original_error);
    bool project_denied = host.ok && sh39_migration_probe_unreadable(host, process.argument(4), project_error);
    bool environment = host.ok && sh39_migration_probe_environment(host);
    bool controls = readable && writable && original_denied && project_denied && environment;
    usize child_error = 0; bool child_denied = false;
    if readable { child_denied = sh39_migration_probe_denied(image, " eval 1+2", false, child_error) && (child_error == 5 || child_error == 367 || child_error == 1260); }
    d_put(report, "{\"schema\":\"openc.sh39.migration_isolation_probe.v1\",\"executable\":"); sh39_library_json(report, image);
    d_put(report, ",\"copied_image_readable\":"); native_put_bool(report, readable); d_put(report, ",\"isolated_write_read_cleanup\":"); native_put_bool(report, writable);
    d_put(report, ",\"original_image_read_denied\":"); native_put_bool(report, original_denied); d_put(report, ",\"original_image_error\":"); d_put_usize(report, original_error);
    d_put(report, ",\"original_project_read_denied\":"); native_put_bool(report, project_denied); d_put(report, ",\"original_project_error\":"); d_put_usize(report, project_error);
    d_put(report, ",\"environment_sanitized\":"); native_put_bool(report, environment); d_put(report, ",\"copied_child_creation_denied\":"); native_put_bool(report, child_denied);
    d_put(report, ",\"copied_child_error\":"); d_put_usize(report, child_error); d_put(report, ",\"expected_foreign_attempts\":8,\"foreign_attempts\":[");
    DBuffer system = d_buffer_create(131073); ptr byte system_owner = reinterpret(ptr byte, &system); scope d_buffer_destroy_owner(system_owner);
    bool system_found = host.ok && sh39_migration_probe_system(host, system);
    text[6] names = {"python.exe", "python3.exe", "py.exe", "powershell.exe", "pwsh.exe", "cmd.exe"};
    usize index = 0; usize denied = 0;
    while controls && child_denied && system_found && index < 8 {
        text executable = ""; bool search = index < 6;
        if search { executable = names[index]; }
        else if index == 6 { executable = sh39_library_join(d_buffer_text(system), "cmd.exe"); }
        else { executable = sh39_library_join(d_buffer_text(system), "WindowsPowerShell/v1.0/powershell.exe"); }
        text arguments = " --version"; if index == 3 || index == 4 || index == 7 { arguments = " -NoProfile -NonInteractive -Command exit"; }
        if index == 5 || index == 6 { arguments = " /d /c exit 0"; }
        usize error = 0; bool blocked = sh39_migration_probe_denied(executable, arguments, search, error);
        if blocked { denied = denied + 1; }
        if index != 0 { d_put_byte(report, 44); } d_put(report, "{\"executable\":"); sh39_library_json(report, executable);
        d_put(report, ",\"implicit_search\":"); native_put_bool(report, search); d_put(report, ",\"creation_denied\":"); native_put_bool(report, blocked);
        d_put(report, ",\"win32_error\":"); d_put_usize(report, error); d_put_byte(report, 125); index = index + 1;
    }
    bool passed = controls && child_denied && system_found && index == 8 && denied == 8;
    d_put(report, "],\"foreign_attempts_observed\":"); d_put_usize(report, index); d_put(report, ",\"foreign_attempts_denied\":"); d_put_usize(report, denied);
    d_put(report, ",\"partial\":"); native_put_bool(report, index != 8); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    if !report.ok { return 1; } io.print(d_buffer_text(report)); if passed { return 0; } return 1;
}
