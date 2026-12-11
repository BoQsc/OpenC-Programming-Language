import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

bool sh28_source_file(text value) {
    usize length = text.byte_length(value);
    return length > 2 && project_slice(value, length - 2, 2) == ".p";
}

unsafe void sh28_cli_host(ref Sh28Host host) {
    sh28_host_bind(host, 74, "kernel32.dll", "GetTempPathW");
    sh28_host_bind(host, 75, "kernel32.dll", "DeleteFileW");
    sh28_host_bind(host, 76, "kernel32.dll", "RemoveDirectoryW");
    sh28_host_bind(host, 77, "kernel32.dll", "WaitForSingleObject");
    sh28_host_bind(host, 78, "kernel32.dll", "SetFileAttributesW");
    sh28_host_bind(host, 79, "kernel32.dll", "MoveFileExW");
}

unsafe void sh28_cli_remove(ref Sh28Host host, text name, bool directory) {
    ptr byte wide = sh28_platform_utf16(name); if wide == null { return; }
    usize operation = 75; if directory { operation = 76; }
    sh28_os(host, operation, sh28_platform_word(wide), 0, 0, 0, 0, 0);
    memory.free(wide);
}

unsafe status sh28_cli_temporary(ref Sh28Host host, out text directory) {
    usize units = sh28_os(host, 74, 2048, sh28_address(host.scratch), 0, 0, 0, 0);
    if units == 0 || units >= 2048 { return status{code = 1}; }
    Sh28Bytes base = sh28_bytes(8192);
    ptr byte base_cleanup_owner = reinterpret(ptr byte, &base); scope sh28_free_owner(base_cleanup_owner);
    sh28_from_wide(base, host.scratch, units);
    usize attempt = 0;
    bool found = false;
    DBuffer candidate = d_buffer_create(9000);
    while attempt < 64 {
        candidate.length = 0;
        d_put(candidate, sh28_view(base)); d_put(candidate, "openc-sh28-");
        d_put_usize(candidate, sh28_os(host, 26, 0, 0, 0, 0, 0, 0));
        d_put(candidate, "-"); d_put_usize(candidate, sh28_os(host, 27, 0, 0, 0, 0, 0, 0));
        d_put(candidate, "-"); d_put_usize(candidate, attempt);
        status created = sh28_template_create_directory(d_buffer_text(candidate));
        if created.ok { found = true; break; }
        attempt = attempt + 1;
    }
    if !found { d_buffer_destroy(candidate); return status{code = 1}; }
    directory = d_buffer_text(candidate); return status{code = 0};
}

unsafe i32 sh28_cli_launch(ref Sh28Host host, text executable, usize argument_start) {
    Sh28Bytes command = sh28_bytes(65536);
    ptr byte command_cleanup_owner = reinterpret(ptr byte, &command); scope sh28_free_owner(command_cleanup_owner);
    ptr byte host_cleanup_owner = reinterpret(ptr byte, &host);
    sh28_quote(command, executable);
    usize argument = argument_start;
    while argument < process.argument_count() {
        sh28_put(command, " "); sh28_quote(command, process.argument(argument)); argument = argument + 1;
    }
    if !command.ok { io.error("error: program command exceeds 64 KiB\n"); return 2; }
    Sh28Bytes wide = sh28_wide(sh28_view(command)); scope sh28_free(wide);
    ptr byte startup = memory.alloc(104); ptr byte information = memory.alloc(24);
    if startup == null || information == null { memory.free(startup); memory.free(information); return 1; }
    scope memory.free(startup); scope memory.free(information);
    sh28_u32(startup, 0, 104); sh28_u32(startup, 60, 256);
    memory.store_usize(startup + 80, sh28_os(host, 1, ~cast(usize, 9), 0, 0, 0, 0, 0));
    memory.store_usize(startup + 88, sh28_os(host, 1, ~cast(usize, 10), 0, 0, 0, 0, 0));
    memory.store_usize(startup + 96, sh28_os(host, 1, ~cast(usize, 11), 0, 0, 0, 0, 0));
    usize job = sh28_os(host, 20, 0, 0, 0, 0, 0, 0);
    if job == 0 { return 1; } scope sh28_close_owner(host_cleanup_owner, job);
    ptr byte limits = memory.alloc(144); if limits == null { return 1; }
    scope memory.free(limits); sh28_u32(limits, 16, 8192);
    if sh28_os(host, 21, job, 9, sh28_address(limits), 144, 0, 0) == 0 { return 1; }
    usize launch_flags = 4;
    bool console_stream = false;
    usize stream_index = 0;
    while stream_index < 3 {
        usize stream_handle = sh28_os(host, 1, ~cast(usize, 9 + stream_index), 0, 0, 0, 0, 0);
        if sh28_os(host, 2, stream_handle, sh28_address(host.scratch), 0, 0, 0, 0) != 0 { console_stream = true; }
        stream_index = stream_index + 1;
    }
    if !console_stream { launch_flags = launch_flags + 134217728; }
    usize created = sh28_os12(host, 13, 0, sh28_address(wide.data), 0, 0, 1, launch_flags, 0, 0,
        sh28_address(startup), sh28_address(information), 0, 0);
    if created == 0 { io.error("error: compiled program could not be launched\n"); return 1; }
    usize child = memory.load_usize(information); usize thread = memory.load_usize(information + 8);
    scope sh28_close_owner(host_cleanup_owner, child); scope sh28_close_owner(host_cleanup_owner, thread);
    if sh28_os(host, 22, job, child, 0, 0, 0, 0) == 0 {
        sh28_os(host, 57, child, 1, 0, 0, 0, 0); return 1;
    }
    if sh28_os(host, 24, thread, 0, 0, 0, 0, 0) != 1 { io.error("error: compiled program could not be resumed\n"); return 1; }
    if sh28_os(host, 77, child, 4294967295, 0, 0, 0, 0) != 0 { return 1; }
    if sh28_os(host, 25, child, sh28_address(host.scratch), 0, 0, 0, 0) == 0 { return 1; }
    return cast(i32, sh28_read32(host.scratch, 0));
}

unsafe i32 sh28_file_command(bool run) {
    text source = path.join(process.current_directory(), process.argument(1));
    text output = ""; text timings = ""; usize argument_start = process.argument_count();
    usize at = 2;
    while at < process.argument_count() {
        text option = process.argument(at);
        if run && option == "--" { argument_start = at + 1; break; }
        if !run && starts_with_ascii(option, 0, "--output=") && text.byte_length(output) == 0 {
            output = cli_remove_prefix(option, "--output=");
        } else if !run && starts_with_ascii(option, 0, "--timings=") && text.byte_length(timings) == 0 {
            timings = cli_remove_prefix(option, "--timings=");
        } else if !run && option == "--no-cache" { }
        else { io.error("usage: openc build FILE.p [--output=PROGRAM.exe] | run FILE.p [-- ARGS...]\n"); return 2; }
        at = at + 1;
    }
    if text.byte_length(output) == 0 && !run {
        DBuffer default_output = d_buffer_create(text.byte_length(source) + 8);
        d_put(default_output, project_slice(source, 0, text.byte_length(source) - 2));
        d_put(default_output, ".exe"); output = d_buffer_text(default_output);
    }
    Sh28Host host = sh28_host();
    ptr byte host_cleanup_owner = reinterpret(ptr byte, &host); scope sh28_host_free_owner(host_cleanup_owner); sh28_cli_host(host);
    text temporary; status made = sh28_cli_temporary(host, out temporary);
    if !made.ok { io.error("error: cannot create owned temporary build directory\n"); return 1; }
    scope sh28_platform_release_text(temporary);
    text project = path.join(temporary, "openc.project.json");
    text program = output; if run { program = path.join(temporary, "program.exe"); }
    DBuffer manifest = d_buffer_create(32768); ptr byte manifest_cleanup_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_cleanup_owner);
    d_put(manifest, "{\"name\":\"sh28-program\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"sh28.program\":[");
    // Manifest source spans are literal paths in the shared project loader.
    // Use forward separators so JSON escaping cannot multiply backslashes in
    // subsequent diagnostics or source identity comparisons.
    sh28_eval_modules_json_path(manifest, source);
    d_put(manifest, "]");
    d_put(manifest, "}}");
    if !sh38_native_sdk_closure(manifest) {
        sh28_cli_remove(host, temporary, true);
        io.error("error[OPENC-SCRIPT-MODULE-LIMIT]: native dependency manifest exceeds its bounded capacity\n"); return 1;
    }
    status written = file.write_text(project, d_buffer_text(manifest));
    i32 result = 1;
    if written.ok && manifest.ok { result = build_default_windows_options(project, program, timings, false); }
    if result == 0 && run { result = sh28_cli_launch(host, program, argument_start); }
    sh28_cli_remove(host, project, false);
    if run {
        sh28_cli_remove(host, program, false);
        DBuffer record = d_buffer_create(text.byte_length(program) + 16);
        d_put(record, program); d_put(record, ".build.json");
        sh28_cli_remove(host, d_buffer_text(record), false); d_buffer_destroy(record);
    }
    sh28_cli_remove(host, temporary, true);
    return result;
}

unsafe i32 sh28_run_project(text project, usize argument_start) {
    Sh28Host host = sh28_host();
    ptr byte host_cleanup_owner = reinterpret(ptr byte, &host); scope sh28_host_free_owner(host_cleanup_owner); sh28_cli_host(host);
    text temporary; status made = sh28_cli_temporary(host, out temporary);
    if !made.ok { io.error("error: cannot create owned temporary build directory\n"); return 1; }
    scope sh28_platform_release_text(temporary);
    text program = path.join(temporary, "program.exe");
    i32 result = build_default_windows_options(project, program, "", false);
    if result == 0 { result = sh28_cli_launch(host, program, argument_start); }
    sh28_cli_remove(host, program, false);
    DBuffer record = d_buffer_create(text.byte_length(program) + 16);
    d_put(record, program); d_put(record, ".build.json");
    sh28_cli_remove(host, d_buffer_text(record), false); d_buffer_destroy(record);
    sh28_cli_remove(host, temporary, true);
    return result;
}
