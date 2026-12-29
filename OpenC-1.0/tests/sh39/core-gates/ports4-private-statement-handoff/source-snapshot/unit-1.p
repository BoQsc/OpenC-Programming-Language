import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

usize sh39_size_target() { return 12582912; }
usize sh39_size_warning() { return 20971520; }

unsafe status sh39_file_size(text path, out usize bytes) {
    ptr byte wide = sh28_platform_utf16(path);
    if wide == null { return status{code = 2}; }
    scope memory.free(wide);
    usize library;
    status opened = sh28_platform_library_open("kernel32.dll", out library);
    if !opened.ok { return opened; }
    scope sh28_platform_library_close(library);
    usize procedure;
    status found = sh28_platform_symbol(library, "GetFileAttributesExW", out procedure);
    if !found.ok { return found; }
    ptr byte information = memory.alloc(40);
    ptr byte arguments = memory.alloc(24);
    if information == null || arguments == null {
        memory.free(information); memory.free(arguments);
        return status{code = 3};
    }
    scope memory.free(information); scope memory.free(arguments);
    memory.store_usize(arguments, sh28_address(wide));
    memory.store_usize(arguments + 8, 0);
    memory.store_usize(arguments + 16, sh28_address(information));
    if sh28_platform_call(procedure, arguments, 3) == 0 { return status{code = 3}; }
    if (sh28_read32(information, 0) & 16) != 0 { return status{code = 2}; }
    bytes = sh28_read32(information, 28) * cast(usize, 4294967296) + sh28_read32(information, 32);
    return status{code = 0};
}

unsafe i32 sh39_size_command() {
    text input = process.executable_path();
    text output = "";
    bool selected = false;
    usize argument = 2;
    while argument < process.argument_count() {
        text option = process.argument(argument);
        if cli_has_prefix(option, "--input=") && !selected {
            input = cli_remove_prefix(option, "--input="); selected = true;
        } else if cli_has_prefix(option, "--output=") && text.byte_length(output) == 0 {
            output = cli_remove_prefix(option, "--output=");
        } else if option != "--json" {
            io.error("usage: openc tool size [--input=FILE] [--output=REPORT.json] [--json]\n");
            return 64;
        }
        argument = argument + 1;
    }
    usize bytes;
    status measured = sh39_file_size(input, out bytes);
    if !measured.ok { io.error("Could not measure the selected file.\n"); return 1; }
    DBuffer report = d_buffer_create(text.byte_length(input) * 6 + 32768);
    ptr byte report_owner = reinterpret(ptr byte, &report);
    scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.size.v1\",\"scope\":\"size-only-not-qualification\",\"path\":");
    cli_json_text(report, input);
    d_put(report, ",\"bytes\":"); d_put_usize(report, bytes);
    d_put(report, ",\"target_bytes\":"); d_put_usize(report, sh39_size_target());
    d_put(report, ",\"revision_warning_bytes\":"); d_put_usize(report, sh39_size_warning());
    d_put(report, ",\"within_target\":");
    if bytes <= sh39_size_target() { d_put(report, "true"); } else { d_put(report, "false"); }
    d_put(report, ",\"revision_required\":");
    if bytes >= sh39_size_warning() { d_put(report, "true"); } else { d_put(report, "false"); }
    d_put(report, ",\"target_deviation_bytes\":");
    if bytes < sh39_size_target() { d_put(report, "-"); d_put_usize(report, sh39_size_target() - bytes); }
    else { d_put_usize(report, bytes - sh39_size_target()); }
    sh39_size_sections(input, bytes, report);
    if input == process.executable_path() { sh39_size_bundle(report); }
    d_put(report, "}\n");
    if !report.ok { return 1; }
    if text.byte_length(output) != 0 {
        status written = file.write_text(output, d_buffer_text(report));
        if !written.ok { io.error("Could not write the size report.\n"); return 1; }
    }
    io.print(d_buffer_text(report));
    if bytes >= sh39_size_warning() { return 3; }
    if bytes > sh39_size_target() { return 2; }
    return 0;
}

unsafe i32 sh39_tool_command() {
    if process.argument_count() >= 2 {
        text command = process.argument(1);
        if command == "size" { return sh39_size_command(); }
        if command == "codec-check" { return sh39_codec_command(); }
        if command == "literal-convert" { return sh39_literal_convert_command(); }
        if command == "capture-check" { return sh39_capture_check(); }
        if command == "runtime-check" { return sh39_compiler_check_command(); }
        if command == "live-check" { return sh39_live_check(); }
        if command == "retention-check" { return sh39_retention_command(); }
        if command == "profile-eval" { return sh39_profile_eval_command(); }
        if command == "capture-actor" { return sh39_capture_actor(); }
        if command == "metadata" { return sh39_metadata_command(); }
        if command == "register" { return sh39_register_command(); }
        if command == "reference" { return sh39_reference_command(); }
        if command == "resources" { return sh39_resources_command(); }
        if command == "assets" { return sh39_assets_command(); }
        if command == "bootstrap" { return sh39_bootstrap_command(); }
        if command == "qualify" { return sh39_qualify_command(); }
        if command == "workflow" { return sh39_workflow_command(); }
        if command == "ci" { return sh39_ci_command(); }
        if command == "worker-resource-relay" { return sh39_lifetime_worker_relay_command(); }
        if command == "content-cache-worker" && process.argument_count() == 3 { return sh39_content_gate_cache_worker(process.argument(2)); }
        if command == "host" || command == "measure" { return sh39_host_command(); }
        if command == "audit" { return sh39_audit_command(); }
        if command != "help" && command != "--help" {
            io.error("Unknown or not yet integrated OpenC tool command. Use openc tool help.\n");
            return 64;
        }
    }
    io.println("OpenC embedded automation tools");
    io.println("  openc tool size [--input=FILE] [--output=REPORT.json]");
    io.println("  openc tool metadata|reference|resources|assets|register [--root=ROOT] [--check]");
    io.println("  openc tool bootstrap|qualify|workflow [--root=ROOT] [--output=DIRECTORY]");
    io.println("  openc tool host|measure|audit [OPTIONS]");
    io.println("Size goal: 12 MiB. At 20 MiB, architecture revision is required.");
    return 0;
}
