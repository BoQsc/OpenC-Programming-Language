import system.memory;
import system.text;

text sh39_migration_foreign_digest() { return "34c412ba3d17bb15454e863a38c5c2b1e34ae6df49f4679b9016febab916c1e7"; }

text sh39_migration_foreign_name(usize index) {
    text[11] names = {"copied-image-isolation", "copied-image-native-build", "copied-image-artifact-run", "copied-image-script", "copied-image-eval", "source-self-bootstrap", "bootstrapped-image-isolation", "bootstrapped-image-native-build", "bootstrapped-image-artifact-run", "bootstrapped-image-script", "bootstrapped-image-eval"};
    if index >= 11 { return ""; } return names[index];
}

unsafe bool sh39_migration_foreign_inventory(text spec) {
    if !sh39_json_valid(spec) || sh39_library_field(spec, "schema") != "openc.sh39.foreign_migration_golden.v1" ||
        sh39_library_field(spec, "gate") != "sh39-foreign-runtime-unavailable" || sh39_json_integer(spec, "case_count") != 11 ||
        sh39_json_integer(spec, "required_observations") != 11 || sh39_library_raw(spec, "allow_selection") != "false" ||
        sh39_library_raw(spec, "full_20_generation_lineage_separately_required") != "true" { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(spec, "rows"); usize count = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        if count >= 11 || sh39_library_field(row, "name") != sh39_migration_foreign_name(count) || sh39_json_integer(row, "action") != count { return false; }
        usize timeout = 30000; if count == 5 { timeout = 300000; }
        if sh39_json_integer(row, "timeout_ms") != timeout || sh39_json_integer(row, "exit_code") != 0 || sh39_library_field(row, "stderr") != "" { return false; }
        count = count + 1;
    }
    return !state.failed && count == 11;
}

unsafe bool sh39_migration_foreign_write(ref Sh39FilesHost host, text filename, ref DBuffer bytes, ref DBuffer bindings) {
    DBuffer digest = d_buffer_create(65); if bytes.ok { winmd_sha256_hex(bytes.data, bytes.length, digest); }
    bool okay = bytes.ok && digest.ok && digest.length == 64 && sh39_files_write(host, filename, bytes) && sh39_semantic_bound(filename, d_buffer_text(digest), 33554432);
    d_put(bindings, filename); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10); d_buffer_destroy(digest); return okay && bindings.ok;
}

unsafe bool sh39_migration_foreign_bind(text filename, ref DBuffer bindings) {
    DBuffer digest = d_buffer_create(65); bool okay = sh39_semantic_hash(filename, 33554432, digest);
    d_put(bindings, filename); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10);
    d_buffer_destroy(digest); return okay && bindings.ok;
}

unsafe bool sh39_migration_foreign_clones(text originals, text original_root, text clone_root, ref DBuffer clones) {
    usize cursor = 0; text prefix = text.concat(original_root, "/");
    while cursor < text.byte_length(originals) {
        usize start = cursor; while cursor < text.byte_length(originals) && byte_at_or_zero(originals, cursor) != 0 { cursor = cursor + 1; }
        if cursor == text.byte_length(originals) { return false; } text filename = sh39_library_slice(originals, start, cursor - start); cursor = cursor + 1; start = cursor;
        while cursor < text.byte_length(originals) && byte_at_or_zero(originals, cursor) != 10 { cursor = cursor + 1; }
        if cursor == text.byte_length(originals) || cursor - start != 64 || !starts_with_ascii(filename, 0, prefix) { return false; }
        text relative = sh39_library_slice(filename, text.byte_length(prefix), text.byte_length(filename) - text.byte_length(prefix));
        text staged_name = "";
        if starts_with_ascii(relative, 0, "compiler/selfhost/") { staged_name = cli_remove_prefix(relative, "compiler/selfhost/"); }
        else if starts_with_ascii(relative, 0, "standard_library/") { staged_name = text.concat("_sdk/", cli_remove_prefix(relative, "standard_library/")); }
        if !sh39_migration_relative(staged_name) { return false; }
        text target = sh39_library_join(clone_root, staged_name); DBuffer digest = d_buffer_create(65);
        bool okay = false;
        if relative == "compiler/selfhost/openc.project.json" { okay = sh39_semantic_hash(target, 262144, digest); }
        else { d_put(digest, sh39_library_slice(originals, start, 64)); okay = sh39_semantic_bound(target, d_buffer_text(digest), 33554432); }
        d_put(clones, target); d_put_byte(clones, 0); d_put(clones, d_buffer_text(digest)); d_put_byte(clones, 10); d_buffer_destroy(digest);
        if !okay || !clones.ok { return false; } cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_migration_foreign_native(text artifact) {
    DBuffer bytes = sh39_library_read(text.concat(artifact, ".build.json"), 131072); text record = d_buffer_text(bytes);
    bool okay = bytes.ok && sh39_json_valid(record) && sh39_library_field(record, "status") == "PASS" && sh39_library_field(record, "backend") == "openc-x64-pe32" &&
        sh39_library_raw(record, "python_invoked") == "false" && sh39_library_raw(record, "dmd_invoked") == "false" && sh39_library_raw(record, "dub_invoked") == "false" &&
        sh39_library_raw(record, "tinycc_invoked") == "false" && sh39_library_raw(record, "external_assembler_invoked") == "false" && sh39_library_raw(record, "external_linker_invoked") == "false";
    d_buffer_destroy(bytes); return okay;
}

unsafe bool sh39_migration_foreign_probe(ref Sh39FilesHost host, text output, text expected_image) {
    if !sh39_json_valid(output) || sh39_library_field(output, "schema") != "openc.sh39.migration_isolation_probe.v1" || sh39_library_field(output, "status") != "PASS" ||
        sh39_library_raw(output, "partial") != "false" || sh39_json_integer(output, "foreign_attempts_observed") != 8 || sh39_json_integer(output, "foreign_attempts_denied") != 8 ||
        !sh39_files_same_identity(host, sh39_library_field(output, "executable"), expected_image) { return false; }
    text[6] fields = {"copied_image_readable", "isolated_write_read_cleanup", "original_image_read_denied", "original_project_read_denied", "environment_sanitized", "copied_child_creation_denied"};
    usize index = 0; while index < 6 { if sh39_library_raw(output, fields[index]) != "true" { return false; } index = index + 1; }
    if sh39_json_integer(output, "original_image_error") != 5 || sh39_json_integer(output, "original_project_error") != 5 || sh39_json_integer(output, "copied_child_error") != 367 { return false; }
    text[6] names = {"python.exe", "python3.exe", "py.exe", "powershell.exe", "pwsh.exe", "cmd.exe"};
    JsonState state = JsonState{cursor = 0, failed = false}; text attempts = sh39_library_raw(output, "foreign_attempts"); index = 0;
    while !state.failed {
        text row = sh39_library_next(attempts, state); if row == "" { break; }
        if index >= 8 || sh39_library_raw(row, "creation_denied") != "true" { return false; }
        text executable = sh39_library_field(row, "executable"); usize error = sh39_json_integer(row, "win32_error");
        if index < 6 { if executable != names[index] || sh39_library_raw(row, "implicit_search") != "true" { return false; } }
        else { if sh39_library_raw(row, "implicit_search") != "false" || error != 367 { return false; } }
        if error != 2 && error != 3 && error != 5 && error != 367 && error != 1260 { return false; } index = index + 1;
    }
    return !state.failed && index == 8;
}

unsafe bool sh39_migration_foreign_observe(ref Sh39MigrationIsolation isolation, ref DBuffer environment, text command, text directory,
    text expected, text image_reference, usize timeout, bool ready, ref bool completed, ref DBuffer report) {
    Sh39Capture result = sh39_capture_create(1048576); ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
    bool captured = false;
    if ready { captured = sh39_process_capture_isolated(command, directory, "", timeout, environment.data, isolation.sid, result); }
    completed = result.complete;
    bool passed = captured && result.isolated && result.launched && result.complete && result.guarded_before_execution && result.exit_observed && result.exit_code == 0 &&
        !result.timed_out && !result.memory_exceeded && !result.output_exceeded && result.errors.length == 0 &&
        result.private_limit == 268435456 && result.job_private_limit == 268435456 && result.working_set_limit == 67108864 &&
        result.peak_private > 0 && result.peak_private <= 268435456 && result.peak_job_private > 0 && result.peak_job_private <= 268435456 &&
        result.peak_working_set > 0 && result.peak_working_set <= 67108864 && result.elapsed_ticks > 0 && result.ticks_per_second > 0;
    bool probe = expected == "isolation-probe";
    if probe {
        Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
        passed = passed && host.ok && sh39_migration_foreign_probe(host, d_buffer_text(result.output), image_reference);
    } else { passed = passed && d_buffer_text(result.output) == expected; }
    DBuffer digest = d_buffer_create(65); DBuffer bytes = d_buffer_create(text.byte_length(command) + 1); d_put(bytes, command); winmd_sha256_hex(bytes.data, bytes.length, digest); d_buffer_destroy(bytes);
    d_put(report, "\"command\":"); sh39_library_json(report, command); d_put(report, ",\"command_sha256\":"); sh39_library_json(report, d_buffer_text(digest)); d_buffer_destroy(digest);
    d_put(report, ",\"ready\":"); native_put_bool(report, ready); d_put(report, ",\"expected_stdout\":"); sh39_library_json(report, expected);
    d_put(report, ",\"measurement\":"); sh39_capture_report(report, result); return passed && report.ok;
}
