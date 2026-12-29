import system.memory;
import system.text;

text sh39_program37_child() {
    return "import system.io;\nimport system.process;\nimport system.text;\ni32 main() {\n    usize count = process.argument_count();\n    if count > 0 && process.argument(0) == \"hang\" { while true { } }\n    if count > 0 && process.argument(0) == \"flood\" {\n        usize flood_index = 0;\n        while flood_index < 131072 { io.print(\"abcdefghijklmnopqrstuvwxyz012345\"); io.error(\"ABCDEFGHIJKLMNOPQRSTUVWXYZ012345\"); flood_index = flood_index + 1; }\n        return 0;\n    }\n    if count == 2 && process.argument(0) == \"exit\" {\n        i64 code; status parsed = text.parse_i64(process.argument(1), out code);\n        if !parsed.ok { return 2; } return cast(i32, code);\n    }\n    io.print(\"argc=\"); io.print(count); io.println(\"\");\n    usize index = 0;\n    while index < count { io.print(\"arg=\"); io.println(process.argument(index)); index = index + 1; }\n    io.print(\"cwd=\"); io.println(process.current_directory());\n    io.error(\"child stderr 世界🙂\\n\");\n    return 0;\n}\n";
}

unsafe bool sh39_program37_case(ref Sh39ReferenceGate gate, text name, text invocation, text arguments,
    text directory, text input, i32 code, bool stdout_required, text stdout_value, bool stderr_required, text stderr_value) {
    DBuffer command = d_buffer_create(text.byte_length(invocation) + text.byte_length(arguments) + 32);
    d_put(command, invocation); d_put(command, arguments);
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool passed = sh39_gate_run(gate, text.concat(name, ":execute"), command, directory, input, code, 30000, output, errors);
    if stdout_required { passed = passed && sh39_gate_text_equal(output, stdout_value); }
    if stderr_required { passed = passed && sh39_gate_text_equal(errors, stderr_value); }
    bool result = sh39_gate_case(gate, name, passed);
    d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors); return result;
}

unsafe bool sh39_program37_folder_paths(text output, text first, text second) {
    NativeCursor cursor = NativeCursor{value = 0}; usize lines = 0; bool found_first = false; bool found_second = false;
    while cursor.value < text.byte_length(output) {
        TextSpan line = native_next_line(output, cursor);
        text value = text.from_utf8(sh28_pointer(memory.load_usize(reinterpret(ptr byte, &output))) + line.start, line.length);
        if sh39_gate_path_equivalent(value, first) { if found_first { return false; } found_first = true; }
        else if sh39_gate_path_equivalent(value, second) { if found_second { return false; } found_second = true; }
        else { return false; }
        lines = lines + 1;
    }
    return lines == 2 && found_first && found_second;
}

unsafe void sh39_program37_filter(ref Sh39ReferenceGate gate, text invocation) {
    text prefix = "SH37_TEXT_FILTER:";
    sh39_program37_case(gate, text.concat(prefix, "filter-empty"), invocation, "", gate.root, "", 0, true, "", true, "");
    text input = "first 世界🙂\nsecond\r\nlast";
    sh39_program37_case(gate, text.concat(prefix, "filter-copy-unicode"), invocation, "", gate.root, input, 0, true, input, true, "");
    sh39_program37_case(gate, text.concat(prefix, "filter-uppercase"), invocation, " --upper", gate.root, input, 0, true, "FIRST 世界🙂\nSECOND\r\nLAST", true, "");
    DBuffer bytes = d_buffer_create(524288); usize index = 0;
    while index < 524288 { d_put_byte(bytes, cast(u8, index % 256)); index = index + 1; }
    sh39_program37_case(gate, text.concat(prefix, "filter-byte-preserving-chunk-boundaries"), invocation, "", gate.root, d_buffer_text(bytes), 0, true, d_buffer_text(bytes), true, "");
    d_buffer_destroy(bytes);
    sh39_program37_case(gate, text.concat(prefix, "filter-usage"), invocation, " --unknown", gate.root, "", 2, true, "", false, "");
}

unsafe void sh39_program37_folder(ref Sh39ReferenceGate gate, text invocation) {
    text tree = sh39_reference_path(gate.output, "tree 世界🙂"); text first = sh39_reference_path(tree, "one.txt"); text second = sh39_reference_path(tree, "nested/two.txt");
    bool fixtures = cli_release_ensure_directory(sh39_reference_path(tree, "nested")) && sh39_gate_write(first, "needle 世界🙂\n") &&
        sh39_gate_write(second, "second needle\n") && sh39_gate_write(sh39_reference_path(tree, "empty.txt"), "");
    sh39_gate_assert(gate, "SH37_FOLDER_SEARCH:fixtures", fixtures);
    DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, tree); sh39_gate_arg(arguments, "needle");
    DBuffer command = d_buffer_create(32768); d_put(command, invocation); d_put(command, d_buffer_text(arguments));
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool found = sh39_gate_run(gate, "SH37_FOLDER_SEARCH:folder-recursive-unicode:execute", command, gate.root, "", 0, 30000, output, errors);
    sh39_gate_case(gate, "SH37_FOLDER_SEARCH:folder-recursive-unicode", fixtures && found && errors.length == 0 && sh39_program37_folder_paths(d_buffer_text(output), first, second));
    arguments.length = 0; sh39_gate_arg(arguments, tree); sh39_gate_arg(arguments, "not-present");
    sh39_program37_case(gate, "SH37_FOLDER_SEARCH:folder-absent-search", invocation, d_buffer_text(arguments), gate.root, "", 0, true, "", true, "");
    arguments.length = 0; sh39_gate_arg(arguments, sh39_reference_path(tree, "missing")); sh39_gate_arg(arguments, "needle");
    sh39_program37_case(gate, "SH37_FOLDER_SEARCH:folder-missing", invocation, d_buffer_text(arguments), gate.root, "", 3, true, "", false, "");
    sh39_program37_case(gate, "SH37_FOLDER_SEARCH:folder-usage", invocation, "", gate.root, "", 2, true, "", false, "");
    DBuffer invalid = d_buffer_create(2); d_put_byte(invalid, 255); d_put_byte(invalid, 254);
    bool seeded = sh39_gate_write_bytes(sh39_reference_path(tree, "invalid.bin"), invalid); sh39_gate_assert(gate, "SH37_FOLDER_SEARCH:invalid-byte-fixture", seeded); d_buffer_destroy(invalid);
    arguments.length = 0; sh39_gate_arg(arguments, tree); sh39_gate_arg(arguments, "needle");
    sh39_program37_case(gate, "SH37_FOLDER_SEARCH:folder-invalid-utf8", invocation, d_buffer_text(arguments), gate.root, "", 3, false, "", false, "");
    d_buffer_destroy(arguments); d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors);
}

unsafe void sh39_program37_runner(ref Sh39ReferenceGate gate, text invocation, text child) {
    text work = sh39_reference_path(gate.output, "working directory 世界🙂"); sh39_gate_assert(gate, "SH37_TASK_RUNNER:working-directory", cli_release_ensure_directory(work));
    DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, "5000"); sh39_gate_arg(arguments, work); sh39_gate_arg(arguments, child);
    sh39_gate_arg(arguments, ""); sh39_gate_arg(arguments, "spaces 世界🙂"); sh39_gate_arg(arguments, "quoted\"value"); sh39_gate_arg(arguments, "trailing\\");
    DBuffer command = d_buffer_create(32768); d_put(command, invocation); d_put(command, d_buffer_text(arguments));
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool ran = sh39_gate_run(gate, "SH37_TASK_RUNNER:runner-spaces-quotes-empty-unicode:execute", command, gate.root, "", 0, 30000, output, errors);
    text expected = "argc=4\narg=\narg=spaces 世界🙂\narg=quoted\"value\narg=trailing\\\n";
    usize cwd = native_find(d_buffer_text(output), "cwd="); DBuffer actual_directory = d_buffer_create(32768);
    bool cwd_found = cwd <= output.length && 4 <= output.length - cwd;
    if cwd_found { d_put_slice(actual_directory, d_buffer_text(output), cwd + 4, output.length - cwd - 4); sh39_ref_trim(actual_directory); }
    sh39_gate_case(gate, "SH37_TASK_RUNNER:runner-spaces-quotes-empty-unicode", ran && starts_with_ascii(d_buffer_text(output), 0, expected) &&
        sh39_gate_text_equal(errors, "child stderr 世界🙂\n") && cwd_found && sh39_gate_path_equivalent(d_buffer_text(actual_directory), work));
    d_buffer_destroy(actual_directory);
    usize scenario = 0;
    while scenario < 7 {
        text name = "runner-nonzero-child"; text timeout = "5000"; text directory = work; text program = child; i32 code = 7; text diagnostic = ""; bool exact_diagnostic = true;
        if scenario == 1 { name = "runner-timeout"; timeout = "50"; code = 4; diagnostic = "Child timed out\n"; }
        if scenario == 2 { name = "runner-output-limit"; code = 5; diagnostic = "Child output limit exceeded\n"; }
        if scenario == 3 { name = "runner-missing-program"; program = sh39_reference_path(work, "missing.exe"); code = 3; exact_diagnostic = false; }
        if scenario == 4 { name = "runner-missing-directory"; directory = sh39_reference_path(work, "missing"); code = 3; exact_diagnostic = false; }
        if scenario == 5 { name = "runner-invalid-timeout"; timeout = "18446744073709551616"; code = 2; exact_diagnostic = false; }
        if scenario == 6 { name = "runner-usage"; code = 2; exact_diagnostic = false; }
        arguments.length = 0;
        if scenario != 6 {
            sh39_gate_arg(arguments, timeout); sh39_gate_arg(arguments, directory); sh39_gate_arg(arguments, program);
            if scenario == 0 { sh39_gate_arg(arguments, "exit"); sh39_gate_arg(arguments, "7"); }
            if scenario == 1 { sh39_gate_arg(arguments, "hang"); }
            if scenario == 2 { sh39_gate_arg(arguments, "flood"); }
        }
        sh39_program37_case(gate, text.concat("SH37_TASK_RUNNER:", name), invocation, d_buffer_text(arguments), gate.root, "", code, true, "", exact_diagnostic, diagnostic);
        if scenario == 2 {
            usize repetition = 1;
            while repetition < 10 {
                DBuffer repeated = d_buffer_create(128); d_put(repeated, "SH37_TASK_RUNNER:runner-output-limit-repeat-"); d_put_usize(repeated, repetition);
                sh39_program37_case(gate, d_buffer_text(repeated), invocation, d_buffer_text(arguments), gate.root, "", 5, true, "", true, "Child output limit exceeded\n");
                d_buffer_destroy(repeated); repetition = repetition + 1;
            }
        }
        scenario = scenario + 1;
    }
    d_buffer_destroy(arguments); d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors);
}

unsafe bool sh39_reference_programs37_gate(text compiler, text root, text output, bool script, ref DBuffer report) {
    text name = "sh37-programs-native"; if script { name = "sh37-programs-script"; }
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, name, script);
    sh39_gate_assert(gate, "retained-program-authority-bound", sh39_gate_bind(gate, "compiler/selfhost/verify_sh37_programs.py"));
    DBuffer invocations = d_buffer_create(98304); ptr byte data = memory.alloc(3 * record_stride()); PackedBuffer records = PackedBuffer{length = 0, capacity = 3};
    text[3] programs = {"SH37_TEXT_FILTER", "SH37_FOLDER_SEARCH", "SH37_TASK_RUNNER"}; usize index = 0;
    while index < 3 {
        text relative = text.concat(text.concat("programs/", programs[index]), "/main.p"); DBuffer invocation = d_buffer_create(32768);
        bool prepared = sh39_gate_prepare(gate, programs[index], relative, "", true, false, script, false, invocation);
        sh39_gate_assert(gate, text.concat(programs[index], ":required-preparation"), prepared);
        project_record_source(data, records, TextSpan{start = invocations.length, length = invocation.length}); d_put(invocations, d_buffer_text(invocation)); d_buffer_destroy(invocation); index = index + 1;
    }
    DBuffer helper = d_buffer_create(32768); bool child_prepared = sh39_gate_prepare(gate, "child", "", sh39_program37_child(), false, false, false, false, helper);
    sh39_gate_assert(gate, "child:required-native-preparation", child_prepared);
    text child = sh39_reference_path(sh39_reference_path(output, "child"), "program.exe");
    text filter = text.from_utf8(invocations.data + read_record_field(data, 0, 0), read_record_field(data, 0, 1)); sh39_program37_filter(gate, filter);
    text folder = text.from_utf8(invocations.data + read_record_field(data, 1, 0), read_record_field(data, 1, 1)); sh39_program37_folder(gate, folder);
    text runner = text.from_utf8(invocations.data + read_record_field(data, 2, 0), read_record_field(data, 2, 1)); sh39_program37_runner(gate, runner, child);
    bool passed = sh39_gate_finish(gate, 27, report); d_buffer_destroy(helper); d_buffer_destroy(invocations); memory.free(data); sh39_gate_destroy(gate); return passed;
}
