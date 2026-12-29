import system.text;

unsafe bool sh39_platform_scalar_build(text compiler, text project, text executable, text output, ref Sh39Capture capture, ref DBuffer observations) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " --native-build"); sh39_library_arg(command, project); sh39_library_arg(command, executable);
    bool captured = sh39_platform_command(command, output, 30000, capture, observations); d_buffer_destroy(command); return captured;
}

unsafe void sh39_platform_scalar_case(text compiler, text output, text row, ref Sh39PlatformChecks checks, ref DBuffer observations, ref DBuffer bindings) {
    text name = sh39_library_field(row, "name"); text source = sh39_library_field(row, "source"); text directory = sh39_library_join(output, name); text project_path = sh39_library_join(directory, "openc.project.json"); text binary = sh39_library_join(directory, "probe.exe");
    bool prepared = sh39_library_mkdir(directory) && sh39_library_put_file(sh39_library_join(directory, "main.p"), source) && sh39_library_put_file(project_path, "{\"name\":\"probe\",\"edition\":\"OpenC 1.0\",\"version\":\"0.1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"probe\":[\"main.p\"]}}");
    prepared = sh39_library_hash_input(sh39_library_join(directory, "main.p"), 131072, bindings) && sh39_library_hash_input(project_path, 131072, bindings) && prepared;
    Sh39Capture build = sh39_capture_create(4194304); ptr byte build_owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(build_owner); bool captured = false;
    if prepared { captured = sh39_platform_scalar_build(compiler, project_path, binary, output, build, observations); }
    text expected = sh39_library_raw(row, "expected"); bool reject = expected == "null";
    if reject { sh39_platform_check(checks, text.concat(name, "_rejected_without_artifact"), captured && build.exit_code != 0 && sh39_library_attributes(binary) == 4294967295); return; }
    i32 code = cast(i32, native_parse_usize(expected)); bool built = captured && build.exit_code == 0;
    DBuffer bytes = sh39_library_read(binary, 20971520); Sh39PlatformPe image = sh39_platform_pe(bytes);
    Sh39Capture run = sh39_capture_create(1048576); ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_capture_destroy_owner(run_owner); bool ran = false;
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, binary);
    if built && image.valid { ran = sh39_platform_command(command, output, 30000, run, observations); } d_buffer_destroy(command);
    sh39_platform_check(checks, text.concat(text.concat(name, "_exits_"), expected), ran && run.exit_code == code);
    if name == "console_text" { sh39_platform_check(checks, "console_utf8_exact", ran && d_buffer_text(run.output) == "OpenC native 😀\n" && d_buffer_text(run.errors) == "stderr"); }
    if name == "scope_lifo" { sh39_platform_check(checks, "scope_cleanup_lifo_exact", ran && d_buffer_text(run.output) == "innermiddleouter"); }
    if name == "scope_owned_resource" { sh39_platform_check(checks, "scope_owned_resource_exact", ran && d_buffer_text(run.output) == "owned"); }
    if name == "integer_console" { sh39_platform_check(checks, "integer_console_exact", ran && d_buffer_text(run.output) == "-12818446744073709551615"); }
    if name == "heap_single_allocation_budget" { sh39_platform_check(checks, "heap_single_allocation_budget_diagnostic", ran && native_contains(d_buffer_text(run.errors), "fatal[OPENC-NATIVE-ALLOC-BUDGET]: one allocation exceeds 256 MiB")); }
    if built { sh39_library_hash_input(binary, 20971520, bindings); } d_buffer_destroy(bytes);
    if !built || !ran || run.exit_code != code {
        sh39_platform_invoke(compiler, "check", text.concat("--project=", project_path), "", "", "", output, 30000, observations);
        sh39_platform_invoke(compiler, "--semantic-ir", project_path, "", "", "", output, 30000, observations);
    }
}

unsafe void sh39_platform_scalars(text compiler, text root, text output, ref Sh39PlatformChecks checks, ref DBuffer observations, ref DBuffer bindings) {
    text inventory_relative = "tests/sh39/platform-gates/native-scalars.json"; text inventory_path = sh39_library_join(root, inventory_relative); DBuffer inventory = sh39_library_read(inventory_path, 131072); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    text spec = d_buffer_text(inventory); bool admitted = inventory.ok && sh39_library_hash(inventory_path, "0a5518406245ead95021e9aecc4411738ab663f77ffb9302bbf626d9a59f34d0") && sh39_platform_bind(root, inventory_relative, bindings) && sh39_library_field(spec, "schema") == "openc.sh39.platform_scalars.v1" && sh39_library_raw(spec, "allow_selection") == "false" && sh39_json_integer(spec, "case_count") == 52;
    Sh39PlatformEnvironment environment = Sh39PlatformEnvironment{path = d_buffer_create(65536), existed = false, saved = false, changed = false}; ptr byte environment_owner = reinterpret(ptr byte, &environment); scope sh39_platform_environment_destroy(environment_owner);
    bool restricted = sh39_platform_environment(environment); sh39_platform_check(checks, "system32_only_path", restricted);
    text project_relative = "tests/sh19_native_scalars/openc.project.json"; text project = sh39_library_join(root, project_relative); bool bound = sh39_platform_project_bind(root, project_relative, bindings);
    text binary = sh39_library_join(output, "scalars.exe"); Sh39Capture build = sh39_capture_create(4194304); ptr byte build_owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(build_owner);
    bool captured = false; if restricted && bound { captured = sh39_platform_scalar_build(compiler, project, binary, output, build, observations); }
    bool built = captured && build.exit_code == 0; DBuffer bytes = sh39_library_read(binary, 20971520); ptr byte bytes_owner = reinterpret(ptr byte, &bytes); scope d_buffer_destroy_owner(bytes_owner); Sh39PlatformPe image = sh39_platform_pe(bytes);
    sh39_platform_check(checks, "general_project_native_build", built && bytes.ok);
    Sh39Capture run = sh39_capture_create(1048576); ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_capture_destroy_owner(run_owner); DBuffer command = d_buffer_create(32768); sh39_host_quote(command, binary);
    bool ran = false; if built && image.valid { ran = sh39_platform_command(command, output, 30000, run, observations); } d_buffer_destroy(command);
    sh39_platform_check(checks, "recursion_loops_and_six_argument_abi", ran && run.exit_code == 0);
    DBuffer dlls = d_buffer_create(8192); DBuffer imports = d_buffer_create(65536); bool parsed = sh39_platform_imports(bytes, image, dlls, imports);
    sh39_platform_check(checks, "system_dlls_only", parsed && d_buffer_text(dlls) == "kernel32.dll\n"); d_buffer_destroy(dlls); d_buffer_destroy(imports);
    sh39_platform_check(checks, "unwind_for_startup_failures_and_five_functions", sh39_platform_unwind(bytes, image, 9));
    Sh39Capture repeat = sh39_capture_create(4194304); ptr byte repeat_owner = reinterpret(ptr byte, &repeat); scope sh39_capture_destroy_owner(repeat_owner); text second = sh39_library_join(output, "scalars-again.exe"); bool repeated = false;
    if restricted && bound { repeated = sh39_platform_scalar_build(compiler, project, second, output, repeat, observations) && repeat.exit_code == 0; }
    sh39_platform_check(checks, "deterministic_pe_bytes", repeated && sh39_platform_equal_files(binary, second, 20971520));
    if built { sh39_library_hash_input(binary, 20971520, bindings); }
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; DBuffer names = d_buffer_create(8192); d_put_byte(names, 10); bool unique = true;
    while admitted && restricted && !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } text name = sh39_library_field(row, "name"); DBuffer key = d_buffer_create(128); d_put_byte(key, 10); d_put(key, name); d_put_byte(key, 10);
        bool safe = sh39_semantic_name(name) && key.ok && !native_contains(d_buffer_text(names), d_buffer_text(key)); d_buffer_destroy(key);
        if !safe || count >= 52 { unique = false; break; } d_put(names, name); d_put_byte(names, 10);
        sh39_platform_scalar_case(compiler, output, row, checks, observations, bindings); count = count + 1;
    }
    sh39_platform_check(checks, "complete_retained_52_probe_inventory", admitted && unique && names.ok && !state.failed && count == 52); d_buffer_destroy(names);
    usize files = 0; sh39_platform_check(checks, "no_generated_c_or_objects", sh39_platform_no_toolchain_files(output, 0, files));
    sh39_platform_check(checks, "path_restored", sh39_platform_environment_restore(environment));
}
