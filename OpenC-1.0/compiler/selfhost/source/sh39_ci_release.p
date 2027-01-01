import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void sh39_ci_release_free(text value) { if value != "" { sh28_platform_release_text(value); } }

unsafe bool sh39_ci_release_fields(text source, text rules, text reference) {
    if !sh39_release_object(source, "", 0) { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; project_json_take(rules, state, 123);
    while !state.failed {
        project_json_skip_space(rules, state); if byte_at_or_zero(rules, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(rules, state); text name = project_slice(rules, key.start, key.length);
        if !project_json_take(rules, state, 58) { return false; } project_json_skip_space(rules, state); usize start = state.cursor;
        if !sh39_json_value(rules, state, 1) { return false; } text expected = project_slice(rules, start, state.cursor - start);
        text actual = sh39_library_raw(source, name);
        if byte_at_or_zero(expected, 0) == 123 { if !sh39_ci_release_fields(actual, expected, reference) { return false; } }
        else {
            if byte_at_or_zero(expected, 0) == 34 && byte_at_or_zero(expected, 1) == 64 { expected = sh39_library_raw(reference, project_slice(expected, 2, text.byte_length(expected) - 3)); }
            if expected == "" || !sh39_release_json_equal(actual, expected, "", false, 0) { return false; }
        }
        project_json_skip_space(rules, state); if byte_at_or_zero(rules, state.cursor) == 125 { break; } if !project_json_take(rules, state, 44) { return false; }
    }
    return !state.failed && project_json_take(rules, state, 125);
}

unsafe void sh39_ci_release_put(ref DBuffer target, text name, text raw) {
    if target.length > 1 { d_put_byte(target, 44); } cli_json_text(target, name); d_put_byte(target, 58); d_put(target, raw);
}

unsafe void sh39_ci_release_project(ref DBuffer target, text source, text names) {
    usize cursor = 0; while cursor < text.byte_length(names) { text name = sh39_audit_line(names, cursor); sh39_ci_release_put(target, name, sh39_library_raw(source, name)); }
}

unsafe bool sh39_ci_release_tag(text tag) {
    if !cli_has_prefix(tag, "v") || text.byte_length(tag) > 80 { return false; }
    usize cursor = 1; usize part = 0; usize[3] numbers = {0, 0, 0};
    while part < 3 {
        usize start = cursor;
        while is_digit(byte_at_or_zero(tag, cursor)) { cursor = cursor + 1; }
        usize number; status parsed = sh39_release_uint(project_slice(tag, start, cursor - start), out number);
        if !parsed.ok || number > 999999 { return false; } numbers[part] = number; part = part + 1;
        if part < 3 { if byte_at_or_zero(tag, cursor) != 46 { return false; } cursor = cursor + 1; }
    }
    if numbers[0] == 0 || (numbers[0] == 1 && numbers[1] == 0 && numbers[2] <= 1) { return false; }
    text suffix = project_slice(tag, cursor, text.byte_length(tag) - cursor);
    if !cli_has_prefix(suffix, "-rc.") { return false; }
    usize candidate; status candidate_parsed = sh39_release_uint(cli_remove_prefix(suffix, "-rc."), out candidate);
    return candidate_parsed.ok && candidate != 0;
}

unsafe bool sh39_ci_release_shape(text request) {
    bool publish = sh39_library_field(request, "operation") == "publish"; usize fields = 7; if publish { fields = 16; }
    text allowed = "\nschema\noperation\nroot\nartifact_root\noutput\nsource_commit\nrelease_tag\n";
    if publish { allowed = text.concat(allowed, "artifact_id\nartifact_sha256\nrun_id\nrun_attempt\nexpected_compiler_sha256\nexpected_workflow_sha256\nexpected_bootstrap_sha256\nexpected_qualification_sha256\nexpected_source_freeze_sha256\n"); }
    bool valid = text.byte_length(request) <= 65536 && sh39_release_object(request, allowed, fields) &&
        sh39_library_field(request, "schema") == "openc.ci_release_request.v1" &&
        (publish || sh39_library_field(request, "operation") == "inspect") && sh39_release_hex(sh39_library_field(request, "source_commit"), 40);
    if publish { sh28_platform_release_text(allowed); }
    text paths = "root\nartifact_root\noutput\nrelease_tag\n"; usize index = 0;
    while valid && index < 4 {
        text decoded = sh39_decoded_field(request, sh39_ci_table_name(paths, index));
        valid = byte_at_or_zero(sh39_library_raw(request, sh39_ci_table_name(paths, index)), 0) == 34 && !cli_contains_byte(decoded, 0);
        if index < 3 { text absolute = sh39_workflow_absolute(decoded); valid = valid && absolute != ""; sh39_ci_release_free(absolute); }
        else { valid = valid && ((!publish && decoded == "") || sh39_ci_release_tag(decoded)); }
        sh28_platform_release_text(decoded); index = index + 1;
    }
    if !valid || !publish { return valid; }
    text hashes = "artifact_sha256\nexpected_compiler_sha256\nexpected_workflow_sha256\nexpected_bootstrap_sha256\nexpected_qualification_sha256\nexpected_source_freeze_sha256\n";
    index = 0; while index < 6 { if !sh39_release_hex(sh39_library_field(request, sh39_ci_table_name(hashes, index)), 64) { return false; } index = index + 1; }
    return sh39_release_positive(request, "artifact_id") != 0 && sh39_release_positive(request, "run_id") != 0 && sh39_release_positive(request, "run_attempt") != 0;
}

unsafe bool sh39_ci_release_run(text request) {
    if !sh39_ci_release_shape(request) { return false; }
    text artifact = sh39_decoded_field(request, "artifact_root"); scope sh28_platform_release_text(artifact);
    text output = sh39_decoded_field(request, "output"); scope sh28_platform_release_text(output);
    DBuffer manifest = d_buffer_create(8192); ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    bool valid = sh39_ci_release_inspect(request, artifact, manifest);
    if !valid || sh39_library_attributes(output) != 4294967295 || !cli_release_ensure_directory(path.directory(output)) || !sh39_library_mkdir(output) { return false; }
    text report = sh39_library_join(output, "inspection.json"); scope sh28_platform_release_text(report);
    valid = sh39_write_new(report, d_buffer_text(manifest));
    if valid && sh39_library_field(request, "operation") == "publish" { valid = sh39_ci_release_publish(request, artifact, output, d_buffer_text(manifest)); }
    if !valid { return false; }
    DBuffer lines = d_buffer_create(1024); ptr byte lines_owner = reinterpret(ptr byte, &lines); scope d_buffer_destroy_owner(lines_owner);
    text names = "compiler_sha256\ncompiler_bytes\nworkflow_sha256\nbootstrap_sha256\nqualification_sha256\nsource_freeze_sha256\nsource_commit\n"; usize index = 0;
    while index < 7 {
        d_put(lines, sh39_ci_table_name(names, index)); d_put_byte(lines, 61);
        if index == 1 { d_put(lines, sh39_library_raw(d_buffer_text(manifest), sh39_ci_table_name(names, index))); }
        else { d_put(lines, sh39_library_field(d_buffer_text(manifest), sh39_ci_table_name(names, index))); }
        d_put_byte(lines, 10); index = index + 1;
    }
    return lines.ok && sh39_ci_export(d_buffer_text(lines));
}

unsafe i32 sh39_ci_release_command() {
    if process.argument_count() != 3 { return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 65536); ptr byte request_owner = reinterpret(ptr byte, &request); scope d_buffer_destroy_owner(request_owner);
    if !request.ok || !sh39_ci_release_shape(d_buffer_text(request)) { io.error("error[OPENC-CI-RELEASE]: invalid strict request; no credentials read\n"); return 64; }
    if sh39_ci_release_run(d_buffer_text(request)) { return 0; }
    io.error("error[OPENC-CI-RELEASE]: candidate or provenance rejected; no rebuild performed\n"); return 1;
}
