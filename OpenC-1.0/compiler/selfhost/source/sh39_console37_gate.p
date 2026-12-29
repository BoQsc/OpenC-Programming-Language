import system.file;
import system.memory;
import system.text;

text sh39_console37_source() {
    return "import system.io;\nimport system.file;\nimport system.text;\nimport system.process;\ni32 main() {\ntext first; status first_read = io.read_line(out first); if !first_read.ok { return 1; }\ntext second; status second_read = io.read_line(out second); if !second_read.ok { return 2; }\ntext third; status third_read = io.read_line(out third); if !third_read.ok { return 3; }\ntext value = text.concat(text.concat(first, \"\\n\"), text.concat(text.concat(second, \"\\n\"), third));\nstatus written = file.write_text(\"console-result.txt\", value); if !written.ok { return 4; }\nreturn 0;\n}\n";
}

unsafe bool sh39_console37_mode(text compiler, text root, bool script, ref Sh39CoreRun suite) {
    text mode = "native"; if script { mode = "script"; }
    text directory = sh39_library_join(suite.output, mode);
    text source = sh39_console37_source(); if script { source = text.concat(source, "\nprocess.exit(main());\n"); }
    bool prepared = sh39_library_mkdir(directory) && sh39_write_new(sh39_library_join(directory, "main.p"), source) && sh39_eval_public_project(root, directory, "sh39-console37");
    prepared = sh39_library_hash_input(sh39_library_join(directory, "main.p"), 131072, suite.bindings) &&
        sh39_library_hash_input(sh39_library_join(directory, "openc.project.json"), 131072, suite.bindings) && prepared;
    text program = sh39_library_join(directory, "main.p");
    if !script {
        program = sh39_library_join(directory, "program.exe");
        DBuffer build = d_buffer_create(32768); sh39_host_quote(build, compiler); d_put(build, " build");
        cli_workflow_command_named_argument(build, "--project=", sh39_library_join(directory, "openc.project.json"));
        cli_workflow_command_named_argument(build, "--output=", program); d_put(build, " --no-cache");
        Sh39Capture built = sh39_capture_create(2097152);
        bool observed = false; if prepared { observed = sh39_core_run(build, directory, 30000, 268435456, 67108864, 2097152, built, suite.observations); }
        prepared = observed && built.exit_code == 0; d_buffer_destroy(build); sh39_capture_destroy_owner(reinterpret(ptr byte, &built));
        sh39_platform_check(suite.checks, "native_console_fixture_build", prepared);
    }
    DBuffer command = d_buffer_create(32768); ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    sh39_host_quote(command, compiler); d_put(command, " tool console37-actor "); sh39_host_quote(command, program); d_put_byte(command, 32); sh39_host_quote(command, mode);
    Sh39Capture captured = sh39_capture_create(2097152); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool completed = prepared && command.ok && sh39_process_capture_hidden_console(d_buffer_text(command), directory, 30000, captured);
    if suite.observations.length != 0 { d_put_byte(suite.observations, 44); }
    d_put(suite.observations, "{\"command\":"); cli_json_text(suite.observations, d_buffer_text(command)); d_put(suite.observations, ",\"measurement\":"); sh39_capture_report(suite.observations, captured); d_put_byte(suite.observations, 125);
    DBuffer detail = sh39_library_read(sh39_library_join(directory, "console-observation.json"), 8192); ptr byte detail_owner = reinterpret(ptr byte, &detail); scope d_buffer_destroy_owner(detail_owner);
    text record = d_buffer_text(detail);
    bool valid = completed && sh39_core_capture_ok(captured, 268435456, 67108864, 2097152) && captured.exit_code == 0 && detail.ok && sh39_json_valid(record) &&
        sh39_json_field(record, "schema") == "\"openc.sh39.console_observation.v1\"" && sh39_json_field(record, "status") == "\"PASS\"";
    text[5] required = {"hidden_owned_console", "unicode_input_written", "child_completed", "child_exit_zero", "exact_result"}; usize index = 0;
    while index < 5 { valid = valid && sh39_json_field(record, required[index]) == "true"; index = index + 1; }
    valid = valid && sh39_library_hash_input(sh39_library_join(directory, "console-observation.json"), 8192, suite.bindings);
    sh39_platform_check(suite.checks, text.concat(mode, "_actual_unicode_empty_and_final_console_lines"), valid); return valid;
}

unsafe bool sh39_console37_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39CoreRun suite = sh39_core_begin(compiler, root, output, "compiler/selfhost/verify_sh37_console.py", "109ce7c70e003a2dc7d50450b6766b95181c99ddf013cc138b0cd676593023d9", "sh39_console37_gate.p");
    ptr byte suite_owner = reinterpret(ptr byte, &suite); scope sh39_core_destroy(suite_owner);
    bool bound = sh39_platform_bind(root, "compiler/selfhost/source/sh39_console37_actor.p", suite.bindings) &&
        sh39_platform_bind(root, "compiler/selfhost/source/sh39_process_capture.p", suite.bindings) &&
        sh39_platform_bind(root, "standard_library/openc.project.json", suite.bindings);
    sh39_platform_check(suite.checks, "owned_console_actor_and_public_source_registration_bound", bound);
    if suite.disk && bound { sh39_console37_mode(compiler, root, false, suite); sh39_console37_mode(compiler, root, true, suite); }
    return sh39_core_finish(suite, "sh37-console", report);
}
