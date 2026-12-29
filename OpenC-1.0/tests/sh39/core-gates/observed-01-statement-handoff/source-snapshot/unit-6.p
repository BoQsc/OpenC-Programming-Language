import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

bool sh39_compiler_capture_valid(ref Sh39Capture result) {
    return result.launched && result.complete && result.guarded_before_execution &&
        !result.timed_out && !result.memory_exceeded && !result.output_exceeded &&
        result.output.ok && result.errors.ok && result.ticks_per_second != 0 && result.elapsed_ticks != 0;
}

unsafe void sh39_compiler_capture_report(ref DBuffer report, ref Sh39Capture result) {
    d_put(report, "{\"complete\":"); native_put_bool(report, sh39_compiler_capture_valid(result));
    d_put(report, ",\"exit_code\":");
    if result.exit_code < 0 { d_put(report, "-"); d_put_usize(report, cast(usize, -cast(i64, result.exit_code))); }
    else { d_put_usize(report, cast(usize, result.exit_code)); }
    d_put(report, ",\"elapsed_ticks\":"); d_put_usize(report, result.elapsed_ticks);
    d_put(report, ",\"ticks_per_second\":"); d_put_usize(report, result.ticks_per_second);
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, result.peak_private);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, result.peak_job_private);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, result.peak_working_set);
    d_put(report, ",\"stdout\":"); cli_json_text(report, d_buffer_text(result.output));
    d_put(report, ",\"stderr\":"); cli_json_text(report, d_buffer_text(result.errors)); d_put(report, "}");
}

text sh39_compiler_fixture(usize index) {
    if index == 0 { return "copy.p"; }
    if index == 1 { return "external/openc.project.json"; }
    if index == 2 || index == 3 { return "output.p"; }
    if index == 5 { return "live.p"; }
    return "pool.p";
}

text sh39_compiler_case_name(usize index) {
    if index == 0 { return "aggregate-copy-signed-immediates"; }
    if index == 1 { return "external-owning-source"; }
    if index == 2 { return "shared-number-output-native"; }
    if index == 3 { return "shared-number-output-coff"; }
    if index == 5 { return "native-reachable-functions-only"; }
    return "coalesced-binary-literals";
}

text sh39_compiler_expected(usize index) {
    if index == 0 { return "aggregate-copy-and-signed-immediates-ok\n"; }
    if index == 1 { return "ok!\ncross-source-external-ok\n"; }
    if index == 2 || index == 3 {
        return "-9223372036854775808\n-2147483648\n-1\n0\n9223372036854775807\n0\n4294967295\n9223372036854775808\n18446744073709551615\nfalse\ntrue\nUnicode: 世界🙂\n";
    }
    if index == 5 { return "native-live-graph-ok\n"; }
    return "constant-pool-binary-unicode-ok\n";
}

unsafe bool sh39_compiler_runtime_case(text compiler, text root, text output, usize index, ref DBuffer report) {
    text name = sh39_compiler_case_name(index);
    text directory = sh39_workflow_join(output, name);
    status created = sh28_template_create_directory(directory);
    bool prepared = created.ok;
    text source = sh39_workflow_join(root, text.concat("tests/sh39/compiler/", sh39_compiler_fixture(index)));
    text program = sh39_workflow_join(directory, "program.exe");
    text project = source;
    if index == 3 {
        DBuffer manifest = d_buffer_create(text.byte_length(source) * 2 + 2048);
        d_put(manifest, "{\"name\":\"sh39-runtime-coff\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"test.output\":[");
        cli_json_text(manifest, source);
        d_put(manifest, "],\"system.io\":[\"@openc/standard_library/system.io/source/io.p\"],\"system.memory\":[\"@openc/standard_library/system.memory/source/memory.p\"],\"system.text\":[\"@openc/standard_library/system.text/source/text.p\"]}}");
        project = sh39_workflow_join(directory, "openc.project.json");
        status written = file.write_text(project, d_buffer_text(manifest));
        prepared = prepared && manifest.ok && written.ok;
        d_buffer_destroy(manifest);
    }
    DBuffer source_hash = d_buffer_create(65);
    prepared = prepared && cli_workflow_sha256(source, source_hash);
    DBuffer command = d_buffer_create(32768);
    ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    sh39_host_quote(command, compiler);
    if index == 3 {
        d_put(command, " artifact --kind=module-coff-set");
        cli_workflow_command_named_argument(command, "--project=", project);
        cli_workflow_command_named_argument(command, "--output=", sh39_workflow_join(directory, "objects"));
        cli_workflow_command_named_argument(command, "--linked-exe=", program);
    } else {
        d_put(command, " build");
        if index == 1 { cli_workflow_command_named_argument(command, "--project=", project); }
        else { d_put(command, " "); sh39_host_quote(command, source); }
        cli_workflow_command_named_argument(command, "--output=", program); d_put(command, " --no-cache");
    }
    Sh39Capture build = sh39_capture_create(8388608);
    ptr byte build_owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(build_owner);
    bool built = false;
    if prepared && command.ok { built = sh39_process_capture(d_buffer_text(command), root, "", 120000, build); }
    built = built && sh39_compiler_capture_valid(build) && build.exit_code == 0;
    d_put(report, "{\"name\":"); cli_json_text(report, name);
    d_put(report, ",\"source_sha256\":"); cli_json_text(report, d_buffer_text(source_hash));
    d_buffer_destroy(source_hash);
    d_put(report, ",\"build_command\":"); cli_json_text(report, d_buffer_text(command));
    d_put(report, ",\"build\":"); sh39_compiler_capture_report(report, build);
    command.length = 0; sh39_host_quote(command, program);
    Sh39Capture run = sh39_capture_create(65536);
    ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_capture_destroy_owner(run_owner);
    bool executed = false;
    if built && command.ok { executed = sh39_process_capture(d_buffer_text(command), directory, "", 10000, run); }
    text errors = "";
    if index == 2 || index == 3 { errors = "error channel\n"; }
    bool passed = built && executed && sh39_compiler_capture_valid(run) && run.exit_code == 0 &&
        d_buffer_text(run.output) == sh39_compiler_expected(index) && d_buffer_text(run.errors) == errors;
    if passed && index == 5 {
        ptr byte image; usize image_length;
        status read = cli_coff_read_bounded_object(program, 33554432, out image, out image_length);
        bool removed = false;
        if read.ok {
            text bytes = text.from_utf8(image, image_length);
            removed = true;
            usize offset = 0;
            while offset < image_length {
                if starts_with_ascii(bytes, offset, "SH39-UNREACHABLE-CONSTANT-MUST-NOT-BE-LINKED-834721") { removed = false; break; }
                offset = offset + 1;
            }
            memory.free(image);
        }
        d_put(report, ",\"unreachable_constant_removed\":"); native_put_bool(report, removed);
        passed = passed && removed;
    }
    d_put(report, ",\"run\":"); sh39_compiler_capture_report(report, run);
    d_put(report, ",\"passed\":"); native_put_bool(report, passed); d_put(report, "}");
    io.print("SH-39 compiler runtime "); io.print(name);
    if passed { io.println(": PASS"); } else { io.println(": FAIL"); }
    return passed;
}

unsafe bool sh39_compiler_runtime_gate(text compiler, text root, text output, ref DBuffer report) {
    status created = sh28_template_create_directory(output);
    if !created.ok { return false; }
    DBuffer digest = d_buffer_create(65);
    ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    bool identified = cli_workflow_sha256(compiler, digest);
    d_put(report, "{\"schema\":\"openc.sh39.compiler_runtime.v1\",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(digest));
    d_put(report, ",\"required_cases\":6,\"cases\":[");
    usize index = 0; usize passed = 0;
    while index < 6 {
        if index != 0 { d_put(report, ","); }
        if sh39_compiler_runtime_case(compiler, root, output, index, report) { passed = passed + 1; }
        index = index + 1;
    }
    DBuffer graph_command = d_buffer_create(32768);
    sh39_host_quote(graph_command, compiler); d_put(graph_command, " tool live-check");
    Sh39Capture graph = sh39_capture_create(65536);
    bool graph_passed = graph_command.ok && sh39_process_capture(d_buffer_text(graph_command), root, "", 10000, graph) &&
        sh39_compiler_capture_valid(graph) && graph.exit_code == 0 &&
        d_buffer_text(graph.output) == "native-live-validation-12-ok\n" && graph.errors.length == 0;
    bool immutable = identified && sh39_hash_matches(compiler, d_buffer_text(digest));
    bool success = immutable && passed == 6 && graph_passed && report.ok;
    d_put(report, "],\"passed_cases\":"); d_put_usize(report, passed);
    d_put(report, ",\"compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"live_graph_contract\":"); sh39_compiler_capture_report(report, graph);
    d_put(report, ",\"live_graph_passed\":"); native_put_bool(report, graph_passed);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &graph)); d_buffer_destroy(graph_command);
    d_put(report, ",\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    status written = file.write_text(sh39_workflow_join(output, "report.json"), d_buffer_text(report));
    return success && written.ok;
}

unsafe void sh39_live_record(ref DBuffer objects, usize symbol, bool entry, usize target) {
    pe32_put_u32(objects, symbol); pe32_put_u32(objects, cast(usize, entry));
    pe32_put_u32(objects, 8); pe32_put_u32(objects, 0);
    pe32_put_u32(objects, cast(usize, target != 4294967295)); pe32_put_u32(objects, 0);
    pe32_put_u64(objects, 0);
    if target != 4294967295 { pe32_put_u32(objects, 0); pe32_put_u32(objects, target); }
}

unsafe i32 sh39_live_check() {
    ptr byte storage_bytes = memory.alloc(size_of(IrContext));
    if storage_bytes == null { return 1; } scope memory.free(storage_bytes);
    usize cursor = 0;
    while cursor < size_of(IrContext) { *(storage_bytes + cursor) = cast(byte, 0); cursor = cursor + 1; }
    ref IrContext context = *(reinterpret(ptr IrContext, storage_bytes));
    context.symbols.length = 4;
    usize test = 0;
    while test < 12 {
        DBuffer objects = d_buffer_create(256); DBuffer selected = d_buffer_create(256);
        sh39_live_record(objects, 0, true, 1);
        sh39_live_record(objects, 1, false, 2);
        sh39_live_record(objects, 2, false, 2);
        sh39_live_record(objects, 3, false, 4294967295);
        bool expected = test == 0 || test == 10 || test == 11;
        if test == 1 { pe32_patch_u32(objects, 0, 4); }
        if test == 2 { pe32_patch_u32(objects, 40, 0); }
        if test == 3 { pe32_patch_u32(objects, 44, 1); }
        if test == 4 { pe32_patch_u32(objects, 4, 0); }
        if test == 5 { pe32_patch_u32(objects, 32, 5); }
        if test == 6 { pe32_patch_u32(objects, 36, 4); }
        if test == 7 { objects.length = objects.length - 1; }
        if test == 8 { pe32_patch_u32(objects, 116, 2147483648); }
        if test == 9 { pe32_patch_u32(objects, 116, 3221225984); }
        if test == 10 { pe32_patch_u32(objects, 116, 4294967293); }
        if test == 11 { pe32_patch_u32(objects, 116, 1073741824); }
        bool actual = native_live_objects(context, objects, selected);
        bool valid = actual == expected;
        if actual { valid = valid && selected.length == 120 && native_read_u32(selected, 0) == 0 &&
            native_read_u32(selected, 40) == 1 && native_read_u32(selected, 80) == 2; }
        d_buffer_destroy(objects); d_buffer_destroy(selected);
        if !valid { io.error("native live graph contract failed\n"); return 1; }
        test = test + 1;
    }
    io.println("native-live-validation-12-ok"); return 0;
}

unsafe i32 sh39_compiler_check_command() {
    text root = process.current_directory(); text output = ""; bool selected_root = false;
    usize index = 2;
    while index < process.argument_count() {
        text option = process.argument(index);
        if cli_has_prefix(option, "--root=") && !selected_root {
            root = cli_remove_prefix(option, "--root="); selected_root = true;
        } else if cli_has_prefix(option, "--output=") && output == "" { output = cli_remove_prefix(option, "--output="); }
        else { return 64; }
        index = index + 1;
    }
    if root == "" || output == "" { io.error("usage: openc tool runtime-check --root=ROOT --output=FRESH-DIRECTORY\n"); return 64; }
    DBuffer report = d_buffer_create(1048576);
    ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    if sh39_compiler_runtime_gate(process.executable_path(), root, output, report) { return 0; }
    return 1;
}
