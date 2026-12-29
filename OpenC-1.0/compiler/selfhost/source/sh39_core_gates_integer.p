import system.text;

unsafe bool sh39_core_integer_build(text compiler, text project, text directory, text mode, ref DBuffer hash, ref DBuffer timings, ref Sh39CoreRun run) {
    bool fresh = sh39_library_mkdir(directory); text binary = sh39_library_join(directory, "program.exe"); text timing = sh39_library_join(directory, "timings.json");
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " artifact --kind=exe"); sh39_library_arg(command, text.concat("--project=", project));
    sh39_library_arg(command, text.concat("--output=", binary)); sh39_library_arg(command, text.concat("--timings=", timing)); sh39_library_arg(command, text.concat("--report=", sh39_library_join(directory, "artifact.json")));
    if mode != "" { sh39_library_arg(command, text.concat("--source-chunks=", mode)); }
    Sh39Capture build = sh39_capture_create(2097152); ptr byte owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(owner);
    bool captured = fresh && sh39_core_run(command, directory, 180000, 536870912, 536870912, 2097152, build, run.observations); d_buffer_destroy(command);
    DBuffer record = sh39_library_read(timing, 2097152); d_put_raw(timings, record.data, record.length); bool valid = record.ok && sh39_library_field(d_buffer_text(record), "status") == "PASS"; d_buffer_destroy(record);
    bool hashed = cli_workflow_sha256(binary, hash); return captured && build.exit_code == 0 && valid && timings.ok && hashed && hash.ok && hash.length == 64;
}

unsafe void sh39_core_integer_top(text compiler, text root, text output, usize index, ref Sh39CoreRun run) {
    text[4] names = {"integer_literals", "signed_overflow", "unsigned_underflow", "narrow_overflow"}; text[4] projects = {"tests/sh27_integer_literals/openc.project.json", "tests/sh27_integer_immediate_signed_overflow/openc.project.json", "tests/sh27_integer_immediate_unsigned_underflow/openc.project.json", "tests/sh27_integer_immediate_narrow_overflow/openc.project.json"};
    text project = sh39_library_join(root, projects[index]); bool bound = sh39_platform_project_bind(root, projects[index], run.bindings);
    text directory = sh39_library_join(output, names[index]); bool prepared = sh39_library_mkdir(directory); text[2] modes = {"", "auto"}; text[2] labels = {"serial", "adaptive"}; text first_hash = ""; bool all = prepared && bound; usize mode = 0;
    while mode < 2 {
        text sample = sh39_library_join(directory, labels[mode]); DBuffer hash = d_buffer_create(65); DBuffer timings = d_buffer_create(2097152);
        bool built = prepared && bound && sh39_core_integer_build(compiler, project, sample, modes[mode], hash, timings, run);
        Sh39Capture execution = sh39_capture_create(65536); bool executed = false; if built { executed = sh39_core_execute(sh39_library_join(sample, "program.exe"), root, 15000, 536870912, 536870912, 65536, execution, run.observations); }
        i32 expected = 70; text errors = "OpenC checked failure\n"; if index == 0 { expected = 0; errors = ""; }
        bool passed = built && executed && execution.exit_code == expected && execution.output.length == 0 && d_buffer_text(execution.errors) == errors;
        sh39_platform_check(run.checks, text.concat(text.concat(names[index], "_"), labels[mode]), passed); all = passed && all;
        if mode == 0 { first_hash = d_buffer_text(hash); } else { sh39_platform_check(run.checks, text.concat(names[index], "_serial_adaptive_binary_exact"), built && hash.length == 64 && d_buffer_text(hash) == first_hash); }
        if built { sh39_library_hash_input(sh39_library_join(sample, "program.exe"), 33554432, run.bindings); }
        if mode != 0 { d_buffer_destroy(hash); } d_buffer_destroy(timings); sh39_capture_destroy_owner(reinterpret(ptr byte, &execution)); mode = mode + 1;
    }
    sh28_platform_release_text(first_hash); sh39_platform_check(run.checks, text.concat(names[index], "_complete_original_expectations"), all);
}

unsafe void sh39_core_integer_compact(text compiler, text baseline, text output, text row, ref Sh39CoreRun run) {
    sh39_core_integer_compact_from(compiler, baseline, output, row, "", run);
}

unsafe bool sh39_core_integer_sdk(text directory, text source_project) {
    DBuffer original = sh39_library_read(source_project, 262144); ptr byte original_owner = reinterpret(ptr byte, &original); scope d_buffer_destroy_owner(original_owner);
    text project_path = sh39_library_join(directory, "openc.project.json"); scope sh28_platform_release_text(project_path);
    DBuffer project = sh39_library_read(project_path, 8192); ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    text sdk_relative = sh39_decoded_field(d_buffer_text(original), "standard_library_directory"); text runtime_relative = sh39_decoded_field(d_buffer_text(original), "runtime_directory");
    scope sh28_platform_release_text(sdk_relative); scope sh28_platform_release_text(runtime_relative);
    text body = sh39_retained_trim(d_buffer_text(project));
    if !original.ok || !project.ok || sdk_relative == "" || runtime_relative == "" || body == "" || byte_at_or_zero(body, text.byte_length(body) - 1) != 125 { return false; }
    text base = sh39_core_parent(source_project); text sdk = sh39_core_resolve(base, sdk_relative); text runtime = sh39_core_resolve(base, runtime_relative);
    DBuffer updated = d_buffer_create(32768); d_put(updated, sh39_library_slice(body, 0, text.byte_length(body) - 1));
    d_put(updated, ",\"standard_library_directory\":"); cli_json_text(updated, sdk); d_put(updated, ",\"runtime_directory\":"); cli_json_text(updated, runtime); d_put_byte(updated, 125);
    bool written = updated.ok && sh39_json_valid(d_buffer_text(updated)) && sh39_library_write(project_path, updated); d_buffer_destroy(updated);
    if sdk != sdk_relative { sh28_platform_release_text(sdk); } if runtime != runtime_relative { sh28_platform_release_text(runtime); } return written;
}

unsafe void sh39_core_integer_compact_from(text compiler, text baseline, text output, text row, text source_project, ref Sh39CoreRun run) {
    text name = sh39_library_field(row, "name"); text directory = sh39_library_join(output, name); bool prepared = sh39_library_mkdir(directory) && sh39_library_put_file(sh39_library_join(directory, "main.p"), sh39_library_field(row, "source")) && sh39_core_project(directory, name);
    if source_project != "" { prepared = prepared && sh39_core_integer_sdk(directory, source_project) && sh39_library_hash_input(source_project, 262144, run.bindings); }
    text project = sh39_library_join(directory, "openc.project.json"); prepared = sh39_library_hash_input(sh39_library_join(directory, "main.p"), 131072, run.bindings) && sh39_library_hash_input(project, 131072, run.bindings) && prepared;
    text[2] compilers = {baseline, compiler}; text[2] sides = {"baseline", "candidate"}; text[2] modes = {"", "auto"}; text[2] labels = {"serial", "adaptive"};
    DBuffer hashes = d_buffer_create(260); usize[4] instructions = {0, 0, 0, 0}; bool all = prepared; bool instruction_records = true; usize side = 0;
    i32 expected = cast(i32, sh39_json_integer(row, "expected")); text errors = ""; if expected == 70 { errors = "OpenC checked failure\n"; } if name == "compatibility_fallback" { errors = "OpenC target fault\n"; }
    while side < 2 {
        bool side_directory = sh39_library_mkdir(sh39_library_join(directory, sides[side])); usize mode = 0;
        while mode < 2 {
            text sample = sh39_library_join(sh39_library_join(directory, sides[side]), labels[mode]); DBuffer hash = d_buffer_create(65); DBuffer timings = d_buffer_create(2097152);
            bool built = prepared && side_directory && sh39_core_integer_build(compilers[side], project, sample, modes[mode], hash, timings, run);
            Sh39Capture execution = sh39_capture_create(4096); bool executed = false; if built { executed = sh39_core_execute(sh39_library_join(sample, "program.exe"), directory, 10000, 67108864, 33554432, 4096, execution, run.observations); }
            bool passed = built && executed && execution.exit_code == expected && execution.output.length == 0 && d_buffer_text(execution.errors) == errors;
            all = passed && all; if hash.length == 64 { d_put_raw(hashes, hash.data, 64); } else { usize fill = 0; while fill < 64 { d_put_byte(hashes, 63); fill = fill + 1; } }
            text work = sh39_library_raw(d_buffer_text(timings), "work"); if sh39_library_raw(work, "instructions") == "" { instruction_records = false; } instructions[side * 2 + mode] = sh39_json_integer(work, "instructions");
            if built { sh39_library_hash_input(sh39_library_join(sample, "program.exe"), 33554432, run.bindings); } d_buffer_destroy(hash); d_buffer_destroy(timings); sh39_capture_destroy_owner(reinterpret(ptr byte, &execution)); mode = mode + 1;
        }
        side = side + 1;
    }
    text values = d_buffer_text(hashes); bool exact = hashes.ok && hashes.length == 256 && sh39_library_slice(values, 0, 64) == sh39_library_slice(values, 64, 64) && sh39_library_slice(values, 128, 64) == sh39_library_slice(values, 192, 64);
    bool compact = sh39_library_raw(row, "compact") == "true"; bool fallback = compact || (all && sh39_library_slice(values, 0, 64) == sh39_library_slice(values, 128, 64));
    sh39_platform_check(run.checks, text.concat(name, "_all_builds_and_runtime_oracles_pass"), all);
    sh39_platform_check(run.checks, text.concat(name, "_serial_adaptive_exact"), all && exact);
    sh39_platform_check(run.checks, text.concat(name, "_fallback_bytes_exact"), fallback);
    sh39_platform_check(run.checks, text.concat(name, "_compact_removes_generic_ir"), instruction_records && (!compact || instructions[2] < instructions[0])); d_buffer_destroy(hashes);
}

unsafe bool sh39_core_integer_gate(text compiler, text root, text output, ref DBuffer report) {
    return sh39_core_integer_snapshot_gate(compiler, root, output, sh39_library_join(root, "compiler/selfhost/openc.project.json"), report);
}

unsafe bool sh39_core_integer_snapshot_gate(text compiler, text root, text output, text source_project, ref DBuffer report) {
    Sh39CoreRun run = sh39_core_begin(compiler, root, output, "compiler/selfhost/verify_sh27_integer_boundaries.py", "cab5edf26d8c38eb7afddb00bcaff045b47293916bd4985ba859983cb9a47282", "sh39_core_gates_integer.p"); ptr byte owner = reinterpret(ptr byte, &run); scope sh39_core_destroy(owner);
    bool helpers = sh39_library_hash(sh39_library_join(root, "compiler/selfhost/benchmark_sh27_native_parallel.py"), "cec2551848beddd161779de96d19a468f61b3fd99243c4d55c0dfb61f9ef7d21") && sh39_library_hash(sh39_library_join(root, "compiler/selfhost/benchmark_sh27_production.py"), "253303caea3ee1099b74647a905596cba4a5458d433c5330660bbaaa1da85dcd") && sh39_platform_bind(root, "compiler/selfhost/benchmark_sh27_native_parallel.py", run.bindings) && sh39_platform_bind(root, "compiler/selfhost/benchmark_sh27_production.py", run.bindings);
    sh39_platform_check(run.checks, "retained_build_and_budget_authorities_bound", helpers);
    usize index = 0; while run.disk && index < 4 { sh39_core_integer_top(compiler, root, output, index, run); index = index + 1; }
    text snapshot = sh39_library_join(output, "noncompact-source"); bool prepared = run.disk && sh39_core_snapshot_from(root, source_project, snapshot, "compact-disabled", "", run);
    text baseline = sh39_library_join(output, "noncompact-compiler.exe"); DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " build --no-cache"); sh39_library_arg(command, text.concat("--project=", sh39_library_join(snapshot, "openc.project.json"))); sh39_library_arg(command, text.concat("--output=", baseline));
    Sh39Capture build = sh39_capture_create(2097152); bool built = prepared && sh39_core_run(command, root, 180000, 268435456, 67108864, 2097152, build, run.observations) && build.exit_code == 0; d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &build));
    bool baseline_bound = built && sh39_library_hash_input(baseline, 33554432, run.bindings); sh39_platform_check(run.checks, "same_source_noncompact_control_compiler_build", baseline_bound);
    text inventory_relative = "tests/sh39/core-gates/integer-compact-current.json"; text inventory_path = sh39_library_join(root, inventory_relative); DBuffer inventory = sh39_library_read(inventory_path, 131072); text spec = d_buffer_text(inventory);
    bool admitted = inventory.ok && sh39_library_hash(inventory_path, "1666ea59da87091c922deb9564545caecea8a59574f2c9940bcb941ba6467db7") && sh39_platform_bind(root, inventory_relative, run.bindings) && sh39_library_field(spec, "schema") == "openc.sh39.integer_compact_inventory.v1" && sh39_library_raw(spec, "allow_selection") == "false" && sh39_json_integer(spec, "case_count") == 28;
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while baseline_bound && admitted && !state.failed { text row = sh39_library_next(rows, state); if row == "" { break; } if count >= 28 { state.failed = true; break; } sh39_core_integer_compact(compiler, baseline, output, row, run); count = count + 1; }
    sh39_platform_check(run.checks, "complete_28_compact_cases_with_current_cleanup", baseline_bound && admitted && !state.failed && count == 28); d_buffer_destroy(inventory);
    return sh39_core_finish(run, "integer-boundaries", report);
}
