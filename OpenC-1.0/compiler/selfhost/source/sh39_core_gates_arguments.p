import system.text;

unsafe bool sh39_core_argument_project(text root, text directory, bool api) {
    DBuffer project = d_buffer_create(4096); d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"openc.selfhost.main\":[\"main.p\"");
    bool copied = true; if api { DBuffer source = sh39_library_read(sh39_library_join(root, "tests/sh39/core-gates/argument-api.p"), 131072); copied = source.ok && sh39_library_write(sh39_library_join(directory, "api.p"), source); d_buffer_destroy(source); d_put(project, ",\"api.p\""); }
    d_put(project, "],\"system.file\":[],\"system.io\":[],\"system.memory\":[],\"system.path\":[],\"system.process\":[],\"system.text\":[]}}"); bool written = copied && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return written;
}

unsafe bool sh39_core_argument_build(text compiler, text directory, text kind, text basename, ref Sh39CoreRun run) {
    text binary = sh39_library_join(directory, basename); DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " artifact");
    sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json"))); sh39_library_arg(command, text.concat("--kind=", kind)); sh39_library_arg(command, text.concat("--output=", binary)); sh39_library_arg(command, text.concat("--dll-name=", basename));
    Sh39Capture build = sh39_capture_create(2097152); ptr byte owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(owner);
    bool captured = sh39_core_run(command, directory, 60000, 268435456, 134217728, 2097152, build, run.observations); d_buffer_destroy(command);
    bool bound = sh39_library_hash_input(sh39_library_join(directory, "main.p"), 131072, run.bindings) && sh39_library_hash_input(sh39_library_join(directory, "openc.project.json"), 131072, run.bindings);
    if sh39_library_attributes(sh39_library_join(directory, "api.p")) != 4294967295 { bound = sh39_library_hash_input(sh39_library_join(directory, "api.p"), 131072, run.bindings) && bound; }
    return captured && build.exit_code == 0 && bound && sh39_library_hash_input(binary, 33554432, run.bindings);
}

unsafe bool sh39_core_argument_host(text compiler, text root, text directory, text target, text basename, usize mode, ref Sh39CoreRun run) {
    bool prepared = sh39_library_mkdir(directory); DBuffer source = sh39_library_read(sh39_library_join(root, "tests/sh39/core-gates/argument-host.p"), 131072);
    DBuffer configured = d_buffer_create(source.length + 4096); d_put_raw(configured, source.data, source.length); d_put(configured, "\ntext argument_host_target() { return "); sh39_library_json(configured, target); d_put(configured, "; }\ntext argument_host_basename() { return "); sh39_library_json(configured, basename); d_put(configured, "; }\nusize argument_host_mode() { return "); d_put_usize(configured, mode); d_put(configured, "; }\n");
    prepared = prepared && source.ok && configured.ok && sh39_library_write(sh39_library_join(directory, "main.p"), configured) && sh39_core_argument_project(root, directory, true); d_buffer_destroy(source); d_buffer_destroy(configured);
    bool built = prepared && sh39_core_argument_build(compiler, directory, "dll", "host.dll", run);
    text loader_directory = sh39_library_join(directory, "loader"); prepared = sh39_library_mkdir(loader_directory);
    DBuffer loader = sh39_library_read(sh39_library_join(root, "tests/sh39/core-gates/argument-loader.p"), 131072); DBuffer loader_config = d_buffer_create(loader.length + 4096);
    d_put_raw(loader_config, loader.data, loader.length); d_put(loader_config, "\ntext argument_loader_target() { return "); sh39_library_json(loader_config, sh39_library_join(directory, "host.dll")); d_put(loader_config, "; }\n");
    prepared = prepared && loader.ok && loader_config.ok && sh39_library_write(sh39_library_join(loader_directory, "main.p"), loader_config) && sh39_core_argument_project(root, loader_directory, true); d_buffer_destroy(loader); d_buffer_destroy(loader_config);
    built = prepared && sh39_core_argument_build(compiler, loader_directory, "exe", "host.exe", run) && built;
    DBuffer image_bytes = sh39_library_read(sh39_library_join(loader_directory, "host.exe"), 33554432); Sh39PlatformPe image = sh39_platform_pe(image_bytes); DBuffer dlls = d_buffer_create(4096); DBuffer imports = d_buffer_create(65536);
    bool only_kernel = sh39_platform_imports(image_bytes, image, dlls, imports) && d_buffer_text(dlls) == "kernel32.dll\n" && sh39_platform_directory(image_bytes, image, 13, false) == 0 && sh39_platform_directory(image_bytes, image, 13, true) == 0;
    d_buffer_destroy(image_bytes); d_buffer_destroy(dlls); d_buffer_destroy(imports); return built && only_kernel;
}

unsafe usize sh39_core_argument_payload(usize which, ref DBuffer command, ref DBuffer expected) {
    text[5] values = {"", "", "", "", ""}; usize count = 0; DBuffer long_value = d_buffer_create(4096);
    if which == 1 { count = 4; values[0] = "alpha"; values[1] = "two words"; values[2] = "a\"b"; values[3] = "backslash\\"; }
    if which == 2 { count = 5; values[2] = "Привіт"; values[3] = "世界"; values[4] = "emoji 🐦"; }
    if which == 3 { count = 1; usize fill_index = 0; while fill_index < 4096 { d_put_byte(long_value, 120); fill_index = fill_index + 1; } values[0] = d_buffer_text(long_value); }
    usize index = 0; while index < count { sh39_library_arg(command, values[index]); index = index + 1; }
    usize repeat = 0; while repeat < 3 { index = 0; while index < count { d_put_usize(expected, index); d_put_byte(expected, 58); d_put(expected, values[index]); d_put_byte(expected, 10); index = index + 1; } repeat = repeat + 1; }
    d_buffer_destroy(long_value); return count;
}

unsafe bool sh39_core_argument_balance_events(ref Sh39Capture capture, bool negative) {
    text lines = d_buffer_text(capture.output); usize cursor = 0; usize count = 0; usize cycles = 0; bool good = true; text last = "";
    while cursor < text.byte_length(lines) {
        usize start = cursor; while cursor < text.byte_length(lines) && byte_at_or_zero(lines, cursor) != 10 { cursor = cursor + 1; }
        text row = sh39_library_slice(lines, start, cursor - start); cursor = cursor + 1; if row == "" { continue; } if !sh39_json_valid(row) { return false; }
        if count == 0 { good = sh39_platform_json_equal(row, "{\"event\":\"baseline\",\"shell32_loaded\":false,\"status\":\"PASS\"}", 0); }
        else if sh39_library_field(row, "event") == "cycle" {
            bool concurrent = cycles >= 32; usize ordinal = cycles; if concurrent { ordinal = cycles - 32; }
            good = good && sh39_json_integer(row, "cycle") == ordinal && sh39_library_raw(row, "concurrent") == sh39_platform_bool(concurrent) && sh39_library_field(row, "status") == "PASS" && sh39_library_raw(row, "shell32_before_load") == "false" && sh39_library_raw(row, "shell32_after_unload") == "false" && sh39_library_raw(row, "candidate_after_unload") == "false"; cycles = cycles + 1;
        }
        last = row; count = count + 1;
    }
    if negative { return good && count >= 2 && capture.exit_code == 1 && capture.errors.length == 0 && sh39_library_field(last, "phase") == "after_unload_shell32_present"; }
    return good && cycles == 40 && count == 42 && capture.exit_code == 0 && capture.errors.length == 0 && sh39_platform_json_equal(last, "{\"event\":\"summary\",\"status\":\"PASS\",\"serial_cycles\":32,\"concurrent_cycles\":8,\"threads\":16,\"calls_per_thread\":32}", 0);
}

unsafe bool sh39_core_argument_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39CoreRun run = sh39_core_begin(compiler, root, output, "compiler/selfhost/verify_sh27_argument_snapshot.py", "2899d7383b95af0b5488522bc1e446fd6377cc530c7f7f85131a5798202dc49c", "sh39_core_gates_arguments.p"); ptr byte owner = reinterpret(ptr byte, &run); scope sh39_core_destroy(owner);
    text[5] files = {"argument-snapshot.p", "argument-host.p", "argument-loader.p", "argument-retaining.p", "argument-api.p"}; bool bound = run.disk; usize index = 0;
    while index < 5 { bound = sh39_platform_bind(root, text.concat("tests/sh39/core-gates/", files[index]), run.bindings) && bound; index = index + 1; }
    sh39_platform_check(run.checks, "complete_snapshot_and_native_host_sources_bound", bound);
    text candidate_directory = sh39_library_join(output, "snapshot"); DBuffer source = sh39_library_read(sh39_library_join(root, "tests/sh39/core-gates/argument-snapshot.p"), 131072);
    bool prepared = bound && source.ok && sh39_library_mkdir(candidate_directory) && sh39_library_write(sh39_library_join(candidate_directory, "main.p"), source) && sh39_core_argument_project(root, candidate_directory, false); d_buffer_destroy(source);
    bool exe_built = prepared && sh39_core_argument_build(compiler, candidate_directory, "exe", "snapshot.exe", run); bool dll_built = prepared && sh39_core_argument_build(compiler, candidate_directory, "dll", "snapshot.dll", run);
    sh39_platform_check(run.checks, "snapshot_exe_and_dll_builds", exe_built && dll_built);
    text target = sh39_library_join(candidate_directory, "snapshot.dll"); text query = sh39_library_join(output, "query-host"); bool query_built = dll_built && sh39_core_argument_host(compiler, root, query, target, "snapshot.dll", 0, run);
    sh39_platform_check(run.checks, "native_quoting_host_built_without_shell32_crt_or_delay_imports", query_built);
    index = 0; while index < 4 {
        DBuffer command = d_buffer_create(32768); DBuffer expected = d_buffer_create(16384); sh39_host_quote(command, sh39_library_join(candidate_directory, "snapshot.exe")); usize argc = sh39_core_argument_payload(index, command, expected);
        Sh39Capture execution = sh39_capture_create(2097152); bool executed = exe_built && sh39_core_run(command, output, 60000, 268435456, 134217728, 2097152, execution, run.observations);
        bool exact = executed && execution.exit_code == 0 && sh39_library_same(execution.output, expected) && execution.errors.length == 0;
        command.length = 0; sh39_host_quote(command, sh39_library_join(query, "loader/host.exe")); sh39_library_arg(command, sh39_library_join(root, "compiler/selfhost/verify_sh27_argument_snapshot.py")); sh39_library_arg(command, "--worker"); sh39_library_arg(command, target);
        expected.length = 0; sh39_core_argument_payload(index, command, expected); Sh39Capture concurrent = sh39_capture_create(2097152);
        bool queried = query_built && sh39_core_run(command, output, 60000, 268435456, 134217728, 2097152, concurrent, run.observations);
        text row = d_buffer_text(concurrent.output); bool all_threads = queried && concurrent.exit_code == 0 && concurrent.errors.length == 0 && sh39_library_raw(row, "passed") == "true" && sh39_json_integer(row, "threads") == 16 && sh39_json_integer(row, "repeats") == 32 && sh39_json_integer(row, "arguments") == argc + 3;
        DBuffer label = d_buffer_create(64); d_put(label, "payload_"); d_put_usize(label, index); d_put(label, "_exe_exact_and_all_16_dll_threads"); sh39_platform_check(run.checks, d_buffer_text(label), exact && all_threads);
        d_buffer_destroy(label); d_buffer_destroy(command); d_buffer_destroy(expected); sh39_capture_destroy_owner(reinterpret(ptr byte, &execution)); sh39_capture_destroy_owner(reinterpret(ptr byte, &concurrent)); index = index + 1;
    }
    text cli_project = sh39_library_join(root, "programs/D_HOSTED_CLI/openc.project.json"); bool cli_bound = sh39_platform_project_bind(root, "programs/D_HOSTED_CLI/openc.project.json", run.bindings); text cli_binary = sh39_library_join(output, "retained-cli.exe");
    DBuffer control_command = d_buffer_create(32768); sh39_host_quote(control_command, compiler); d_put(control_command, " build"); sh39_library_arg(control_command, text.concat("--project=", cli_project)); sh39_library_arg(control_command, text.concat("--output=", cli_binary));
    Sh39Capture cli_build = sh39_capture_create(2097152); bool cli_built = cli_bound && sh39_core_run(control_command, root, 60000, 268435456, 134217728, 2097152, cli_build, run.observations) && cli_build.exit_code == 0;
    control_command.length = 0; sh39_host_quote(control_command, cli_binary); sh39_library_arg(control_command, "alpha"); sh39_library_arg(control_command, "two words"); Sh39Capture cli_run = sh39_capture_create(2097152);
    bool cli_executed = cli_built && sh39_core_run(control_command, output, 60000, 268435456, 134217728, 2097152, cli_run, run.observations);
    sh39_platform_check(run.checks, "retained_short_cli_constant_budget_control", cli_executed && cli_run.exit_code == 0 && d_buffer_text(cli_run.output) == "arguments: 2\n0: alpha\n1: two words\n" && cli_run.errors.length == 0);
    if cli_built { sh39_library_hash_input(cli_binary, 33554432, run.bindings); } sh39_capture_destroy_owner(reinterpret(ptr byte, &cli_build)); sh39_capture_destroy_owner(reinterpret(ptr byte, &cli_run));
    text negative = sh39_library_join(output, "retaining"); DBuffer retaining = sh39_library_read(sh39_library_join(root, "tests/sh39/core-gates/argument-retaining.p"), 131072);
    bool negative_ready = bound && retaining.ok && sh39_library_mkdir(negative) && sh39_library_write(sh39_library_join(negative, "main.p"), retaining) && sh39_core_argument_project(root, negative, true); d_buffer_destroy(retaining);
    bool negative_built = negative_ready && sh39_core_argument_build(compiler, negative, "dll", "retaining.dll", run); text negative_host = sh39_library_join(output, "negative-host");
    bool sensitivity_host = negative_built && sh39_core_argument_host(compiler, root, negative_host, sh39_library_join(negative, "retaining.dll"), "retaining.dll", 2, run);
    control_command.length = 0; sh39_host_quote(control_command, sh39_library_join(negative_host, "loader/host.exe")); Sh39Capture sensitivity = sh39_capture_create(2097152);
    bool sensitivity_ran = sensitivity_host && sh39_core_run(control_command, output, 60000, 268435456, 134217728, 2097152, sensitivity, run.observations);
    sh39_platform_check(run.checks, "fresh_native_retaining_dll_sensitivity_control", sensitivity_ran && sh39_core_argument_balance_events(sensitivity, true)); sh39_capture_destroy_owner(reinterpret(ptr byte, &sensitivity));
    text balance_host = sh39_library_join(output, "balance-host"); bool balance_built = dll_built && sh39_core_argument_host(compiler, root, balance_host, target, "snapshot.dll", 1, run);
    control_command.length = 0; sh39_host_quote(control_command, sh39_library_join(balance_host, "loader/host.exe")); Sh39Capture balance = sh39_capture_create(2097152);
    bool balanced = balance_built && sh39_core_run(control_command, output, 60000, 268435456, 134217728, 2097152, balance, run.observations);
    sh39_platform_check(run.checks, "all_32_serial_and_8_concurrent_reference_balance_cycles", balanced && sh39_core_argument_balance_events(balance, false)); sh39_capture_destroy_owner(reinterpret(ptr byte, &balance)); d_buffer_destroy(control_command);
    return sh39_core_finish(run, "argument-snapshot", report);
}
