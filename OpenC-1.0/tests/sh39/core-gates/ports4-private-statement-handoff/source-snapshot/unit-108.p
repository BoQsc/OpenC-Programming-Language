import system.file;
import system.memory;
import system.text;

text sh39_project_case_name(usize index) {
    if index == 0 { return "help"; }
    if index == 1 { return "fmt_check_detects_change"; }
    if index == 2 { return "fmt_write"; }
    if index == 3 { return "fmt_idempotent_check"; }
    if index == 4 { return "fmt_project"; }
    if index == 5 { return "fmt_rejects_invalid_source"; }
    if index == 6 { return "info_context"; }
    if index == 7 { return "info_json_stdout"; }
    if index == 8 { return "info_sources"; }
    if index == 9 { return "info_modules"; }
    if index == 10 { return "info_dependencies"; }
    if index == 11 { return "info_target"; }
    if index == 12 { return "info_types"; }
    if index == 13 { return "info_limits"; }
    if index == 14 { return "test_list_is_name_sorted"; }
    if index == 15 { return "test_filter_no_run"; }
    if index == 16 { return "test_direct_project"; }
    if index == 17 { return "test_manifest_executes"; }
    if index == 18 { return "test_language_failure"; }
    if index == 19 { return "test_assertion_failure"; }
    if index == 20 { return "test_rejects_unsupported_target"; }
    return "";
}

text sh39_project_info_key(usize index) {
    if index == 8 { return "sources"; } if index == 9 { return "modules"; }
    if index == 10 { return "dependencies"; } if index == 11 { return "target"; }
    if index == 12 { return "types"; } if index == 13 { return "limits"; } return "";
}

unsafe bool sh39_project_failure_manifest(text filename, text project, text name, usize expected) {
    DBuffer document = d_buffer_create(32768);
    d_put(document, "{\"schema\":\"openc.test_manifest.v1\",\"tests\":[{\"name\":"); cli_json_text(document, name);
    d_put(document, ",\"project\":"); cli_json_text(document, project); d_put(document, ",\"expected_exit\":"); d_put_usize(document, expected); d_put(document, "}]}");
    bool written = document.ok && sh39_write_new(filename, d_buffer_text(document)); d_buffer_destroy(document); return written;
}

unsafe bool sh39_project_prepare(ref Sh39RetainedRun run) {
    text source = sh39_workflow_join(run.output, "format-fixture.p");
    text project = sh39_workflow_join(run.output, "openc.project.json");
    text invalid = sh39_workflow_join(run.output, "invalid.p");
    bool written = run.admitted && sh39_write_new(source, "unsafe   void main(){usize value=1;value+=1;value<<=1;io.println(\"SH-10\");}\r\n") &&
        sh39_write_new(project, "{\"name\":\"sh10-format-fixture\",\"version\":\"1.0.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64-hosted\",\"modules\":{\"sh10.fixture\":[\"format-fixture.p\"]},\"output_directory\":\"build\"}\n") &&
        sh39_write_new(invalid, "unsafe void main( {\n") &&
        sh39_project_failure_manifest(sh39_workflow_join(run.output, "language-failure.tests.json"),
            sh39_workflow_join(run.root, "conformance/fixtures/native-projects/invalid__text_index.json"), "language-failure", 0) &&
        sh39_project_failure_manifest(sh39_workflow_join(run.output, "assertion-failure.tests.json"),
            sh39_workflow_join(run.root, "demos/hello/openc.project.json"), "assertion-failure", 7);
    sh28_platform_release_text(source); sh28_platform_release_text(project); sh28_platform_release_text(invalid); return written;
}

unsafe bool sh39_project_empty_array(text source) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(source, state, 91) || !project_json_take(source, state, 93) { return false; }
    project_json_skip_space(source, state); return !state.failed && state.cursor == text.byte_length(source);
}

unsafe bool sh39_project_result(text source, usize index) {
    if !sh39_json_valid(source) { return false; }
    if index == 1 { return sh39_json_field(source, "schema") == "\"openc.format.v1\"" && sh39_json_field(source, "status") == "\"WOULD_CHANGE\"" && sh39_json_integer(source, "changed") == 1; }
    if index == 2 { return sh39_json_field(source, "status") == "\"PASS\"" && sh39_json_field(source, "mode") == "\"write\""; }
    if index == 4 { return sh39_json_integer(source, "files") == 1 && sh39_json_integer(source, "changed") == 0; }
    if index == 6 { return sh39_json_field(source, "schema") == "\"openc.tool_context.v1\"" && sh39_json_field(source, "view") == "\"context\"" &&
        sh39_json_field(sh39_json_field(source, "implementation"), "language") == "\"OpenC\"" && sh39_project_empty_array(sh39_json_field(source, "dependencies")); }
    if index == 7 { return sh39_json_field(source, "schema") == "\"openc.tool_context.v1\""; }
    if index >= 8 && index <= 13 {
        text key = sh39_project_info_key(index); DBuffer quoted = d_buffer_create(64); cli_json_text(quoted, key);
        bool matches = quoted.ok && sh39_json_field(source, "view") == d_buffer_text(quoted) && sh39_json_field(source, key) != "";
        d_buffer_destroy(quoted); return matches;
    }
    text summary = sh39_json_field(source, "summary"); text results = sh39_json_field(source, "results");
    JsonState state = JsonState{cursor = 0, failed = false};
    text first = sh39_scripting_next(results, state);
    if index == 14 {
        text second = sh39_scripting_next(results, state); text third = sh39_scripting_next(results, state);
        return !state.failed && sh39_json_field(source, "mode") == "\"list\"" && sh39_json_field(first, "name") == "\"calculator\"" &&
            sh39_json_field(second, "name") == "\"hello\"" && sh39_json_field(third, "name") == "\"ownership\"" && sh39_scripting_next(results, state) == "";
    }
    if index == 15 { return sh39_json_field(source, "mode") == "\"no-run\"" && sh39_json_integer(source, "requested_jobs") == 3 &&
        sh39_json_integer(summary, "selected") == 1 && sh39_json_field(first, "status") == "\"PASS\""; }
    if index == 16 { return sh39_json_integer(summary, "passed") == 1; }
    if index == 17 {
        if sh39_json_field(source, "status") != "\"PASS\"" || sh39_json_integer(summary, "passed") != 3 { return false; }
        usize count = 0; text row = first;
        while row != "" && !state.failed {
            if sh39_json_field(sh39_json_field(row, "source_hash"), "algorithm") != "\"openc-stable32\"" { return false; }
            count = count + 1; if count > 3 { return false; } row = sh39_scripting_next(results, state);
        }
        return !state.failed && count == 3;
    }
    if index == 18 { return sh39_json_integer(summary, "language_failures") == 1 && sh39_json_field(first, "status") == "\"LANGUAGE_FAILURE\""; }
    if index == 19 { return sh39_json_integer(summary, "assertion_failures") == 1 && sh39_json_field(first, "status") == "\"ASSERTION_FAILURE\""; }
    return false;
}

unsafe bool sh39_project_case(ref Sh39RetainedRun run, usize index, ref DBuffer command, ref Sh39Capture capture, ref DBuffer additional) {
    text operation = "help"; if index >= 1 && index <= 5 { operation = "fmt"; }
    if index >= 6 && index <= 13 { operation = "info"; } if index >= 14 { operation = "test"; }
    sh39_scripting_command(command, run.compiler, operation);
    text source = sh39_workflow_join(run.output, "format-fixture.p"); text project = sh39_workflow_join(run.output, "openc.project.json");
    text hello = sh39_workflow_join(run.root, "demos/hello/openc.project.json");
    text record = sh39_workflow_join(run.output, text.concat(sh39_project_case_name(index), ".json"));
    if index >= 1 && index <= 5 {
        text mode = "--check"; if index == 2 || index == 5 { mode = "--write"; } sh39_scripting_argument(command, mode);
        if index == 4 { cli_workflow_command_named_argument(command, "--project=", project); }
        else if index == 5 { sh39_scripting_argument(command, sh39_workflow_join(run.output, "invalid.p")); }
        else { sh39_scripting_argument(command, source); }
        if index == 1 || index == 2 || index == 4 { cli_workflow_command_named_argument(command, "--output=", record); }
    }
    if index >= 6 && index <= 13 {
        cli_workflow_command_named_argument(command, "--project=", hello);
        if index >= 8 { sh39_scripting_argument(command, text.concat("--", sh39_project_info_key(index))); }
        if index >= 7 { sh39_scripting_argument(command, "--json"); }
        if index != 7 { cli_workflow_command_named_argument(command, "--output=", record); }
    }
    if index >= 14 {
        if index == 16 || index == 20 { cli_workflow_command_named_argument(command, "--project=", hello); }
        else {
            text manifest = sh39_workflow_join(run.root, "tests/tooling/sh10/openc.tests.json");
            if index == 18 { sh28_platform_release_text(manifest); manifest = sh39_workflow_join(run.output, "language-failure.tests.json"); }
            if index == 19 { sh28_platform_release_text(manifest); manifest = sh39_workflow_join(run.output, "assertion-failure.tests.json"); }
            cli_workflow_command_named_argument(command, "--manifest=", manifest); sh28_platform_release_text(manifest);
        }
        if index == 14 { d_put(command, " --list"); }
        if index == 15 { d_put(command, " --filter=hello --no-run --jobs=3"); }
        if index == 16 { d_put(command, " --no-run"); }
        if index == 17 { d_put(command, " --jobs=2"); }
        if index == 20 { d_put(command, " --target=linux-x86_64-hosted"); }
        else { cli_workflow_command_named_argument(command, "--report=", record); }
    }
    bool completed = false; if run.admitted { completed = sh39_retained_observe(command, run.root, "", 120000, capture); }
    i32 expected = 0; if index == 1 || index == 5 || index == 18 || index == 19 { expected = 1; } if index == 20 { expected = 64; }
    bool passed = completed && capture.exit_code == expected;
    text stdout = d_buffer_text(capture.output); text stderr = d_buffer_text(capture.errors);
    if index == 0 { passed = passed && native_contains(stdout, "openc fmt") && native_contains(stdout, "openc info") && native_contains(stdout, "openc test"); }
    if index == 3 { passed = passed && stdout == "OpenC fmt: PASS\n"; }
    if index == 5 {
        DBuffer invalid = sh39_library_read(sh39_workflow_join(run.output, "invalid.p"), 1024);
        passed = passed && invalid.ok && d_buffer_text(invalid) == "unsafe void main( {\n"; d_buffer_destroy(invalid);
    }
    if index == 6 { passed = passed && starts_with_ascii(stdout, 0, "OpenC project context\n"); }
    if index == 20 { passed = passed && native_contains(stderr, "windows-x86_64-hosted"); }
    if index == 7 { passed = passed && sh39_project_result(stdout, index); }
    else if index == 1 || index == 2 || index == 4 || (index >= 6 && index <= 19) {
        DBuffer data = sh39_library_read(record, 4194304); passed = passed && data.ok && sh39_project_result(d_buffer_text(data), index); d_buffer_destroy(data);
    }
    if index == 2 {
        DBuffer formatted = sh39_library_read(source, 65536);
        passed = passed && formatted.ok && formatted.length > 0 && !cli_contains_byte(d_buffer_text(formatted), 13) &&
            byte_at_or_zero(d_buffer_text(formatted), formatted.length - 1) == 10 && native_contains(d_buffer_text(formatted), "+=") && native_contains(d_buffer_text(formatted), "<<=");
        d_buffer_destroy(formatted);
        DBuffer parse_command = d_buffer_create(32768); sh39_scripting_command(parse_command, run.compiler, "--parse"); sh39_scripting_argument(parse_command, source);
        Sh39Capture parsed = sh39_capture_create(4194304); bool reparsed = false;
        if run.admitted { reparsed = sh39_retained_observe(parse_command, run.root, "", 30000, parsed); }
        passed = passed && reparsed && parsed.exit_code == 0;
        d_put(additional, "{\"command\":"); cli_json_text(additional, d_buffer_text(parse_command)); d_put(additional, ",\"measurement\":"); sh39_capture_report(additional, parsed); d_put(additional, "}");
        sh39_capture_destroy_owner(reinterpret(ptr byte, &parsed)); d_buffer_destroy(parse_command);
    }
    sh28_platform_release_text(source); sh28_platform_release_text(project); sh28_platform_release_text(hello); sh28_platform_release_text(record);
    return passed && additional.ok;
}

unsafe bool sh39_project_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39RetainedRun run = sh39_retained_begin(compiler, root, output, "project-regression", "scripts/verify_sh10_project_workflow.py",
        "30a8dd295feb8d8382c7519d30fef699cd4e45099e4afc23f512972fe7fc0fbc", 21, report);
    ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_retained_destroy_owner(run_owner);
    run.admitted = sh39_project_prepare(run) && run.admitted;
    usize index = 0;
    while index < 21 {
        DBuffer command = d_buffer_create(32768); DBuffer additional = d_buffer_create(8388608); d_put(additional, "[");
        Sh39Capture capture = sh39_capture_create(4194304); bool passed = sh39_project_case(run, index, command, capture, additional); d_put(additional, "]");
        bool completed = capture.complete && capture.exit_observed && capture.guarded_before_execution && !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded;
        sh39_retained_row_extra(run, sh39_project_case_name(index), command, capture, completed, passed, d_buffer_text(additional), report);
        sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(additional); d_buffer_destroy(command); index = index + 1;
    }
    return sh39_project_case_name(index) == "" && sh39_retained_finish(run, index, report);
}
