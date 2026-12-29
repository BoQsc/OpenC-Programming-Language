import system.file;
import system.io;
import system.process;
import system.text;

unsafe void sh39_process_exit_source(ref DBuffer source, usize index) {
    text[4] codes = {"7", "-1", "-2147483648", "2147483647"};
    d_put(source, "import system.io; import system.process;\n");
    d_put(source, "i32 main() { io.println(\"exit-probe\"); ");
    if index % 2 == 0 { d_put(source, "process.exit("); } else { d_put(source, "system.process.exit("); }
    d_put(source, codes[index % 4]); d_put(source, "); io.println(\"unreachable\"); return 0; }\n");
}

unsafe bool sh39_process_exit_case(ref Sh39ReferenceGate gate, usize index) {
    DBuffer name = d_buffer_create(64); d_put(name, "process-exit-"); d_put_usize(name, index);
    DBuffer source = d_buffer_create(4096); DBuffer command = d_buffer_create(32768);
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    text directory = sh39_reference_path(gate.output, d_buffer_text(name));
    text program = sh39_reference_path(directory, "program.exe");
    text project = sh39_reference_path(directory, "openc.project.json");
    bool ready = cli_release_ensure_directory(directory);
    bool invalid = index >= 12 && index < 18;
    if index < 12 { sh39_process_exit_source(source, index); }
    if invalid {
        text[6] calls = {"process.exit()", "process.exit(1, 2)", "process.exit(\"7\")", "process.exit(true)", "process.exit(1.5)", "process.exit(wide)"};
        d_put(source, "import system.process; i32 main() { i64 wide = 2147483648; "); d_put(source, calls[index - 12]); d_put(source, "; return 0; }\n");
    }
    if index == 18 {
        d_put(source, "import custom.process; i32 main() { if process.exit(\"local\") != 7 { return 1; } return 0; }\n");
        ready = sh39_gate_write(sh39_reference_path(directory, "process.p"), "export i32 exit(text value) { if value == \"local\" { return 7; } return 1; }\n") && ready;
    }
    DBuffer manifest = d_buffer_create(4096);
    d_put(manifest, "{\"name\":\"process-exit-contract\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"test.main\":[\"main.p\"]");
    if index == 18 { d_put(manifest, ",\"custom.process\":[\"process.p\"]"); }
    d_put(manifest, "}}");
    ready = source.ok && manifest.ok && sh39_gate_write(sh39_reference_path(directory, "main.p"), d_buffer_text(source)) && sh39_gate_write(project, d_buffer_text(manifest)) && ready;
    i32[4] codes = {7, -1, -2147483648, 2147483647};
    bool passed = false;
    if index < 12 && index / 4 == 2 {
        source.length = 0; d_put(source, "import system.io; import system.process; io.println(\"exit-probe\"); ");
        text[4] values = {"7", "-1", "-2147483648", "2147483647"};
        if index % 2 == 0 { d_put(source, "process.exit("); } else { d_put(source, "system.process.exit("); }
        d_put(source, values[index % 4]); d_put(source, "); io.println(\"unreachable\");");
        sh39_host_quote(command, gate.compiler); d_put(command, " eval"); sh39_gate_arg(command, d_buffer_text(source));
        passed = ready && sh39_gate_run(gate, text.concat(d_buffer_text(name), "-eval"), command, gate.root, "", codes[index % 4], 15000, output, errors) && d_buffer_text(output) == "exit-probe\n" && errors.length == 0;
    } else {
        sh39_host_quote(command, gate.compiler);
        if index < 8 && index / 4 == 1 { d_put(command, " artifact --kind=module-coff-set"); sh39_gate_named(command, "--output=", sh39_reference_path(directory, "object")); sh39_gate_named(command, "--linked-exe=", program); }
        else { d_put(command, " artifact --kind=exe"); sh39_gate_named(command, "--output=", program); }
        sh39_gate_named(command, "--project=", project);
        i32 expected = 0; if invalid { expected = 1; }
        bool built = ready && sh39_gate_run(gate, text.concat(d_buffer_text(name), "-build"), command, gate.root, "", expected, 30000, output, errors);
        if invalid { passed = built && sh39_links_attributes(program) == 4294967295 && (native_contains(d_buffer_text(errors), "OPENC-") || native_contains(d_buffer_text(output), "OPENC-")); }
        else {
            command.length = 0; output.length = 0; errors.length = 0; sh39_host_quote(command, program);
            if index < 12 { expected = codes[index % 4]; }
            passed = built && sh39_gate_run(gate, text.concat(d_buffer_text(name), "-run"), command, directory, "", expected, 10000, output, errors) && errors.length == 0;
            if index == 18 { passed = passed && output.length == 0; } else { passed = passed && d_buffer_text(output) == "exit-probe\n"; }
        }
    }
    sh39_gate_case(gate, d_buffer_text(name), passed);
    d_buffer_destroy(name); d_buffer_destroy(source); d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors); d_buffer_destroy(manifest); return passed;
}

unsafe i32 sh39_process_exit_check_command() {
    if process.argument_count() != 4 { return 64; }
    text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3));
    if root == "" || output == "" { return 64; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(output);
    Sh39ReferenceGate gate = sh39_gate_create(process.executable_path(), root, output, "process-exit", false);
    sh39_gate_bind(gate, "compiler/selfhost/source/sh39_process_exit_tests.p");
    sh39_gate_bind(gate, "compiler/selfhost/source/acceptance_ranges.p");
    sh39_gate_bind(gate, "compiler/selfhost/source/ir_part3_uncached.p");
    sh39_gate_bind(gate, "compiler/selfhost/source/backend_native_runtime_part2b.p");
    sh39_gate_bind(gate, "compiler/selfhost/source/sh28_eval_hosted.p");
    usize index = 0; while index < 19 { sh39_process_exit_case(gate, index); index = index + 1; }
    Sh28Session session = sh28_session_create();
    bool compiled = sh28_session_compile(session, "import system.process; process.exit(7);", true);
    bool executed = false; if compiled { executed = sh28_session_execute(session); }
    text diagnostic = d_buffer_text(session.diagnostic);
    bool mode_error = native_contains(diagnostic, "SH37-MODE") ||
        (native_contains(diagnostic, "OPENC-CAPABILITY-ABI-001") && native_contains(diagnostic, "ExitProcess") && native_contains(diagnostic, "not a captured interactive session"));
    sh39_gate_case(gate, "captured-session-cannot-exit-host", !executed && !session.stream_output && mode_error);
    sh28_session_destroy(session);
    DBuffer report = d_buffer_create(8388608); bool passed = sh39_gate_finish(gate, 20, report);
    d_buffer_destroy(report); sh39_gate_destroy(gate);
    if passed { io.println("process-exit-20-ok"); return 0; } return 1;
}
