import system.file;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_bootstrap_proof_rows(text stages, text directory, text seed_hash, text compiler_hash) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(stages, state, 91) { return false; }
    text previous_hash = seed_hash;
    usize generation = 1;
    bool passed = true;
    project_json_skip_space(stages, state);
    while passed && byte_at_or_zero(stages, state.cursor) != 93 {
        usize start = state.cursor;
        if !sh39_json_value(stages, state, 1) { passed = false; break; }
        text row = project_slice(stages, start, state.cursor - start);
        text executable = sh39_decoded_field(row, "executable");
        text digest = sh39_decoded_field(row, "sha256");
        text input_hash = sh39_decoded_field(row, "input_sha256");
        text expected_path = sh39_stage_path(directory, generation);
        usize bytes = 0;
        DBuffer actual_hash = d_buffer_create(65);
        passed = generation <= 20 && sh39_json_integer(row, "generation") == generation &&
            sh39_json_field(row, "status") == "\"PASS\"" &&
            executable == expected_path && input_hash == previous_hash &&
            sh39_measurement_valid(sh39_json_field(row, "measurement")) &&
            sh39_native_record_valid(sh39_json_field(row, "native_build_record")) &&
            sh39_executable_identity(executable, actual_hash, bytes) &&
            d_buffer_text(actual_hash) == digest && bytes == sh39_json_integer(row, "bytes");
        if generation >= 2 { passed = passed && digest == compiler_hash; }
        if previous_hash != seed_hash { sh28_platform_release_text(previous_hash); }
        previous_hash = digest;
        if executable != "" { sh28_platform_release_text(executable); }
        if input_hash != "" { sh28_platform_release_text(input_hash); }
        sh28_platform_release_text(expected_path);
        d_buffer_destroy(actual_hash);
        generation = generation + 1;
        project_json_skip_space(stages, state);
        if byte_at_or_zero(stages, state.cursor) == 93 { break; }
        if !project_json_take(stages, state, 44) { passed = false; }
        project_json_skip_space(stages, state);
    }
    if previous_hash != seed_hash && previous_hash != "" { sh28_platform_release_text(previous_hash); }
    if !project_json_take(stages, state, 93) { passed = false; }
    project_json_skip_space(stages, state);
    return passed && generation == 21 && !state.failed && state.cursor == text.byte_length(stages);
}

unsafe bool sh39_bootstrap_proof(ref Sh39Options options, text compiler_hash) {
    text report;
    status loaded = file.read_text(options.bootstrap, out report);
    if !loaded.ok { return false; }
    scope sh28_platform_release_text(report);
    if !sh39_json_valid(report) ||
        sh39_json_field(report, "schema") != "\"openc.sh39.native_bootstrap.v1\"" ||
        sh39_json_field(report, "status") != "\"PASS\"" ||
        sh39_json_field(report, "partial") != "false" ||
        sh39_json_integer(report, "requested_generations") != 20 ||
        sh39_json_field(report, "byte_exact_fixed_point_2_through_20") != "true" ||
        sh39_json_field(report, "python_invoked") != "false" ||
        sh39_json_field(report, "git_invoked") != "false" ||
        sh39_json_field(report, "c_toolchain_invoked") != "false" { return false; }
    text seed = sh39_decoded_field(report, "seed");
    text seed_hash = sh39_decoded_field(report, "seed_sha256");
    text freeze_hash = sh39_decoded_field(report, "source_freeze_sha256");
    text project = sh39_decoded_field(report, "project");
    text project_hash = sh39_decoded_field(report, "project_sha256");
    text final_hash = sh39_decoded_field(report, "compiler_sha256");
    bool passed = final_hash == compiler_hash && sh39_hash_matches(seed, seed_hash) &&
        sh39_hash_matches(options.freeze, freeze_hash) && sh39_hash_matches(project, project_hash) &&
        sh39_frozen_matches(options.root, options.freeze);
    text directory = path.directory(path.directory(project));
    DBuffer rebuilt = d_buffer_create(1048576);
    passed = passed && project == sh39_workflow_join(sh39_workflow_join(directory, "input"), "openc.project.json") &&
        sh39_bootstrap_snapshot(options.root, sh39_workflow_join(directory, "input"), false, rebuilt) &&
        sh39_bootstrap_proof_rows(sh39_json_field(report, "stages"), directory, seed_hash, compiler_hash);
    d_buffer_destroy(rebuilt);
    if seed != "" { sh28_platform_release_text(seed); }
    if seed_hash != "" { sh28_platform_release_text(seed_hash); }
    if freeze_hash != "" { sh28_platform_release_text(freeze_hash); }
    if project != "" { sh28_platform_release_text(project); }
    if project_hash != "" { sh28_platform_release_text(project_hash); }
    if final_hash != "" { sh28_platform_release_text(final_hash); }
    return passed;
}
