import system.memory;
import system.path;
import system.text;

unsafe bool sh39_ci_release_pass(text document) {
    return sh39_release_object(document, "", 0) && sh39_library_field(document, "status") == "PASS";
}

unsafe bool sh39_ci_release_bootstrap(text source, text image, usize bytes, text freeze) {
    if !sh39_ci_release_fields(source, "{\"schema\":\"openc.sh39.native_bootstrap.v1\",\"status\":\"PASS\",\"partial\":false,\"requested_generations\":20,\"byte_exact_fixed_point_2_through_20\":true,\"fixed_point_range\":[2,20],\"python_invoked\":false,\"git_invoked\":false,\"c_toolchain_invoked\":false}", "") ||
        sh39_library_field(source, "compiler_sha256") != image || sh39_library_field(source, "source_freeze_sha256") != freeze { return false; }
    text previous = sh39_library_field(source, "seed_sha256"); if !sh39_release_hex(previous, 64) { return false; }
    text stages = sh39_library_raw(source, "stages"); if sh39_release_array_count(stages) != 20 { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; usize generation = 1;
    while generation <= 20 {
        text row = sh39_library_next(stages, state); text digest = sh39_library_field(row, "sha256");
        if !sh39_ci_release_pass(row) || sh39_release_positive(row, "generation") != generation ||
            sh39_library_field(row, "input_sha256") != previous || !sh39_release_hex(digest, 64) ||
            !sh39_measurement_valid(sh39_library_raw(row, "measurement")) || !sh39_native_record_valid(sh39_library_raw(row, "native_build_record")) ||
            sh39_release_positive(row, "bytes") == 0 || (generation >= 2 && (digest != image || sh39_release_positive(row, "bytes") != bytes)) { return false; }
        previous = digest; generation = generation + 1;
    }
    return !state.failed;
}

unsafe bool sh39_ci_release_reference(text row, text field, text hash_field, text original, text artifact) {
    text source = sh39_decoded_field(row, field); scope sh28_platform_release_text(source);
    text prefix = text.concat(original, "/"); scope sh28_platform_release_text(prefix);
    if !cli_has_prefix(source, prefix) { return false; }
    text relative = cli_remove_prefix(source, prefix);
    if !sh39_relative_safe(relative) { return false; }
    text directory = sh39_library_join(artifact, ".oc/w"); scope sh28_platform_release_text(directory);
    text filename = sh39_library_join(directory, relative); scope sh28_platform_release_text(filename);
    text hash = sh39_library_field(row, hash_field); usize length; text actual;
    if !sh39_release_hex(hash, 64) { return false; }
    status read = sh39_release_file_hash(filename, 33554432, out length, out actual); if !read.ok { return false; }
    bool valid = actual == hash; sh28_platform_release_text(actual); return valid;
}

unsafe bool sh39_ci_release_reports(text qualification, text workflow, text artifact) {
    text stdout_path = sh39_decoded_field(workflow, "qualification_stdout"); scope sh28_platform_release_text(stdout_path);
    text original = path.directory(stdout_path); if original == "" { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(qualification, "gates"); usize index = 0;
    while index < 87 {
        text parent = sh39_library_next(rows, state); text row = parent; text worker = sh39_library_raw(parent, "parallel_worker_row");
        text name = sh39_qualification_gate_name(index); bool parallel = sh39_fast_lane(name) < 2;
        if parallel {
            if !sh39_ci_release_pass(worker) || sh39_library_field(worker, "name") != name { return false; } row = worker;
        } else if worker != "" { return false; }
        bool controller = name == "sh39-bootstrap-controller" || name == "sh39-qualification-controller" || name == "sh39-workflow-controller";
        if !sh39_ci_release_pass(parent) { return false; }
        if !controller && (!sh39_ci_release_reference(row, "component_receipt", "component_receipt_sha256", original, artifact) ||
            !sh39_ci_release_reference(row, "execution_measurement", "execution_measurement_sha256", original, artifact) ||
            !sh39_ci_release_reference(row, "fresh_report", "report_sha256", original, artifact)) { return false; }
        index = index + 1;
    }
    return !state.failed && sh39_library_next(rows, state) == "";
}

unsafe bool sh39_ci_release_inspect(text request, text artifact, ref DBuffer manifest) {
    text paths = ".oc/w/bootstrap/stage20/openc.exe\n.oc/w/workflow.json\n.oc/w/bootstrap/bootstrap.json\n.oc/w/qualification/qualification.json\n.oc/f/source-freeze.json\n";
    text names = "compiler_sha256\nworkflow_sha256\nbootstrap_sha256\nqualification_sha256\nsource_freeze_sha256\n";
    text expected = "expected_compiler_sha256\nexpected_workflow_sha256\nexpected_bootstrap_sha256\nexpected_qualification_sha256\nexpected_source_freeze_sha256\n";
    text[5] hashes = {"", "", "", "", ""}; usize compiler_bytes = 0; usize index = 0; bool valid = true;
    while valid && index < 5 {
        text filename = sh39_library_join(artifact, sh39_ci_table_name(paths, index)); usize bytes; text digest;
        usize limit = 33554432; if index == 0 { limit = 12582912; }
        status read = sh39_release_file_hash(filename, limit, out bytes, out digest);
        if !read.ok { valid = false; sh28_platform_release_text(filename); break; }
        hashes[index] = digest;
        if index == 0 {
            DBuffer image = sh39_library_read(filename, 12582912); bool pe_valid = image.ok && image.length >= 256;
            usize pe = 0; if pe_valid { pe = cli_pe_u32(image.data, image.length, 60, pe_valid); }
            valid = pe_valid && cli_pe_u16(image.data, image.length, 0, pe_valid) == 23117 && cli_pe_u32(image.data, image.length, pe, pe_valid) == 17744 &&
                cli_pe_u16(image.data, image.length, pe + 4, pe_valid) == 34404 && cli_pe_u16(image.data, image.length, pe + 24, pe_valid) == 523 && pe_valid;
            compiler_bytes = bytes; d_buffer_destroy(image);
        }
        if valid && sh39_library_field(request, "operation") == "publish" { valid = digest == sh39_library_field(request, sh39_ci_table_name(expected, index)); }
        sh28_platform_release_text(filename); index = index + 1;
    }
    DBuffer workflow = sh39_library_read(sh39_library_join(artifact, sh39_ci_table_name(paths, 1)), 1048576);
    DBuffer bootstrap = sh39_library_read(sh39_library_join(artifact, sh39_ci_table_name(paths, 2)), 8388608);
    DBuffer qualification = sh39_library_read(sh39_library_join(artifact, sh39_ci_table_name(paths, 3)), 16777216);
    DBuffer freeze = sh39_library_read(sh39_library_join(artifact, sh39_ci_table_name(paths, 4)), 8388608);
    if valid {
        d_put(manifest, "{\"schema\":\"openc.ci_release_inspection.v1\",\"status\":\"PASS\",\"source_commit_provenance\":\"caller-expected; authenticated on publication\",\"rebuild_performed\":false,\"required_gates\":87,\"generations\":20,\"source_commit\":");
        cli_json_text(manifest, sh39_library_field(request, "source_commit")); d_put(manifest, ",\"compiler_bytes\":"); d_put_usize(manifest, compiler_bytes);
        index = 0; while index < 5 { d_put_byte(manifest, 44); cli_json_text(manifest, sh39_ci_table_name(names, index)); d_put_byte(manifest, 58); cli_json_text(manifest, hashes[index]); index = index + 1; } d_put(manifest, "}\n");
    }
    text work = d_buffer_text(workflow); text qual = d_buffer_text(qualification); text proof = d_buffer_text(manifest);
    usize inputs = sh39_release_array_count(sh39_library_raw(d_buffer_text(freeze), "inputs"));
    valid = valid && workflow.ok && bootstrap.ok && qualification.ok && freeze.ok && sh39_required_gate_count() == 87 &&
        sh39_ci_release_fields(work, "{\"schema\":\"openc.sh39.workflow.v1\",\"status\":\"PASS\",\"bootstrap_passed\":true,\"qualification_passed\":true,\"source_contracts_passed\":true,\"qualification_orchestration_profile_valid\":true,\"compiler_sha256\":\"@compiler_sha256\",\"bootstrap_report_sha256\":\"@bootstrap_sha256\",\"qualification_report_sha256\":\"@qualification_sha256\",\"source_freeze_sha256\":\"@source_freeze_sha256\"}", proof) &&
        sh39_workflow_qualification_profile_valid(sh39_library_raw(work, "qualification_orchestration_profile")) &&
        sh39_ci_release_bootstrap(d_buffer_text(bootstrap), hashes[0], compiler_bytes, hashes[4]) && sh39_qualification_complete_report(qual, hashes[0], hashes[4]) &&
        sh39_ci_release_fields(qual, "{\"bootstrap_report_sha256\":\"@bootstrap_sha256\"}", proof) &&
        sh39_ci_release_fields(d_buffer_text(freeze), "{\"schema\":\"openc.sh39.frozen_source.v1\"}", "") && inputs > 0 && inputs <= 32768 && sh39_ci_release_reports(qual, work, artifact);
    index = 0; while index < 5 { sh39_ci_release_free(hashes[index]); index = index + 1; }
    d_buffer_destroy(workflow); d_buffer_destroy(bootstrap); d_buffer_destroy(qualification); d_buffer_destroy(freeze); return valid && manifest.ok;
}
