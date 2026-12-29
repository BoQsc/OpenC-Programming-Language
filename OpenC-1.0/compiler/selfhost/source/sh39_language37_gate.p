import system.memory;
import system.text;

unsafe bool sh39_language37_span(text source, ref usize offset, ref usize line, ref usize column) {
    usize cursor = 0; usize matches = 0; offset = text.byte_length(source);
    while cursor < text.byte_length(source) {
        if starts_with_ascii(source, cursor, "i32 invalid = true;") { matches = matches + 1; offset = cursor + 14; }
        cursor = cursor + 1;
    }
    if matches != 1 || offset + 4 > text.byte_length(source) { return false; }
    line = 1; column = 1; cursor = 0;
    while cursor < offset { if byte_at_or_zero(source, cursor) == 10 { line = line + 1; column = 1; } else { column = column + 1; } cursor = cursor + 1; }
    return true;
}

unsafe bool sh39_language37_error_location(text errors, text filename, usize line, usize column) {
    DBuffer location = d_buffer_create(256); d_put(location, "/"); d_put(location, filename); d_put_byte(location, 58);
    d_put_usize(location, line); d_put_byte(location, 58); d_put_usize(location, column); d_put_byte(location, 58);
    bool matched = location.ok && native_contains(errors, d_buffer_text(location)); *(location.data) = cast(byte, 92);
    matched = matched || (location.ok && native_contains(errors, d_buffer_text(location))); d_buffer_destroy(location); return matched;
}

unsafe bool sh39_language37_location(text source, ref Sh39Capture checked, ref Sh39Capture built, ref Sh39Capture script) {
    usize offset = 0; usize line = 0; usize column = 0;
    if !sh39_language37_span(source, offset, line, column) { return false; }
    text checked_errors = d_buffer_text(checked.errors); text built_errors = d_buffer_text(built.errors); text script_errors = d_buffer_text(script.errors);
    bool native = d_buffer_text(checked.output) == "OpenC check: FAIL\n" && built.output.length == 0 &&
        sh39_language37_error_location(checked_errors, "main.p", line, column) && sh39_language37_error_location(built_errors, "main.p", line, column) &&
        native_contains(checked_errors, "error[OPENC-ACCEPTANCE]") && native_contains(built_errors, "error[OPENC-ACCEPTANCE]") &&
        native_contains(checked_errors, "(locals/initializer_type)") && native_contains(built_errors, "(locals/initializer_type)") &&
        native_contains(checked_errors, "(1 recorded violation(s))");
    usize first = offset; while first != 0 && byte_at_or_zero(source, first - 1) != 10 { first = first - 1; }
    usize last = offset + 4; while last < text.byte_length(source) && byte_at_or_zero(source, last) != 10 && byte_at_or_zero(source, last) != 13 { last = last + 1; }
    DBuffer excerpt = d_buffer_create(4096); d_put(excerpt, "\n  | "); d_put_slice(excerpt, source, first, last - first); d_put(excerpt, "\n  | ");
    usize padding = 1; while padding < column { d_put_byte(excerpt, 32); padding = padding + 1; } d_put(excerpt, "^~~~\n");
    native = native && excerpt.ok && native_contains(built_errors, d_buffer_text(excerpt));
    DBuffer span = d_buffer_create(512); d_put(span, "script.p:"); d_put_usize(span, line + 1); d_put_byte(span, 58); d_put_usize(span, column);
    d_put(span, ": source=0 cell=true byte="); d_put_usize(span, offset + text.byte_length("import system.io;\n"));
    d_put(span, " length=4 line="); d_put_usize(span, line + 1); d_put(span, " column="); d_put_usize(span, column); d_put_byte(span, 10);
    bool scripted = span.ok && script.output.length == 0 && sh39_language37_error_location(script_errors, "script.p", line + 1, column) &&
        native_contains(script_errors, d_buffer_text(span)) && native_contains(script_errors, "category=locals reason=initializer_type") &&
        native_contains(script_errors, "no user code was executed");
    d_buffer_destroy(excerpt); d_buffer_destroy(span); return native && scripted;
}

unsafe bool sh39_language37_location_contracts() {
    Sh39Capture checked = sh39_capture_create(8192); Sh39Capture built = sh39_capture_create(8192); Sh39Capture script = sh39_capture_create(8192);
    DBuffer changed = d_buffer_create(8192); DBuffer script_errors = d_buffer_create(8192); bool passed = true; usize profile = 0;
    text native_error = "error[OPENC-ACCEPTANCE] C:/probe/main.p:3:19: initializer is not compatible with the declared type (locals/initializer_type)\n";
    text checked_error = text.concat(native_error, "error: semantic acceptance rejected the project (1 recorded violation(s))\n");
    text built_error = text.concat(native_error, "  |     i32 invalid = true;\n  |                   ^~~~\n");
    while profile < 2 {
        Sh39Language37Case fixture = sh39_language37_case(profile + 2); text source = text.concat(fixture.source, "\n");
        usize offset = 0; usize line = 0; usize column = 0; usize expected_offset = 53; if profile == 1 { expected_offset = 55; }
        passed = passed && sh39_language37_span(source, offset, line, column) && offset == expected_offset && line == 3 && column == 19;
        script_errors.length = 0; d_put(script_errors, "error[SH28-CHECK]: source contains errors; no user code was executed\nerror[SH28-ACCEPTANCE]: category=locals reason=initializer_type\nC:/probe/script.p:4:19: source=0 cell=true byte=");
        d_put_usize(script_errors, expected_offset + 18); d_put(script_errors, " length=4 line=4 column=19\n"); usize scenario = 0;
        while scenario < 8 {
            checked.output.length = 0; checked.errors.length = 0; built.output.length = 0; built.errors.length = 0; script.output.length = 0; script.errors.length = 0; changed.length = 0;
            d_put(checked.output, "OpenC check: FAIL\n"); d_put(checked.errors, checked_error); d_put(built.errors, built_error); d_put(script.errors, d_buffer_text(script_errors));
            if scenario == 1 { sh39_library_replace(changed, checked_error, ":3:19:", ":2:19:"); checked.errors.length = 0; d_put(checked.errors, d_buffer_text(changed)); }
            if scenario == 2 { sh39_library_replace(changed, built_error, ":3:19:", ":3:18:"); built.errors.length = 0; d_put(built.errors, d_buffer_text(changed)); }
            if scenario == 3 { sh39_library_replace(changed, built_error, "^~~~", "^~~"); built.errors.length = 0; d_put(built.errors, d_buffer_text(changed)); }
            if scenario == 4 { text marker = "byte=71"; if profile == 1 { marker = "byte=73"; } sh39_library_replace(changed, d_buffer_text(script_errors), marker, "byte=999"); script.errors.length = 0; d_put(script.errors, d_buffer_text(changed)); }
            if scenario == 5 { sh39_library_replace(changed, d_buffer_text(script_errors), "length=4", "length=3"); script.errors.length = 0; d_put(script.errors, d_buffer_text(changed)); }
            if scenario == 6 { sh39_library_replace(changed, built_error, "(locals/initializer_type)", "(locals/other)"); built.errors.length = 0; d_put(built.errors, d_buffer_text(changed)); }
            if scenario == 7 { d_put(script.output, "executed-before-error"); }
            passed = passed && changed.ok && sh39_language37_location(source, checked, built, script) == (scenario == 0); scenario = scenario + 1;
        }
        profile = profile + 1;
    }
    sh39_capture_destroy_owner(reinterpret(ptr byte, &checked)); sh39_capture_destroy_owner(reinterpret(ptr byte, &built)); sh39_capture_destroy_owner(reinterpret(ptr byte, &script));
    d_buffer_destroy(changed); d_buffer_destroy(script_errors); return passed;
}

unsafe bool sh39_language37_observe(text compiler, text directory, text mode, ref Sh39Capture capture, ref DBuffer observations) {
    DBuffer command = d_buffer_create(32768); ptr byte owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(owner);
    sh39_host_quote(command, compiler); d_put_byte(command, 32); d_put(command, mode);
    if mode == "script" { sh39_library_arg(command, sh39_library_join(directory, "script.p")); }
    else {
        cli_workflow_command_named_argument(command, "--project=", sh39_library_join(directory, "native.project.json"));
        if mode == "build" { cli_workflow_command_named_argument(command, "--output=", sh39_library_join(directory, "program.exe")); d_put(command, " --no-cache"); }
    }
    return sh39_core_run(command, directory, 30000, 268435456, 67108864, 2097152, capture, observations);
}

unsafe bool sh39_language37_run_case(text compiler, text output, usize index, bool reversed, ref Sh39CoreRun suite) {
    Sh39Language37Case item = sh39_language37_case(index);
    text name = item.name; if reversed { name = text.concat(name, "-reordered"); }
    text directory = sh39_library_join(output, name);
    bool prepared = item.name != "" && sh39_language37_prepare(directory, item, reversed, suite.bindings);
    Sh39Capture checked = sh39_capture_create(2097152); ptr byte checked_owner = reinterpret(ptr byte, &checked); scope sh39_capture_destroy_owner(checked_owner);
    Sh39Capture built = sh39_capture_create(2097152); ptr byte built_owner = reinterpret(ptr byte, &built); scope sh39_capture_destroy_owner(built_owner);
    Sh39Capture executed = sh39_capture_create(2097152); ptr byte executed_owner = reinterpret(ptr byte, &executed); scope sh39_capture_destroy_owner(executed_owner);
    Sh39Capture script = sh39_capture_create(2097152); ptr byte script_owner = reinterpret(ptr byte, &script); scope sh39_capture_destroy_owner(script_owner);
    bool check_ok = false; bool build_ok = false; bool script_ok = false; bool runtime_ok = !item.accepted;
    if prepared {
        check_ok = sh39_language37_observe(compiler, directory, "check", checked, suite.observations);
        build_ok = sh39_language37_observe(compiler, directory, "build", built, suite.observations);
        if item.accepted && build_ok && built.exit_code == 0 {
            runtime_ok = sh39_core_execute(sh39_library_join(directory, "program.exe"), directory, 10000, 268435456, 67108864, 2097152, executed, suite.observations) && executed.exit_code == item.exit_code;
        }
        script_ok = sh39_language37_observe(compiler, directory, "script", script, suite.observations);
    }
    bool passed = prepared && check_ok && build_ok && script_ok && runtime_ok &&
        (checked.exit_code == 0) == item.accepted && (built.exit_code == 0) == item.accepted && (script.exit_code == 0) == item.accepted;
    if !item.accepted { passed = passed && sh39_library_attributes(sh39_library_join(directory, "program.exe")) == 4294967295; }
    if item.accepted {
        DBuffer expected = d_buffer_create(32); d_put_usize(expected, cast(usize, item.exit_code));
        passed = passed && expected.ok && d_buffer_text(script.output) == d_buffer_text(expected) && script.errors.length == 0; d_buffer_destroy(expected);
    }
    if index == 2 || index == 3 { passed = passed && sh39_language37_location(text.concat(item.source, "\n"), checked, built, script); }
    sh39_platform_check(suite.checks, name, passed); return passed;
}

unsafe bool sh39_language37_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39CoreRun suite = sh39_core_begin(compiler, root, output, "compiler/selfhost/verify_sh37_language.py", "860087393efd7f50e0a183e1023f5d9745bf43a9c4cd0076e538c3f0fca0775b", "sh39_language37_gate.p");
    ptr byte suite_owner = reinterpret(ptr byte, &suite); scope sh39_core_destroy(suite_owner);
    bool vectors = sh39_platform_bind(root, "compiler/selfhost/source/sh39_language37_vectors.p", suite.bindings) && sh39_language37_case(22).name != "" && sh39_language37_case(23).name == "";
    sh39_platform_check(suite.checks, "complete_23_case_inventory", vectors);
    if suite.disk && vectors {
        usize index = 0;
        while index < 23 {
            sh39_language37_run_case(compiler, output, index, false, suite);
            sh39_language37_run_case(compiler, output, index, true, suite);
            index = index + 1;
        }
    }
    return sh39_core_finish(suite, "sh37-language", report);
}
