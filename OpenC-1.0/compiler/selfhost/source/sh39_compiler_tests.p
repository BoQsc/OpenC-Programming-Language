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
    if index == 6 || index == 7 { return "literal_leaf.p"; }
    if index == 0 { return "copy.p"; }
    if index == 1 { return "external/openc.project.json"; }
    if index == 2 || index == 3 { return "output.p"; }
    if index == 5 { return "live.p"; }
    return "pool.p";
}

text sh39_compiler_case_name(usize index) {
    if index == 6 { return "literal-leaf-native"; }
    if index == 7 { return "literal-leaf-coff"; }
    if index == 0 { return "aggregate-copy-signed-immediates"; }
    if index == 1 { return "external-owning-source"; }
    if index == 2 { return "shared-number-output-native"; }
    if index == 3 { return "shared-number-output-coff"; }
    if index == 5 { return "native-reachable-functions-only"; }
    return "coalesced-binary-literals";
}

text sh39_compiler_expected(usize index) {
    if index == 6 || index == 7 { return "cleanup:cleanup:cleanup:cleanup:cleanup:literal-leaf-native-abi-ok\n"; }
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
    if index == 3 || index == 7 {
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
    if index == 3 || index == 7 {
        d_put(command, " artifact --kind=module-coff-set");
        cli_workflow_command_named_argument(command, "--project=", project);
        text object_directory = directory;
        while text.byte_length(object_directory) < 180 {
            object_directory = sh39_workflow_join(object_directory, "long-path-regression");
            status nested = sh28_template_create_directory(object_directory);
            prepared = prepared && nested.ok;
        }
        text object_prefix = sh39_workflow_join(object_directory, "objects-with-a-deliberately-long-name-to-cover-the-windows-legacy-path-boundary");
        prepared = prepared && text.byte_length(object_prefix) + 69 > 260;
        cli_workflow_command_named_argument(command, "--output=", object_prefix);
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
    if index == 3 || index == 7 { d_put(report, ",\"long_path_objects\":true"); }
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


unsafe bool sh39_compiler_narrow_updates(text compiler, text root, text output, ref DBuffer report) {
    text[24] sources = {"import system.memory;\ni32 main() {\n    u8 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690126152); }\n    value = value + 32;\n    if value != 104 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u8 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690126152); }\n    value = value - 32;\n    if value != 40 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u8 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690126335); }\n    value = value + 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u8 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690126080); }\n    value = value - 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u16 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690083912); }\n    value = value + 32;\n    if value != 104 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u16 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690083912); }\n    value = value - 32;\n    if value != 40 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u16 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690149375); }\n    value = value + 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u16 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690083840); }\n    value = value - 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u32 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615553911029832); }\n    value = value + 32;\n    if value != 104 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u32 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615553911029832); }\n    value = value - 32;\n    if value != 40 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u32 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615558205997055); }\n    value = value + 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    u32 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615553911029760); }\n    value = value - 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i8 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690126316); }\n    value = value + 32;\n    if value != 12 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i8 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690126100); }\n    value = value - 32;\n    if value != -12 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i8 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690126207); }\n    value = value + 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i8 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690126208); }\n    value = value - 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i16 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690149356); }\n    value = value + 32;\n    if value != 12 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i16 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690083860); }\n    value = value - 32;\n    if value != -12 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i16 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690116607); }\n    value = value + 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i16 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556690116608); }\n    value = value - 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i32 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615558205997036); }\n    value = value + 32;\n    if value != 12 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i32 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615553911029780); }\n    value = value - 32;\n    if value != -12 { return 1; }\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i32 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556058513407); }\n    value = value + 1;\n    return 0;\n}\n",
        "import system.memory;\ni32 main() {\n    i32 value = 0;\n    unsafe { memory.store_usize(reinterpret(ptr byte, &value), 6510615556058513408); }\n    value = value - 1;\n    return 0;\n}\n"};
    bool passed = true;
    usize index = 0;
    while index < 24 {
        if index != 0 { d_put_byte(report, 44); }
        DBuffer label = d_buffer_create(64); d_put(label, "narrow-update-"); d_put_usize(label, index);
        text directory = sh39_workflow_join(output, d_buffer_text(label));
        status created = sh28_template_create_directory(directory);
        text source = sh39_workflow_join(directory, "main.p");
        text program = sh39_workflow_join(directory, "program.exe");
        status written = file.write_text(source, sources[index]);
        DBuffer command = d_buffer_create(32768); cli_workflow_command_start(command, compiler, "build");
        d_put_byte(command, 32); sh39_host_quote(command, source);
        cli_workflow_command_named_argument(command, "--output=", program); d_put(command, " --no-cache");
        Sh39Capture build = sh39_capture_create(65536);
        bool built = created.ok && written.ok && command.ok && sh39_process_capture(d_buffer_text(command), root, "", 120000, build) &&
            sh39_compiler_capture_valid(build) && build.exit_code == 0 && build.errors.length == 0;
        command.length = 0; sh39_host_quote(command, program);
        Sh39Capture run = sh39_capture_create(65536);
        bool executed = built && command.ok && sh39_process_capture(d_buffer_text(command), directory, "", 10000, run) && sh39_compiler_capture_valid(run);
        bool rejected = index % 4 >= 2;
        bool valid = executed && run.output.length == 0;
        if rejected { valid = valid && run.exit_code == 70 && d_buffer_text(run.errors) == "OpenC checked failure\n"; }
        else { valid = valid && run.exit_code == 0 && run.errors.length == 0; }
        d_put(report, "{\"name\":"); cli_json_text(report, d_buffer_text(label));
        d_put(report, ",\"checked_overflow_required\":"); native_put_bool(report, rejected);
        d_put(report, ",\"build\":"); sh39_compiler_capture_report(report, build);
        d_put(report, ",\"run\":"); sh39_compiler_capture_report(report, run);
        d_put(report, ",\"passed\":"); native_put_bool(report, valid); d_put_byte(report, 125);
        passed = valid && passed;
        sh39_capture_destroy_owner(reinterpret(ptr byte, &build)); sh39_capture_destroy_owner(reinterpret(ptr byte, &run));
        d_buffer_destroy(command); d_buffer_destroy(label);
        sh28_platform_release_text(directory); sh28_platform_release_text(source); sh28_platform_release_text(program);
        index = index + 1;
    }
    return passed && report.ok;
}

unsafe bool sh39_compiler_runtime_gate(text compiler, text root, text output, ref DBuffer report) {
    status created = sh28_template_create_directory(output);
    if !created.ok { return false; }
    DBuffer digest = d_buffer_create(65);
    ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    bool identified = cli_workflow_sha256(compiler, digest);
    d_put(report, "{\"schema\":\"openc.sh39.compiler_runtime.v3\",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(digest));
    d_put(report, ",\"required_cases\":8,\"cases\":[");
    usize index = 0; usize passed = 0;
    while index < 8 {
        if index != 0 { d_put(report, ","); }
        if sh39_compiler_runtime_case(compiler, root, output, index, report) { passed = passed + 1; }
        index = index + 1;
    }
    DBuffer graph_command = d_buffer_create(32768);
    sh39_host_quote(graph_command, compiler); d_put(graph_command, " tool live-check");
    Sh39Capture graph = sh39_capture_create(65536);
    bool graph_passed = graph_command.ok && sh39_process_capture(d_buffer_text(graph_command), root, "", 10000, graph) &&
        sh39_compiler_capture_valid(graph) && graph.exit_code == 0 &&
        d_buffer_text(graph.output) == "native-live-validation-12-memory-8-ok\n" && graph.errors.length == 0;
    DBuffer layout_command = d_buffer_create(32768); sh39_host_quote(layout_command, compiler); d_put(layout_command, " tool branch-layout-check");
    Sh39Capture layout = sh39_capture_create(65536);
    bool layout_passed = layout_command.ok && sh39_process_capture(d_buffer_text(layout_command), root, "", 10000, layout) &&
        sh39_compiler_capture_valid(layout) && layout.exit_code == 0 && d_buffer_text(layout.output) == "native-branch-layout-52-diagnostic-sink-2-lexer-count-6-ok\n" && layout.errors.length == 0;
    DBuffer latency_command = d_buffer_create(32768); sh39_host_quote(latency_command, compiler); d_put(latency_command, " tool latency-check");
    sh39_gate_named(latency_command, "--root=", root); sh39_gate_named(latency_command, "--output=", sh39_workflow_join(output, "latency-and-stream"));
    Sh39Capture latency = sh39_capture_create(65536);
    bool latency_passed = latency_command.ok && sh39_process_capture(d_buffer_text(latency_command), root, "", 30000, latency) &&
        sh39_compiler_capture_valid(latency) && latency.exit_code == 0 && d_buffer_text(latency.output) == "latency-and-stream-contracts-31-ok\n" && latency.errors.length == 0;
    DBuffer retained_command = d_buffer_create(32768); sh39_host_quote(retained_command, compiler); d_put(retained_command, " tool retained-memory-check");
    sh39_gate_named(retained_command, "--root=", root); sh39_gate_named(retained_command, "--output=", sh39_workflow_join(output, "retained-memory"));
    Sh39Capture retained = sh39_capture_create(65536);
    bool retained_passed = retained_command.ok && sh39_process_capture(d_buffer_text(retained_command), root, "", 30000, retained) &&
        sh39_compiler_capture_valid(retained) && retained.exit_code == 0 && d_buffer_text(retained.output) == "retained-harness-memory-contracts-31-ok\n" && retained.errors.length == 0;
    DBuffer replay_report = d_buffer_create(1048576);
    bool replay_passed = sh39_compiler_flow_replay(compiler, output, replay_report);
    bool observation_passed = sh39_compiler_observation_contract();
    DBuffer syntax_report = d_buffer_create(65536);
    bool syntax_passed = sh39_compiler_syntax_replay(compiler, output, syntax_report);
    text profile_directory = sh39_workflow_join(output, "network-profile-contracts"); status profile_created = sh28_template_create_directory(profile_directory);
    bool network_protocol = profile_created.ok && sh39_network_metrics_contract(root) && sh39_network_selected_contract(root, profile_directory) && sh39_ci_profile_contracts();
    bool library_protocol = sh39_library_protocol_contract(root, "sh38-binary") && sh39_library_protocol_contract(root, "sh38-data") &&
        sh39_library_protocol_contract(root, "sh38-utilities") && sh39_library_protocol_contract(root, "sh38-documents");
    bool programs_protocol = sh39_programs38_inventory_contract() && sh39_programs38_missing_inputs(root) == 0;
    bool frame_slots = sh39_frame_slot_contract();
    bool platform_calls = sh39_platform_call_contract();
    bool runtime_limits = sh39_console_runtime_contract();
    bool scalar_forward = sh39_scalar_forward_contract();
    bool discovery = sh39_discovery_contract(output);
    bool literal_pool = sh39_literal_pool_contract();
    bool native_stream = sh39_native_stream_contract();
    bool resource_index = sh39_resource_index_contract(root);
    bool public_release = sh39_release_public_contracts();
    DBuffer exit_command = d_buffer_create(32768); sh39_host_quote(exit_command, compiler); d_put(exit_command, " tool process-exit-check");
    sh39_gate_arg(exit_command, root); sh39_gate_arg(exit_command, sh39_workflow_join(output, "process-exit"));
    Sh39Capture exit_capture = sh39_capture_create(65536);
    bool exit_passed = exit_command.ok && sh39_process_capture(d_buffer_text(exit_command), root, "", 60000, exit_capture) &&
        sh39_compiler_capture_valid(exit_capture) && exit_capture.exit_code == 0 && d_buffer_text(exit_capture.output) == "process-exit-20-ok\n" && exit_capture.errors.length == 0;
    DBuffer forwarding_report = d_buffer_create(131072);
    bool forwarding_passed = sh39_out_forward_gate(compiler, root, sh39_workflow_join(output, "out-forward"), forwarding_report);
    bool current_copy = sh39_contract38_wide_vectors();
    bool initializer_locations = sh39_language37_location_contracts();
    DBuffer narrow_report = d_buffer_create(131072);
    bool narrow_updates = sh39_compiler_narrow_updates(compiler, root, output, narrow_report);
    bool source_contracts = sh39_workflow_source_contracts(root);
    DBuffer workflow_launch = d_buffer_create(16384);
    bool workflow_profile = sh39_workflow_launch_contract(compiler, root, workflow_launch);
    bool immutable = identified && sh39_hash_matches(compiler, d_buffer_text(digest));
    bool success = workflow_profile && source_contracts && narrow_updates && narrow_report.ok && immutable && passed == 8 && graph_passed && layout_passed && latency_passed && retained_passed && replay_passed && observation_passed && syntax_passed && syntax_report.ok && network_protocol && library_protocol && programs_protocol && frame_slots && platform_calls && runtime_limits && scalar_forward && discovery && literal_pool && native_stream && resource_index && public_release && exit_passed && current_copy && initializer_locations && forwarding_passed && forwarding_report.ok && replay_report.ok && report.ok;
    d_put(report, "],\"passed_cases\":"); d_put_usize(report, passed);
    d_put(report, ",\"source_contracts_passed\":"); native_put_bool(report, source_contracts);
    d_put(report, ",\"workflow_profile_contracts_passed\":"); native_put_bool(report, workflow_profile);
    d_put(report, ",\"workflow_controller_launch\":"); d_put(report, d_buffer_text(workflow_launch)); d_buffer_destroy(workflow_launch);
    d_put(report, ",\"narrow_update_cases\":24,\"narrow_update_passed\":"); native_put_bool(report, narrow_updates);
    d_put(report, ",\"narrow_update_observations\":["); d_put(report, d_buffer_text(narrow_report)); d_put_byte(report, 93); d_buffer_destroy(narrow_report);
    d_put(report, ",\"compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"literal_pool_contract\":"); native_put_bool(report, literal_pool);
    d_put(report, ",\"native_stream_contract\":"); native_put_bool(report, native_stream);
    d_put(report, ",\"resource_index_contract\":"); native_put_bool(report, resource_index);
    d_put(report, ",\"public_release_contract\":"); native_put_bool(report, public_release);
    d_put(report, ",\"process_exit_cases\":20,\"process_exit_passed\":"); native_put_bool(report, exit_passed);
    d_put(report, ",\"process_exit_contract\":"); sh39_compiler_capture_report(report, exit_capture);
    d_put(report, ",\"current_copy_vectors\":22,\"current_copy_abi_cases\":176,\"current_copy_rejections\":2,\"current_copy_passed\":"); native_put_bool(report, current_copy);
    d_put(report, ",\"initializer_location_cases\":16,\"initializer_location_passed\":"); native_put_bool(report, initializer_locations);
    d_put(report, ",\"out_forward_cases\":13,\"out_forward_passed\":"); native_put_bool(report, forwarding_passed);
    d_put(report, ",\"out_forward_contract\":"); d_put(report, d_buffer_text(forwarding_report)); d_buffer_destroy(forwarding_report);
    d_put(report, ",\"live_graph_contract\":"); sh39_compiler_capture_report(report, graph);
    d_put(report, ",\"live_graph_passed\":"); native_put_bool(report, graph_passed);
    d_put(report, ",\"memory_contract_cases\":8,\"memory_contract_passed\":"); native_put_bool(report, graph_passed);
    d_put(report, ",\"branch_layout_cases\":52,\"diagnostic_sink_cases\":2,\"lexer_count_cases\":6,\"branch_layout_passed\":"); native_put_bool(report, layout_passed);
    d_put(report, ",\"branch_layout_contract\":"); sh39_compiler_capture_report(report, layout);
    d_put(report, ",\"latency_stream_cases\":31,\"latency_stream_passed\":"); native_put_bool(report, latency_passed);
    d_put(report, ",\"latency_stream_contract\":"); sh39_compiler_capture_report(report, latency);
    d_put(report, ",\"retained_memory_cases\":31,\"retained_memory_passed\":"); native_put_bool(report, retained_passed);
    d_put(report, ",\"retained_memory_contract\":"); sh39_compiler_capture_report(report, retained);
    d_put(report, ",\"compiler_observation_cases\":36,\"compiler_observation_passed\":"); native_put_bool(report, observation_passed);
    d_put(report, ",\"network_evidence_contracts_passed\":"); native_put_bool(report, network_protocol);
    d_put(report, ",\"library_protocol_groups\":4,\"library_protocol_passed\":"); native_put_bool(report, library_protocol);
    d_put(report, ",\"programs38_inventory_passed\":"); native_put_bool(report, programs_protocol);
    d_put(report, ",\"frame_slot_cases\":192,\"frame_slot_passed\":"); native_put_bool(report, frame_slots);
    d_put(report, ",\"platform_bridge_argument_cases\":34,\"platform_bridge_rejection_cases\":2,\"platform_bridge_passed\":"); native_put_bool(report, platform_calls);
    d_put(report, ",\"console_runtime_limits_passed\":"); native_put_bool(report, runtime_limits);
    d_put(report, ",\"scalar_forward_cases\":48,\"scalar_forward_passed\":"); native_put_bool(report, scalar_forward);
    d_put(report, ",\"canonical_discovery_passed\":"); native_put_bool(report, discovery);
    d_put(report, ",\"syntax_diagnostics\":"); d_put(report, d_buffer_text(syntax_report)); d_buffer_destroy(syntax_report);
    d_put(report, ",\"parallel_diagnostics_passed\":"); native_put_bool(report, replay_passed);
    d_put(report, ",\"parallel_diagnostics\":"); d_put(report, d_buffer_text(replay_report));
    d_buffer_destroy(replay_report);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &graph)); d_buffer_destroy(graph_command);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &layout)); d_buffer_destroy(layout_command);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &latency)); d_buffer_destroy(latency_command);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &retained)); d_buffer_destroy(retained_command);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &exit_capture)); d_buffer_destroy(exit_command);
    d_put(report, ",\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    status written = file.write_text(sh39_workflow_join(output, "report.json"), d_buffer_text(report));
    return success && written.ok;
}

unsafe bool sh39_compiler_flow_replay(text compiler, text output, ref DBuffer report) {
    text directory = sh39_workflow_join(output, "flow-replay");
    status created = sh28_template_create_directory(directory);
    if !created.ok { d_put(report, "null"); return false; }
    bool ready = created.ok;
    DBuffer source = d_buffer_create(110256);
    usize file_index = 0;
    while file_index < 2 {
        source.length = 0;
        text name = "a.p";
        if file_index == 0 { d_put(source, "export i32 probe() { i32 number; return number; }\n/*"); }
        else { name = "b.p"; d_put(source, "import other;\ni32 main() { i32 number; return number + other.probe(); }\n/*"); }
        while source.length < 110000 { d_put_byte(source, 120); }
        d_put(source, "*/\n");
        status written = file.write_text(sh39_workflow_join(directory, name), d_buffer_text(source));
        ready = ready && source.ok && written.ok;
        file_index = file_index + 1;
    }
    d_buffer_destroy(source);
    text project = sh39_workflow_join(directory, "openc.project.json");
    status project_written = file.write_text(project, "{\"name\":\"diagnostic-replay\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"other\":[\"a.p\"],\"sample\":[\"b.p\"]}}");
    ready = ready && project_written.ok;
    DBuffer expected_output = d_buffer_create(65536);
    DBuffer expected_errors = d_buffer_create(65536);
    d_put(expected_output, "ERROR 0 flow OPENC-SAFE-INIT-001 0 0 40 6\nERROR 1 flow OPENC-SAFE-INIT-001 1 0 46 6\nOpenC Windows artifact: FAIL (exe)\n");
    usize diagnostic = 0;
    while diagnostic < 2 {
        d_put(expected_errors, "error[OPENC-SAFE-INIT-001] "); d_put(expected_errors, directory);
        usize padding = 40;
        if diagnostic == 0 { d_put(expected_errors, "/a.p:1:41: "); }
        else { d_put(expected_errors, "/b.p:2:33: "); padding = 32; }
        d_put(expected_errors, "value may be uninitialized on this path; initialize it before reading\n  | ");
        if diagnostic == 0 { d_put(expected_errors, "export i32 probe() { i32 number; return number; }"); }
        else { d_put(expected_errors, "i32 main() { i32 number; return number + other.probe(); }"); }
        d_put(expected_errors, "\n  | "); usize column = 0;
        while column < padding { d_put_byte(expected_errors, 32); column = column + 1; }
        d_put(expected_errors, "^~~~~~\n"); diagnostic = diagnostic + 1;
    }
    usize[3] chunks = {1, 2, 4}; usize index = 0; bool passed = ready;
    d_put(report, "{\"required_observations\":3,\"observations\":[");
    while index < 3 {
        DBuffer tag = d_buffer_create(32); d_put(tag, "chunks-"); d_put_usize(tag, chunks[index]);
        text image = sh39_workflow_join(directory, text.concat(d_buffer_text(tag), ".exe"));
        text timing = sh39_workflow_join(directory, text.concat(d_buffer_text(tag), ".json"));
        DBuffer command = d_buffer_create(32768); cli_workflow_command_start(command, compiler, "artifact");
        cli_workflow_command_named_argument(command, "--project=", project);
        cli_workflow_command_argument(command, "--kind=exe");
        cli_workflow_command_named_argument(command, "--output=", image);
        cli_workflow_command_named_argument(command, "--timings=", timing);
        DBuffer option = d_buffer_create(32); d_put(option, "--source-chunks="); d_put_usize(option, chunks[index]);
        cli_workflow_command_argument(command, d_buffer_text(option));
        Sh39Capture capture = sh39_capture_create(65536);
        bool observed = ready && command.ok && sh39_process_capture(d_buffer_text(command), directory, "", 30000, capture);
        DBuffer facts = sh39_library_read(timing, 1048576);
        bool profile = facts.ok && sh39_json_valid(d_buffer_text(facts));
        usize workers = 0; if index != 0 { workers = 2; }
        profile = profile && sh39_json_integer(d_buffer_text(facts), "parallel_flow_workers") == workers;
        if index != 0 { profile = profile && sh39_json_field(d_buffer_text(facts), "flow_threads_launched") == "true"; }
        bool diagnostics = expected_output.ok && d_buffer_text(expected_output) == d_buffer_text(capture.output) &&
            d_buffer_text(expected_errors) == d_buffer_text(capture.errors);
        bool unpublished = sh39_library_attributes(image) == 4294967295;
        bool okay = observed && sh39_compiler_capture_valid(capture) && capture.exit_code == 1 && profile && diagnostics && unpublished;
        if index != 0 { d_put_byte(report, 44); }
        d_put(report, "{\"source_chunks\":"); d_put_usize(report, chunks[index]);
        d_put(report, ",\"measurement\":"); sh39_compiler_capture_report(report, capture);
        d_put(report, ",\"parallel_profile_valid\":"); native_put_bool(report, profile);
        d_put(report, ",\"ordered_diagnostics_identical\":"); native_put_bool(report, diagnostics);
        d_put(report, ",\"no_executable_published\":"); native_put_bool(report, unpublished);
        d_put(report, ",\"passed\":"); native_put_bool(report, okay); d_put_byte(report, 125);
        passed = passed && okay;
        d_buffer_destroy(facts); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
        d_buffer_destroy(option); d_buffer_destroy(command); d_buffer_destroy(tag); index = index + 1;
    }
    d_put(report, "],\"passed\":"); native_put_bool(report, passed); d_put_byte(report, 125);
    d_buffer_destroy(expected_output); d_buffer_destroy(expected_errors); return passed && report.ok;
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
    if !sh39_memory_contract() { io.error("native memory contract failed\n"); return 1; }
    io.println("native-live-validation-12-memory-8-ok"); return 0;
}

unsafe bool sh39_memory_buffer_release_contract() {
    usize before = compiler_live_allocation_bytes();
    DBuffer retired = d_buffer_create(128);
    if retired.data == null { return false; }
    d_put(retired, "retired worker output");
    d_buffer_destroy(retired);
    if retired.data != null || retired.length != 0 || retired.capacity != 0 || retired.ok ||
        compiler_live_allocation_bytes() != before { return false; }
    DBuffer replacement = d_buffer_create(128);
    if replacement.data == null { return false; }
    d_put(replacement, "replacement allocation survives repeated cleanup");
    usize allocated = compiler_live_allocation_bytes();
    d_buffer_destroy(retired);
    bool passed = compiler_live_allocation_bytes() == allocated &&
        d_buffer_text(replacement) == "replacement allocation survives repeated cleanup";
    d_buffer_destroy(replacement);
    return passed && compiler_live_allocation_bytes() == before;
}

unsafe bool sh39_memory_project_capacity_contract() {
    if module_cache_source_limit() != 16777216 || !native_frontend_source_budget(844, 9103201) || native_frontend_source_budget(844, 16777217) ||
        native_frontend_snapshot_limit() != 8388608 || coff_link_bundle_limit() != 16777216 ||
        native_frontend_encoded_size(844, 9103201, 8388608, 1663, 55051) <= native_frontend_snapshot_limit() { return false; }
    text compact = "{\"modules\":{\"main\":[\"a.p\",\"b.p\"]}}";
    if project_inventory_capacity(compact) != 5 || project_inventory_capacity("{}") != 1 { return false; }
    DBuffer padded = d_buffer_create(131072);
    ptr byte padded_owner = reinterpret(ptr byte, &padded); scope d_buffer_destroy_owner(padded_owner);
    d_put(padded, "{\"modules\":{\"main\":[\"a.p\",\"b.p\"]},\"note\":\"");
    usize index = 0;
    while index < 70000 { d_put_byte(padded, 120); index = index + 1; }
    d_put(padded, "\\\"\\\\世界🙂\"}");
    usize capacity = project_inventory_capacity(d_buffer_text(padded));
    if !padded.ok || capacity != 7 { return false; }
    ptr byte module_data = memory.alloc(capacity * record_stride());
    ptr byte source_data = memory.alloc(capacity * record_stride());
    if module_data == null || source_data == null { memory.free(module_data); memory.free(source_data); return false; }
    scope memory.free(module_data); scope memory.free(source_data);
    PackedBuffer modules = PackedBuffer{length = 0, capacity = capacity};
    PackedBuffer sources = PackedBuffer{length = 0, capacity = capacity};
    if !project_parse_json(d_buffer_text(padded), module_data, modules, source_data, sources) ||
        modules.length != 1 || sources.length != 2 ||
        project_slice(d_buffer_text(padded), read_record_field(module_data, 0, 0), read_record_field(module_data, 0, 1)) != "main" ||
        project_slice(d_buffer_text(padded), read_record_field(source_data, 1, 0), read_record_field(source_data, 1, 1)) != "b.p" { return false; }
    modules.length = 0; sources.length = 0; sources.capacity = 1;
    index = 0;
    while index < 5 { write_record_field(source_data, 1, index, 9337 + index); index = index + 1; }
    if project_parse_json(compact, module_data, modules, source_data, sources) || sources.length != 1 { return false; }
    index = 0;
    while index < 5 { if read_record_field(source_data, 1, index) != 9337 + index { return false; } index = index + 1; }
    modules.length = 0; modules.capacity = 0; sources.length = 0; sources.capacity = capacity;
    write_record_field(module_data, 0, 0, 9527);
    if project_parse_json(compact, module_data, modules, source_data, sources) || read_record_field(module_data, 0, 0) != 9527 { return false; }
    modules.capacity = capacity; sources.length = 0;
    return !project_parse_json(compact, module_data, modules, null, sources);
}

unsafe bool sh39_memory_object_consumption_contract() {
    usize before = compiler_live_allocation_bytes();
    DBuffer objects = d_buffer_create(10485760);
    ptr byte owner = reinterpret(ptr byte, &objects); scope d_buffer_destroy_owner(owner);
    if objects.data == null || compiler_native_allocation_size(objects.data) != objects.capacity ||
        compiler_native_allocation_size(null) != 0 { return false; }
    objects.length = objects.capacity;
    usize index = 0;
    while index < 6291456 {
        *(objects.data + 4194304 + index) = cast_unchecked(byte, cast(u8, index % 251)); index = index + 1;
    }
    usize cursor = 4194303;
    ptr byte original = objects.data;
    if native_consume_objects_prefix(objects, cursor) || cursor != 4194303 || objects.length != 10485760 { return false; }
    cursor = 4194304;
    if !native_consume_objects_prefix(objects, cursor) || !objects.ok || cursor != 0 || objects.data != original ||
        objects.length != 6291456 || objects.capacity != 6356992 || compiler_native_allocation_size(objects.data) != objects.capacity ||
        compiler_live_allocation_bytes() != before + objects.capacity { return false; }
    index = 0;
    while index < objects.length {
        if *(objects.data + index) != cast_unchecked(byte, cast(u8, index % 251)) { return false; } index = index + 1;
    }
    cursor = 4194304;
    if !native_consume_objects_prefix(objects, cursor) || !objects.ok || cursor != 0 || objects.data != original ||
        objects.length != 2097152 || objects.capacity != 2162688 || compiler_native_allocation_size(objects.data) != objects.capacity ||
        compiler_live_allocation_bytes() != before + objects.capacity { return false; }
    index = 0;
    while index < objects.length {
        if *(objects.data + index) != cast_unchecked(byte, cast(u8, (index + 4194304) % 251)) { return false; } index = index + 1;
    }
    d_buffer_destroy(objects);
    return compiler_live_allocation_bytes() == before;
}

unsafe bool sh39_literal_pool_contract() {
    usize before = compiler_live_allocation_bytes();
    DBuffer constants = d_buffer_create(16384); ptr byte entries = native_literal_pool_create();
    bool valid = constants.ok && entries != null;
    d_put(constants, "alpha"); d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, 0, 5) == 0 && constants.length == 6;
    d_put(constants, "other"); d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, 6, 5) == 6 && constants.length == 12;
    d_put(constants, "alpha"); d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, 12, 5) == 0 && constants.length == 12;
    usize start = constants.length; d_put(constants, "世界🙂"); usize length = constants.length - start; d_put_byte(constants, 0);
    valid = valid && length == 10 && native_literal_intern(constants, entries, start, length) == start;
    usize repeat = constants.length; d_put(constants, "世界🙂"); d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, repeat, length) == start && constants.length == repeat;
    start = constants.length; d_put_byte(constants, 97); d_put_byte(constants, 0); d_put_byte(constants, 98); d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, start, 3) == start;
    repeat = constants.length; d_put_byte(constants, 97); d_put_byte(constants, 0); d_put_byte(constants, 98); d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, repeat, 3) == start && constants.length == repeat;
    start = constants.length; d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, start, 0) == start;
    repeat = constants.length; d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, repeat, 0) == start && constants.length == repeat;
    start = constants.length; d_put(constants, "unpooled"); d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, null, start, 8) == start && constants.length == start + 9;
    start = constants.length; usize cursor = 0;
    while cursor < 4097 { d_put_byte(constants, 120); cursor = cursor + 1; } d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, start, 4097) == start && constants.length == start + 4098;
    usize hash = 2166136261; cursor = 0;
    while cursor < 5 { hash = ((hash ^ cast(usize, byte_at_or_zero("bravo", cursor))) * 16777619) & 4294967295; cursor = cursor + 1; }
    cursor = 0;
    while entries != null && cursor < 128 {
        write_usize(entries, cursor * 24, 6); write_usize(entries, cursor * 24 + 8, 0); write_usize(entries, cursor * 24 + 16, hash); cursor = cursor + 1;
    }
    start = constants.length; d_put(constants, "bravo"); d_put_byte(constants, 0);
    valid = valid && native_literal_intern(constants, entries, start, 5) == start && constants.length == start + 6 && constants.ok;
    d_buffer_destroy(constants); memory.free(entries); return valid && compiler_live_allocation_bytes() == before;
}

unsafe bool sh39_native_stream_contract() {
    usize before = compiler_live_allocation_bytes();
    DBuffer buffer = d_buffer_create(1); bool valid = buffer.data != null; usize cursor = 0;
    while valid && cursor < 256 {
        valid = native_stream_reserve(buffer, 1, 256); if valid { d_put_byte(buffer, cast(u8, cursor)); } cursor = cursor + 1;
    }
    valid = valid && buffer.ok && buffer.length == 256 && buffer.capacity == 256;
    cursor = 0; while valid && cursor < 256 { valid = cast(u8, *(buffer.data + cursor)) == cast(u8, cursor); cursor = cursor + 1; }
    ptr byte saved = buffer.data;
    valid = valid && native_stream_reserve(buffer, 0, 256) && buffer.data == saved && buffer.length == 256;
    bool refused = !native_stream_reserve(buffer, 1, 256);
    valid = valid && refused && !buffer.ok && buffer.data == saved && buffer.length == 256 && buffer.capacity == 256;
    d_buffer_destroy(buffer);
    DBuffer narrow = d_buffer_create(3); d_put(narrow, "abc");
    valid = native_stream_reserve(narrow, 2, 5) && valid; d_put(narrow, "de");
    valid = valid && narrow.ok && narrow.capacity == 5 && d_buffer_text(narrow) == "abcde";
    saved = narrow.data; refused = !native_stream_reserve(narrow, ~cast(usize, 0), ~cast(usize, 0));
    valid = valid && refused && narrow.data == saved && narrow.capacity == 5 && narrow.length == 5;
    d_buffer_destroy(narrow);
    DBuffer fixed = d_buffer_create(2); d_put(fixed, "xy"); saved = fixed.data;
    refused = !native_stream_reserve(fixed, 1, 0);
    valid = valid && refused && fixed.data == saved && fixed.length == 2 && fixed.capacity == 2;
    d_buffer_destroy(fixed);
    DBuffer empty = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    valid = native_stream_reserve(empty, 7, 7) && valid; d_put(empty, "binary\0");
    valid = valid && empty.ok && empty.length == 7 && empty.capacity == 7 && cast(u8, *(empty.data + 6)) == 0;
    d_buffer_destroy(empty);
    DBuffer invalid = DBuffer{data = null, length = 0, capacity = 4, ok = true};
    refused = !native_stream_reserve(invalid, 1, 8); valid = valid && refused && invalid.data == null && !invalid.ok;
    DBuffer malformed = d_buffer_create(2); malformed.length = 3; saved = malformed.data;
    refused = !native_stream_reserve(malformed, 0, 8); valid = valid && refused && malformed.data == saved && malformed.length == 3;
    d_buffer_destroy(malformed); return valid && compiler_live_allocation_bytes() == before;
}

unsafe bool sh39_resource_index_contract(text root) {
    text filename = sh39_resources_join(root, "compiler/selfhost/sh28_content_manifest.json");
    DBuffer source = sh39_library_read(filename, 524288); Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(source)); d_buffer_destroy(source);
    usize rows = sh39_jfield(document, 0, "resources"); usize count = sh39_jcount(document, rows); usize index = 0;
    bool valid = document.ok && sh39_jget(document, 0, "schema") == "openc.sh28.content.v1" && count > 0 && count == sh28_content_count();
    while valid && index < count {
        usize entry = sh39_jat(document, rows, index);
        valid = sh28_content_path(index) == sh39_jget(document, entry, "path") &&
            sh28_content_find(sh28_content_path(index)) == index &&
            sh28_content_sha256(index) == sh39_jget(document, entry, "sha256") &&
            sh28_content_decoded_bytes(index) == sh39_jnumber(document, entry, "decoded_bytes") &&
            sh28_content_packed_bytes(index) == sh39_jnumber(document, entry, "packed_bytes");
        if index != 0 { valid = sh39_resources_less(sh28_content_path(index - 1), sh28_content_path(index)) && valid; }
        index = index + 1;
    }
    valid = valid && sh28_content_path(count) == "" && sh28_content_sha256(count) == "" &&
        sh28_content_decoded_bytes(count) == 0 && sh28_content_packed_bytes(count) == 0 &&
        sh28_content_path(~cast(usize, 0)) == "" && sh28_content_sha256(~cast(usize, 0)) == "" &&
        sh28_content_decoded_bytes(~cast(usize, 0)) == 0 && sh28_content_packed_bytes(~cast(usize, 0)) == 0;
    valid = valid && sh28_content_find("") == count && sh28_content_find("@openc/a-missing-resource") == count &&
        sh28_content_find("@openc/docs/examples/hello/absent.p") == count && sh28_content_find("@openc/zzzz-missing-resource") == count &&
        sh39_content_slice("A世界🙂Z", 1, 10) == "世界🙂" && sh39_content_slice("abc", 2, 1) == "c" &&
        sh39_content_slice("abc", 3, 0) == "" && sh39_content_slice("abc", 1, 3) == "" &&
        sh39_content_slice("abc", ~cast(usize, 0), 0) == "" && sh39_content_slice("abc", 1, ~cast(usize, 0)) == "";
    sh39_jdestroy(document); sh28_platform_release_text(filename); return valid && sh39_sdk_index_contract(root);
}

unsafe bool sh39_sdk_index_contract(text root) {
    text filename = sh39_resources_join(root, "standard_library/openc.project.json");
    DBuffer source = sh39_library_read(filename, 524288); Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(source)); d_buffer_destroy(source);
    usize modules = sh39_jfield(document, 0, "modules"); usize count = 0; usize node = modules + 1;
    bool valid = document.ok && modules < document.nodes.length;
    while valid && node < document.nodes.length {
        if read_record_field(document.data, node, 3) == modules + 1 && read_record_field(document.data, node, 0) == 5 {
            text name = sh39_jstr(document, node);
            bool selected = cli_has_prefix(name, "system.") || name == "windows.foundation" || name == "windows.window";
            if selected {
                usize members = sh39_jfield(document, modules, name); usize required = sh39_jcount(document, members); usize index = 0;
                valid = required > 0 && sh28_content_module_name(count) == name && sh28_content_module_source_count(name) == required;
                while valid && index < required {
                    text relative = sh39_jstr(document, sh39_jat(document, members, index));
                    text expected = text.concat("@openc/standard_library/", relative);
                    valid = sh28_content_module_source_path(name, index) == expected && sh28_content_find(expected) < sh28_content_count();
                    if index == 0 { valid = valid && sh28_content_module_path(name) == expected; }
                    sh28_platform_release_text(expected); index = index + 1;
                }
                valid = valid && sh28_content_module_source_path(name, required) == "" && sh28_content_module_source_path(name, ~cast(usize, 0)) == "";
                count = count + 1;
            }
        }
        node = node + 1;
    }
    valid = valid && document.ok && count == sh28_content_module_count() && count > 0 &&
        sh28_content_module_name(count) == "" && sh28_content_module_name(~cast(usize, 0)) == "" &&
        sh28_content_module_source_count("openc.sh39.missing.module") == 0 && sh28_content_module_source_path("openc.sh39.missing.module", 0) == "" &&
        sh28_content_module_path("openc.sh39.missing.module") == "";
    sh39_jdestroy(document); sh28_platform_release_text(filename); return valid;
}

unsafe bool sh39_memory_contract() {
    if !sh39_diagnostic_buffer_contract() { return false; }
    if !sh39_memory_buffer_release_contract() { return false; }
    if !sh39_memory_project_capacity_contract() { return false; }
    if !sh39_memory_object_consumption_contract() { return false; }
    if !sh39_memory_chunk_consumption_contract() { return false; }
    ptr byte syntax_data = memory.alloc(52 * record_stride());
    if syntax_data == null { return false; } scope memory.free(syntax_data);
    PackedBuffer syntax = PackedBuffer{length = 52, capacity = 52};
    usize node = 0;
    while node < 52 { write_record_field(syntax_data, node, 0, node); node = node + 1; }
    if resolution_symbol_bound(syntax_data, syntax) != 9 { return false; }
    PackedBuffer counted = PackedBuffer{length = 0, capacity = 3};
    node = 0;
    while node < 3 { flow_record_error(null, counted, node + 7, node + 13, node + 19, node + 23, node + 29); node = node + 1; }
    if counted.length != 3 || counted.capacity != 3 { return false; }
    ptr byte errors = memory.alloc(3 * record_stride());
    if errors == null { return false; } scope memory.free(errors);
    PackedBuffer recorded = PackedBuffer{length = 0, capacity = 3};
    node = 0;
    while node < 3 { flow_record_error(errors, recorded, node + 7, node + 13, node + 19, node + 23, node + 29); node = node + 1; }
    if recorded.length != counted.length { return false; }
    node = 0;
    while node < 3 {
        if read_record_field(errors, node, 0) != node + 7 || read_record_field(errors, node, 1) != node + 13 ||
            read_record_field(errors, node, 2) != node + 19 || read_record_field(errors, node, 3) != node + 29 ||
            read_record_field(errors, node, 4) != node + 23 { return false; }
        node = node + 1;
    }
    usize before = compiler_live_allocation_bytes();
    FlowParallelChunk chunk = flow_parallel_chunk(2, 5, 1572864);
    return chunk.first == 2 && chunk.end == 5 && chunk.error_data == null && chunk.errors.length == 0 &&
        chunk.errors.capacity == 1572864 && chunk.result == -1 && compiler_live_allocation_bytes() == before;
}

unsafe bool sh39_memory_chunk_consumption_contract() {
    usize before = compiler_live_allocation_bytes();
    DBuffer input = d_buffer_create(6291456);
    ptr byte chunk_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(chunk_owner);
    DBuffer output = d_buffer_create(6291460);
    ptr byte output_owner = reinterpret(ptr byte, &output); scope d_buffer_destroy_owner(output_owner);
    if input.data == null || output.data == null { return false; }
    usize index = 0;
    while index < input.capacity {
        *(input.data + index) = cast_unchecked(byte, cast(u8, index % 251)); index = index + 1;
    }
    input.length = input.capacity;
    d_put(output, "head");
    c_native_buffer_append_consuming(output, input);
    if !output.ok || !input.ok || output.length != 6291460 || input.capacity >= 6291456 ||
        compiler_native_allocation_size(input.data) != input.capacity { return false; }
    index = 0;
    while index < 6291456 {
        if *(output.data + index + 4) != cast_unchecked(byte, cast(u8, index % 251)) { return false; } index = index + 1;
    }
    d_buffer_destroy(output); d_buffer_destroy(input);
    input = d_buffer_create(16); d_put(input, "unchanged");
    output = d_buffer_create(1);
    c_native_buffer_append_consuming(output, input);
    bool rejected = !output.ok && d_buffer_text(input) == "unchanged";
    d_buffer_destroy(output); d_buffer_destroy(input);
    return rejected && compiler_live_allocation_bytes() == before;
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
    text absolute_root = sh39_workflow_absolute(root); text absolute_output = sh39_workflow_absolute(output);
    if absolute_root == "" || absolute_output == "" { if absolute_root != "" { sh28_platform_release_text(absolute_root); } if absolute_output != "" { sh28_platform_release_text(absolute_output); } return 64; }
    scope sh28_platform_release_text(absolute_root); scope sh28_platform_release_text(absolute_output); root = absolute_root; output = absolute_output;
    DBuffer report = d_buffer_create(1048576);
    ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    if sh39_compiler_runtime_gate(process.executable_path(), root, output, report) { return 0; }
    return 1;
}
