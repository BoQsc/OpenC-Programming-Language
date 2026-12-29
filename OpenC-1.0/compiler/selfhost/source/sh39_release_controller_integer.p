import system.memory;
import system.text;

unsafe bool sh39_release_integer_proof(text compiler, text verification_root, text source_project, text output, ref DBuffer report) {
    Sh39CoreRun run = sh39_core_begin(compiler, verification_root, output, "compiler/selfhost/verify_sh27_integer_boundaries.py", "cab5edf26d8c38eb7afddb00bcaff045b47293916bd4985ba859983cb9a47282", "sh39_release_controller_integer.p");
    ptr byte owner = reinterpret(ptr byte, &run); scope sh39_core_destroy(owner);
    bool helpers = sh39_library_hash(sh39_library_join(verification_root, "compiler/selfhost/benchmark_sh27_native_parallel.py"), "cec2551848beddd161779de96d19a468f61b3fd99243c4d55c0dfb61f9ef7d21") &&
        sh39_library_hash(sh39_library_join(verification_root, "compiler/selfhost/benchmark_sh27_production.py"), "253303caea3ee1099b74647a905596cba4a5458d433c5330660bbaaa1da85dcd") &&
        sh39_platform_bind(verification_root, "compiler/selfhost/benchmark_sh27_native_parallel.py", run.bindings) && sh39_platform_bind(verification_root, "compiler/selfhost/benchmark_sh27_production.py", run.bindings);
    sh39_platform_check(run.checks, "retained_original_build_and_budget_authorities", helpers);
    usize before = run.checks.total; usize index = 0;
    while run.disk && helpers && index < 4 { sh39_core_integer_top(compiler, verification_root, output, index, run); index = index + 1; }
    sh39_platform_check(run.checks, "all_four_original_top_level_cases_and_sixteen_assertions", index == 4 && run.checks.total == before + 16);
    text snapshot = sh39_library_join(output, "noncompact-source"); text baseline = sh39_library_join(output, "noncompact-compiler.exe");
    scope sh28_platform_release_text(snapshot); scope sh28_platform_release_text(baseline);
    bool copied = run.disk && helpers && sh39_core_snapshot_from(verification_root, source_project, snapshot, "compact-disabled", "", run);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " build --no-cache");
    sh39_library_arg(command, text.concat("--project=", sh39_library_join(snapshot, "openc.project.json"))); sh39_library_arg(command, text.concat("--output=", baseline));
    Sh39Capture capture = sh39_capture_create(2097152);
    bool built = copied && sh39_core_run(command, verification_root, 180000, 268435456, 67108864, 2097152, capture, run.observations) && capture.exit_code == 0;
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command);
    bool bound = built && sh39_library_hash_input(baseline, 33554432, run.bindings); sh39_platform_check(run.checks, "fresh_same_source_documented_noncompact_control", bound);
    text inventory_path = sh39_library_join(verification_root, "tests/sh39/core-gates/integer-compact-current.json"); scope sh28_platform_release_text(inventory_path);
    DBuffer inventory = sh39_library_read(inventory_path, 131072); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    bool admitted = inventory.ok && sh39_library_hash(inventory_path, "1666ea59da87091c922deb9564545caecea8a59574f2c9940bcb941ba6467db7") &&
        sh39_platform_bind(verification_root, "tests/sh39/core-gates/integer-compact-current.json", run.bindings) &&
        sh39_library_field(d_buffer_text(inventory), "schema") == "openc.sh39.integer_compact_inventory.v1" && sh39_json_integer(d_buffer_text(inventory), "case_count") == 28 && sh39_library_raw(d_buffer_text(inventory), "allow_selection") == "false";
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(d_buffer_text(inventory), "rows"); usize count = 0; usize legacy_scope = 0;
    before = run.checks.total;
    while bound && admitted && !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count >= 28 { state.failed = true; break; }
        DBuffer legacy = d_buffer_create(131072); text selected = row;
        if sh39_library_field(row, "name") == "scope_cleanup_compact_update" {
            d_put(legacy, "{\"name\":\"compatibility_fallback\",\"expected\":70,\"compact\":false,\"source\":"); d_put(legacy, sh39_library_raw(row, "source")); d_put_byte(legacy, 125);
            selected = d_buffer_text(legacy); legacy_scope = legacy_scope + 1;
        }
        sh39_core_integer_compact_from(compiler, baseline, output, selected, source_project, run); d_buffer_destroy(legacy); count = count + 1;
    }
    sh39_platform_check(run.checks, "all_28_original_compact_and_SH27_compatibility_cases_112_assertions", bound && admitted && !state.failed && count == 28 && legacy_scope == 1 && run.checks.total == before + 112);
    return sh39_core_finish(run, "release-integer-boundaries-original-SH27-contract", report);
}
