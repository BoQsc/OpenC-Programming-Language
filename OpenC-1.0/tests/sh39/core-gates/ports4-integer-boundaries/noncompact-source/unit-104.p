import system.file;
import system.memory;
import system.text;

text sh39_cli_case_name(usize index) {
    if index == 0 { return "help"; }
    if index == 1 { return "version"; }
    if index == 2 { return "target"; }
    if index == 3 { return "explain_active_rule"; }
    if index == 4 { return "explain_historical_diagnostic"; }
    if index == 5 { return "explain_unknown_rule"; }
    if index == 6 { return "check_valid"; }
    if index == 7 { return "check_lexical_diagnostic"; }
    if index == 8 { return "check_flow_diagnostic"; }
    if index == 9 { return "check_semantic_diagnostic"; }
    if index == 10 { return "run_demo"; }
    if index == 11 { return "run_program_arguments"; }
    return "";
}

unsafe text sh39_retained_trim(text value) {
    usize first = 0; usize last = text.byte_length(value);
    while first < last && byte_at_or_zero(value, first) <= 32 { first = first + 1; }
    while last > first && byte_at_or_zero(value, last - 1) <= 32 { last = last - 1; }
    return project_slice(value, first, last - first);
}

unsafe bool sh39_cli_record(text filename, usize index) {
    text source; status loaded = file.read_text(filename, out source);
    if !loaded.ok { return false; }
    scope sh28_platform_release_text(source);
    if !sh39_json_valid(source) { return false; }
    if index == 6 {
        text stages = sh39_json_field(source, "stages");
        return sh39_json_field(source, "schema") == "\"openc.check.v1\"" && sh39_json_field(source, "status") == "\"PASS\"" &&
            sh39_json_integer(stages, "project") == 0 && sh39_json_integer(stages, "flow") == 0 && sh39_json_integer(stages, "semantic_ir") == 0;
    }
    text diagnostics = sh39_json_field(source, "machine_diagnostics");
    text field = "project"; text expected = "ERROR OPENC-LEX-COMMENT-001";
    if index == 8 { field = "flow"; expected = "OPENC-SAFE-INIT-001"; }
    if index == 9 { field = "semantic_ir"; expected = "SEMANTIC_ERROR"; }
    text stream = sh39_decoded_field(diagnostics, field);
    bool valid = native_contains(stream, expected);
    if index == 7 { valid = valid && sh39_json_field(source, "status") == "\"FAIL\""; }
    if stream != "" { sh28_platform_release_text(stream); }
    return valid;
}

unsafe bool sh39_cli_case(ref Sh39RetainedRun run, usize index, ref DBuffer command, ref Sh39Capture capture) {
    text operation = "help";
    if index == 1 { operation = "version"; } if index == 2 { operation = "target"; }
    if index >= 3 && index <= 5 { operation = "explain"; }
    if index >= 6 && index <= 9 { operation = "check"; }
    if index >= 10 { operation = "run"; }
    sh39_scripting_command(command, run.compiler, operation);
    if index == 3 { sh39_scripting_argument(command, "OPENC-LEX-COMMENT-001"); }
    if index == 4 { sh39_scripting_argument(command, "OPENC-SAFE-INIT-001"); }
    if index == 5 { sh39_scripting_argument(command, "OPENC-NOT-A-RULE-001"); }
    text record = sh39_workflow_join(run.output, text.concat(sh39_cli_case_name(index), ".json"));
    if index >= 6 {
        text project = "demos/hello/openc.project.json";
        if index == 7 { project = "conformance/fixtures/native-projects/invalid__unterminated_block_comment.json"; }
        if index == 8 { project = "conformance/fixtures/native-projects/invalid__read_uninitialized.json"; }
        if index == 9 { project = "conformance/fixtures/native-projects/invalid__text_index.json"; }
        if index == 11 { project = "programs/D_HOSTED_CLI/openc.project.json"; }
        text project_path = sh39_workflow_join(run.root, project);
        cli_workflow_command_named_argument(command, "--project=", project_path); sh28_platform_release_text(project_path);
        if index <= 9 { cli_workflow_command_named_argument(command, "--output=", record); }
        if index == 11 { d_put(command, " --"); sh39_scripting_argument(command, "alpha"); sh39_scripting_argument(command, "two words"); }
    }
    bool completed = false;
    if run.admitted { completed = sh39_retained_observe(command, run.root, "", 120000, capture); }
    if !completed { sh28_platform_release_text(record); return false; }
    i32 expected_exit = 0; if index == 5 { expected_exit = 2; } if index >= 7 && index <= 9 { expected_exit = 1; }
    bool passed = capture.exit_code == expected_exit;
    text stdout = d_buffer_text(capture.output); text stderr = d_buffer_text(capture.errors);
    if index == 0 { passed = passed && native_contains(stdout, "openc check") && native_contains(stdout, "openc run") && native_contains(stdout, "openc explain"); }
    if index == 1 {
        text version; status loaded = file.read_text(sh39_workflow_join(run.root, "VERSION"), out version);
        if !loaded.ok { sh28_platform_release_text(record); return false; }
        DBuffer prefix = d_buffer_create(1024); d_put(prefix, "OpenC "); d_put(prefix, sh39_retained_trim(version)); d_put(prefix, "\ncompiler: OpenC self-hosted native\n");
        DBuffer executable = d_buffer_create(32768); sh39_scripting_windows_path(executable, run.compiler);
        passed = passed && prefix.ok && executable.ok && starts_with_ascii(stdout, 0, d_buffer_text(prefix)) &&
            native_contains(stdout, "build-sha256: ") && native_contains(stdout, d_buffer_text(executable));
        sh28_platform_release_text(version); d_buffer_destroy(prefix); d_buffer_destroy(executable);
    }
    if index == 2 { passed = passed && native_contains(stdout, "target: windows-x86_64-hosted\n") && native_contains(stdout, "pointer-width: 64\n") && native_contains(stdout, "backend: openc-x64-pe32\n"); }
    if index == 3 { passed = passed && native_contains(stdout, "title: Comments do not affect token meaning\n") && native_contains(stdout, "phase: lexical\n"); }
    if index == 4 { passed = passed && native_contains(stdout, "status: historical_compatibility_disclosed\n"); }
    if index == 5 { passed = passed && native_contains(stderr, "unknown OpenC rule"); }
    if index == 6 { passed = passed && stdout == "OpenC check: PASS\n"; }
    if index == 7 { passed = passed && native_contains(stderr, "error[OPENC-LEX-COMMENT-001]"); }
    if index == 8 { passed = passed && native_contains(stderr, "error[OPENC-SAFE-INIT-001]"); }
    if index == 9 { passed = passed && native_contains(stderr, "semantic acceptance rejected the project"); }
    if index >= 6 && index <= 9 { passed = passed && sh39_cli_record(record, index); }
    if index == 10 { passed = passed && stdout == "Hello, OpenC!\nWelcome to the OpenC programming language.\nThis is a demo of the Hosted I/O system.\n" && stderr == ""; }
    if index == 11 { passed = passed && stdout == "arguments: 2\n0: alpha\n1: two words\n"; }
    sh28_platform_release_text(record); return passed;
}

unsafe bool sh39_cli_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39RetainedRun run = sh39_retained_begin(compiler, root, output, "cli-regression", "scripts/verify_sh9_cli.py",
        "84da791c1caccfadd242396763f136639eb49abd124b28566647b0bd58980b29", 12, report);
    ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_retained_destroy_owner(run_owner);
    usize index = 0;
    while index < 12 {
        DBuffer command = d_buffer_create(32768); Sh39Capture capture = sh39_capture_create(4194304);
        bool passed = sh39_cli_case(run, index, command, capture);
        bool completed = capture.complete && capture.exit_observed && capture.guarded_before_execution && !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded;
        sh39_retained_row(run, sh39_cli_case_name(index), command, capture, completed, passed, report);
        sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command); index = index + 1;
    }
    return sh39_cli_case_name(index) == "" && sh39_retained_finish(run, index, report);
}
