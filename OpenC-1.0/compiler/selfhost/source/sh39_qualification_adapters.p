import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

bool sh39_qualification_requires_project(text name) {
    return name == "sh38-data" || name == "test_native_object_cache" || name == "test_native_object_cache_retry" || name == "test_cache_file_hash" ||
        name == "test_coff_hash_fallback" || name == "test_frontend_publication" || name == "integer-boundaries" ||
        name == "statement-handoff" || name == "native-worker-pool";
}

unsafe bool sh39_qualification_select_project(ref Sh39Options options, text image_hash) {
    text report; status loaded = file.read_text(options.bootstrap, out report); if !loaded.ok { return false; }
    scope sh28_platform_release_text(report);
    DBuffer digest = d_buffer_create(65); ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    DBuffer bytes = d_buffer_create(text.byte_length(report) + 1); d_put(bytes, report);
    if bytes.ok { winmd_sha256_hex(bytes.data, bytes.length, digest); } d_buffer_destroy(bytes);
    if !digest.ok || !sh39_bootstrap_proof(options, image_hash) || !sh39_hash_matches(options.bootstrap, d_buffer_text(digest)) { return false; }
    text selected = sh39_decoded_field(report, "project"); text expected = sh39_decoded_field(report, "project_sha256");
    bool valid = selected != "" && sh39_hash_matches(selected, expected) && (options.source_project == "" || options.source_project == selected);
    sh28_platform_release_text(expected);
    if !valid { sh28_platform_release_text(selected); return false; }
    options.source_project = selected; return true;
}

unsafe bool sh39_qualification_snapshot_ledger(text project, ref DBuffer binding) {
    text directory = path.directory(project);
    text snapshot_path = sh39_workflow_join(directory, "snapshot.json"); text ledger_path = sh39_workflow_join(directory, "snapshot-files.json");
    DBuffer snapshot = sh39_library_read(snapshot_path, 65536); DBuffer ledger = sh39_library_read(ledger_path, 8388608);
    ptr byte snapshot_owner = reinterpret(ptr byte, &snapshot); scope d_buffer_destroy_owner(snapshot_owner);
    ptr byte ledger_owner = reinterpret(ptr byte, &ledger); scope d_buffer_destroy_owner(ledger_owner);
    text report = d_buffer_text(snapshot); text records = d_buffer_text(ledger);
    bool admitted = snapshot.ok && ledger.ok && sh39_json_valid(report) && sh39_json_valid(records) &&
        sh39_json_field(report, "schema") == "\"openc.sh39.component_snapshot.v2\"" && sh39_json_field(report, "status") == "\"PASS\"" &&
        sh39_json_field(report, "qualification_claimed") == "false" && sh39_json_field(report, "source_and_copy_unchanged") == "true" &&
        sh39_qualification_text_field(report, "project", project) && sh39_json_field(records, "schema") == "\"openc.sh39.frozen_source.v1\"";
    text project_hash = sh39_decoded_field(report, "project_sha256"); text ledger_hash = sh39_decoded_field(report, "copied_files_ledger_sha256");
    text source_hash = sh39_decoded_field(report, "source_inputs_sha256");
    admitted = admitted && sh39_hash_matches(project, project_hash) && sh39_hash_matches(ledger_path, ledger_hash) &&
        sh39_hash_matches(sh39_workflow_join(directory, "source-inputs.before.json"), source_hash) &&
        sh39_hash_matches(sh39_workflow_join(directory, "source-inputs.after.json"), source_hash);
    admitted = admitted && sh39_qualification_configuration_bindings(directory, binding);
    text inputs = sh39_json_field(records, "inputs"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; bool found_project = false;
    while admitted && !state.failed {
        text row = sh39_scripting_next(inputs, state); if row == "" { break; }
        if sh39_json_field(row, "input_root") != "\"project\"" { continue; }
        text relative = sh39_decoded_field(row, "path"); text expected = sh39_decoded_field(row, "sha256");
        text filename = sh39_workflow_join(directory, relative);
        admitted = sh39_relative_safe(relative) && sh39_hash_matches(filename, expected);
        if relative == "openc.project.json" { found_project = expected == project_hash; }
        d_put(binding, relative); d_put_byte(binding, 0); d_put(binding, expected); d_put_byte(binding, 10);
        sh28_platform_release_text(relative); sh28_platform_release_text(expected); sh28_platform_release_text(filename); count = count + 1;
    }
    usize required = sh39_json_integer(report, "main_source_count");
    bool valid = admitted && !state.failed && found_project && required != 0 && required != ~cast(usize, 0) && count >= required + 1 && binding.ok;
    d_put(binding, "snapshot.json"); d_put_byte(binding, 0);
    DBuffer snapshot_hash = d_buffer_create(65); bool hashed = cli_workflow_sha256(snapshot_path, snapshot_hash);
    d_put(binding, d_buffer_text(snapshot_hash)); d_put_byte(binding, 10); d_buffer_destroy(snapshot_hash);
    sh28_platform_release_text(project_hash); sh28_platform_release_text(ledger_hash); sh28_platform_release_text(source_hash);
    sh28_platform_release_text(snapshot_path); sh28_platform_release_text(ledger_path); return valid && hashed && binding.ok;
}

unsafe bool sh39_qualification_configuration_bindings(text directory, ref DBuffer binding) {
    DBuffer source = sh39_library_read(sh39_workflow_join(directory, "source-inputs.before.json"), 8388608);
    ptr byte source_owner = reinterpret(ptr byte, &source); scope d_buffer_destroy_owner(source_owner);
    text document = d_buffer_text(source);
    if !source.ok || !sh39_json_valid(document) || sh39_json_field(document, "schema") != "\"openc.sh39.declared_compiler_inputs.v1\"" { return false; }
    text configurations = sh39_json_field(document, "configuration_bindings"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    if !sh39_directory_api(api) { return false; } scope sh28_platform_library_close(api.library);
    while !state.failed {
        text configuration = sh39_scripting_next(configurations, state); if configuration == "" { break; }
        text expected_key = "\"runtime_directory\""; if count == 1 { expected_key = "\"standard_library_directory\""; }
        if count >= 2 || sh39_json_field(configuration, "key") != expected_key { return false; }
        JsonState files = JsonState{cursor = 0, failed = false}; text entries = sh39_json_field(configuration, "files");
        text row = sh39_scripting_next(entries, files); if row == "" || sh39_scripting_next(entries, files) != "" || files.failed { return false; }
        text filename = sh39_decoded_field(row, "path"); text present = sh39_json_field(row, "present"); bool valid = false;
        if present == "false" { valid = sh39_inventory_attributes(filename, api) == 0; }
        if present == "true" {
            text digest = sh39_decoded_field(row, "sha256"); usize bytes; status sized = sh39_file_size(filename, out bytes);
            if sized.ok { valid = bytes == sh39_json_integer(row, "bytes") && sh39_hash_matches(filename, digest); } sh28_platform_release_text(digest);
        }
        d_put(binding, filename); d_put_byte(binding, 0); d_put(binding, row); d_put_byte(binding, 10); sh28_platform_release_text(filename);
        if !valid || !binding.ok { return false; } count = count + 1;
    }
    return !state.failed && count == 2;
}

unsafe bool sh39_qualification_component_project(ref Sh39Options options, text image_hash, ref DBuffer report) {
    if options.bootstrap != "" { return sh39_qualification_select_project(options, image_hash); }
    if options.source_project == "" { return !sh39_qualification_requires_project(options.gate); }
    text directory = sh39_workflow_join(options.output, "producer-input-proof"); status created = sh28_template_create_directory(directory);
    if !created.ok { sh28_platform_release_text(directory); return false; }
    DBuffer before = d_buffer_create(8388608); DBuffer after = d_buffer_create(8388608);
    bool admitted = sh39_qualification_snapshot_ledger(options.source_project, before);
    text executable = sh39_workflow_join(directory, "reproduced.exe");
    DBuffer command = d_buffer_create(32768); cli_workflow_command_start(command, options.compiler, "build");
    cli_workflow_command_named_argument(command, "--project=", options.source_project); cli_workflow_command_named_argument(command, "--output=", executable); d_put(command, " --no-cache");
    Sh39Capture captured = sh39_capture_create(4194304); bool observed = false;
    if admitted && command.ok { observed = sh39_process_capture(d_buffer_text(command), options.root, "", 300000, captured); }
    bool reproduced = observed && captured.complete && captured.exit_observed && captured.exit_code == 0 && captured.guarded_before_execution &&
        !captured.timed_out && !captured.memory_exceeded && !captured.output_exceeded && captured.private_limit == 268435456 &&
        captured.job_private_limit == 268435456 && captured.working_set_limit == 67108864 && !captured.root_only_process_limit &&
        sh39_hash_matches(executable, image_hash) && sh39_hash_matches(options.compiler, image_hash);
    bool unchanged = admitted && sh39_qualification_snapshot_ledger(options.source_project, after) && d_buffer_text(before) == d_buffer_text(after);
    DBuffer proof = d_buffer_create(12582912); d_put(proof, "{\"schema\":\"openc.sh39.producer_input_proof.v1\",\"scope\":\"single native reproduction of explicit immutable producer; not twenty-generation qualification\",\"qualification_claimed\":false,\"source_project\":");
    cli_json_text(proof, options.source_project); d_put(proof, ",\"compiler_sha256\":"); cli_json_text(proof, image_hash);
    d_put(proof, ",\"command\":"); cli_json_text(proof, d_buffer_text(command)); d_put(proof, ",\"measurement\":");
    if captured.launched { sh39_capture_report(proof, captured); } else { d_put(proof, "null"); }
    d_put(proof, ",\"byte_identical_reproduction\":"); native_put_bool(proof, reproduced); d_put(proof, ",\"producer_inputs_unchanged\":"); native_put_bool(proof, unchanged);
    d_put(proof, ",\"status\":"); sh39_put_status(proof, reproduced && unchanged); d_put(proof, "}\n");
    text filename = sh39_workflow_join(directory, "report.json"); bool written = proof.ok && sh39_write_new(filename, d_buffer_text(proof));
    d_put(report, ",\"producer_input_proof\":"); cli_json_text(report, filename);
    d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(command); d_buffer_destroy(proof); sh39_capture_destroy_owner(reinterpret(ptr byte, &captured));
    sh28_platform_release_text(directory); sh28_platform_release_text(executable); sh28_platform_release_text(filename); return reproduced && unchanged && written;
}

unsafe usize sh39_qualification_array_count(text array) {
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed { text item = sh39_scripting_next(array, state); if item == "" { break; } count = count + 1; }
    if state.failed { return ~cast(usize, 0); } return count;
}

unsafe bool sh39_qualification_true_checks(text checks, usize required) {
    if !sh39_json_valid(checks) || sh39_lsp_object_members(checks) != required { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(checks, state, 123) { return false; }
    DBuffer seen = d_buffer_create(262144); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(seen_owner);
    usize count = 0; project_json_skip_space(checks, state);
    while !state.failed && byte_at_or_zero(checks, state.cursor) != 125 {
        TextSpan key = project_json_string(checks, state); DBuffer marker = d_buffer_create(key.length + 3);
        d_put(marker, "\n"); d_put(marker, project_slice(checks, key.start, key.length)); d_put(marker, "\n");
        bool duplicate = native_contains(d_buffer_text(seen), d_buffer_text(marker)); d_put(seen, d_buffer_text(marker)); d_buffer_destroy(marker);
        if duplicate || !seen.ok || !project_json_take(checks, state, 58) { return false; }
        project_json_skip_space(checks, state); usize start = state.cursor;
        if !sh39_json_value(checks, state, 1) || project_slice(checks, start, state.cursor - start) != "true" { return false; }
        count = count + 1; project_json_skip_space(checks, state); if byte_at_or_zero(checks, state.cursor) == 125 { break; }
        if !project_json_take(checks, state, 44) { return false; }
    }
    return !state.failed && count == required && project_json_take(checks, state, 125);
}

unsafe bool sh39_qualification_adapter_report(text name, usize family, text report, text source_project) {
    if !sh39_json_valid(report) || sh39_json_field(report, "status") != "\"PASS\"" || !sh39_qualification_text_field(report, "gate", name) ||
        sh39_json_field(report, "partial") != "false" { return false; }
    if family == 13 {
        usize assertions = sh39_json_integer(report, "assertions"); usize commands = sh39_json_integer(report, "commands");
        if sh39_json_field(report, "schema") != "\"openc.sh39.compiler_cache_gate.v1\"" ||
            sh39_json_field(report, "legacy_python_invoked") != "false" || sh39_json_integer(report, "failures") != 0 ||
            assertions == 0 || assertions == ~cast(usize, 0) || commands == 0 || commands == ~cast(usize, 0) ||
            sh39_qualification_array_count(sh39_json_field(report, "observations")) != assertions ||
            !sh39_qualification_text_field(report, "legacy_authority_sha256", sh39_cc_authority_digest(name)) ||
            !sh39_qualification_text_field(report, "source_project", source_project) { return false; }
        usize expected_assertions = 0; usize expected_commands = 0;
        if name == "test_module_coff_set" { expected_assertions = 64; expected_commands = 22; }
        if name == "test_coff_relocation_targets" { expected_assertions = 30; expected_commands = 11; }
        if name == "test_coff_bounded_reader" { expected_assertions = 13; expected_commands = 3; }
        if name == "test_native_frontend_edges" { expected_assertions = 65; expected_commands = 26; }
        if expected_assertions != 0 && (assertions != expected_assertions || commands != expected_commands) { return false; }
        JsonState rows = JsonState{cursor = 0, failed = false}; text observations = sh39_json_field(report, "observations");
        while !rows.failed { text row = sh39_scripting_next(observations, rows); if row == "" { break; } if sh39_json_field(row, "passed") != "true" { return false; } }
        return !rows.failed;
    }
    if family == 14 {
        usize required = 0;
        if name == "array-initializers" { required = 15; } if name == "indexed-bindings" || name == "argument-snapshot" { required = 13; }
        if name == "statement-handoff" { required = 9; } if name == "integer-boundaries" { required = 135; } if name == "native-worker-pool" { required = 47; }
        text checks = sh39_json_field(report, "checks");
        return required != 0 && sh39_json_field(report, "schema") == "\"openc.sh39.core_gate.v1\"" &&
            sh39_json_field(report, "authority_executed") == "false" && sh39_json_integer(report, "checks_total") == required &&
            sh39_json_integer(report, "checks_passed") == required && sh39_qualification_true_checks(checks, required) &&
            sh39_json_field(checks, "supplied_compiler_and_fresh_directory") == "true" && sh39_json_field(checks, "original_disk_headroom") == "true" &&
            sh39_json_field(checks, "compiler_and_bound_inputs_unchanged") == "true";
    }
    if family == 15 {
        usize required = 8; usize observations = 16; text schema = "\"openc.sh39.filesystem_migration.v1\"";
        if name == "sh39-foreign-runtime-unavailable" { required = 11; observations = 11; schema = "\"openc.sh39.foreign_runtime_migration.v1\""; }
        bool valid = sh39_json_field(report, "schema") == schema && sh39_json_integer(report, "cases_total") == required &&
            sh39_json_integer(report, "cases_passed") == required && sh39_qualification_array_count(sh39_json_field(report, "cases")) == required &&
            sh39_json_integer(report, "observations") == observations && sh39_json_integer(report, "observations_completed") == observations &&
            sh39_json_field(report, "source_and_compiler_unchanged") == "true" && sh39_json_field(report, "python_invoked") == "false";
        if required == 11 {
            valid = valid && sh39_json_integer(report, "generations_completed") == 1 && sh39_json_integer(report, "required_generations") == 1 &&
                sh39_json_field(report, "full_20_generation_lineage_separately_required") == "true" && sh39_json_field(report, "lineage_waived") == "false" &&
                sh39_json_field(report, "package_contains_only_copied_exe") == "true" && sh39_json_field(report, "profile_handles_cleaned") == "true" &&
                sh39_json_field(report, "reused_legacy_report") == "false";
        } else { valid = valid && sh39_qualification_text_field(report, "golden_sha256", sh39_migration_fs_digest()); }
        return valid;
    }
    if family == 16 {
        bool common = sh39_json_field(report, "source_and_compiler_unchanged") == "true" && sh39_json_field(report, "reused_legacy_report") == "false";
        if name == "sh39-host-archive" {
            return common && sh39_json_field(report, "schema") == "\"openc.sh39.host_archive_gate.v1\"" && sh39_json_field(report, "python_invoked") == "false" &&
                sh39_json_integer(report, "required_observations") == 38 && sh39_json_integer(report, "observations") == 38 &&
                sh39_json_integer(report, "passed") == 38 && sh39_qualification_array_count(sh39_json_field(report, "cases")) == 38;
        }
        usize rows = sh39_json_integer(report, "inventory_rows"); text audit = sh39_json_field(report, "audit");
        return common && sh39_json_field(report, "schema") == "\"openc.sh39.dependency_closure_gate.v2\"" && sh39_json_field(report, "foreign_runtime_invoked") == "false" &&
            sh39_json_integer(report, "deferred_research_warnings") == 38 && sh39_json_field(report, "deferred_research_is_not_pass") == "true" &&
            sh39_json_integer(audit, "deferred_research_warnings") == 38 &&
            sh39_json_integer(report, "native_replacements") == 173 && sh39_json_integer(audit, "native_replacements") == 173 &&
            sh39_json_integer(report, "retired_history_warnings") == 72 && sh39_json_integer(audit, "retired_history_warnings") == 72 &&
            sh39_json_field(report, "history_is_not_pass") == "true" && sh39_json_field(report, "original_classifications_preserved") == "true" &&
            sh39_qualification_text_field(report, "maintained_review_sha256", sh39_tool_review_sha256()) &&
            rows != 0 && rows != ~cast(usize, 0) && sh39_json_integer(report, "convert_remaining") == 0 && sh39_json_integer(report, "invalid_classifications") == 0 &&
            sh39_json_integer(report, "active_foreign_or_shell_calls") == 0 && sh39_json_field(report, "audit_integrity_pass") == "true" &&
            sh39_json_field(audit, "status") == "\"PASS\"" && sh39_json_integer(audit, "errors") == 0 &&
            sh39_json_integer(audit, "inventory_rows") == rows && sh39_json_integer(audit, "scanned_files") == rows;
    }
    return false;
}

unsafe bool sh39_qualification_bound_record(text root, text record, text member, usize limit) {
    text relative = sh39_decoded_field(record, member); text digest = sh39_decoded_field(record, "sha256");
    usize expected = sh39_json_integer(record, "bytes"); bool valid = expected <= limit && sh39_relative_safe(relative);
    text filename = sh39_workflow_join(root, relative); usize actual; status sized = sh39_file_size(filename, out actual);
    if !sized.ok { valid = false; } else { valid = valid && actual == expected && sh39_hash_matches(filename, digest); }
    sh28_platform_release_text(relative); sh28_platform_release_text(digest); sh28_platform_release_text(filename); return valid;
}

bool sh39_qualification_observed_exit(text value) {
    usize cursor = 0; usize limit = 2147483647;
    if byte_at_or_zero(value, 0) == 45 { cursor = 1; limit = 2147483648; }
    if cursor == text.byte_length(value) { return false; } usize result = 0;
    while cursor < text.byte_length(value) {
        u8 token = byte_at_or_zero(value, cursor); if token < 48 || token > 57 { return false; }
        usize digit = cast(usize, token - 48); if result > (limit - digit) / 10 { return false; }
        result = result * 10 + digit; cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_qualification_frozen_ledger(text ledger, text current, usize copied) {
    if ledger != current || !sh39_json_valid(ledger) || sh39_json_field(ledger, "schema") != "\"openc.sh39.canonical_readonly_inputs.v1\"" ||
        !sh39_network_profile_value_equal(sh39_json_field(ledger, "policy"), sh39_discovery_policy()) ||
        copied == 0 || copied == ~cast(usize, 0) { return false; }
    text roots = sh39_json_field(ledger, "input_roots");
    text project = sh39_decoded_field(roots, "project"); bool rooted = project != ""; sh28_platform_release_text(project);
    text repository = sh39_decoded_field(roots, "repository-ci"); bool repository_present = repository != ""; sh28_platform_release_text(repository);
    if !rooted || sh39_lsp_object_members(roots) != 2 ||
        (!repository_present && sh39_json_field(roots, "repository-ci") != "null") { return false; }
    DBuffer seen = d_buffer_create(4194304); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(seen_owner);
    JsonState state = JsonState{cursor = 0, failed = false}; text inputs = sh39_json_field(ledger, "inputs"); usize count = 0;
    while !state.failed {
        text record = sh39_scripting_next(inputs, state); if record == "" { break; }
        text origin = sh39_json_field(record, "input_root");
        if origin != "\"project\"" && origin != "\"repository-ci\"" { return false; }
        if origin == "\"repository-ci\"" && !repository_present { return false; }
        text relative = sh39_decoded_field(record, "path"); text digest = sh39_decoded_field(record, "sha256");
        usize bytes = sh39_json_integer(record, "bytes");
        bool valid = sh39_relative_safe(relative) && sh39_digest_valid(digest) && bytes != ~cast(usize, 0);
        DBuffer marker = d_buffer_create(text.byte_length(relative) * 6 + 64);
        d_put(marker, "\n"); d_put(marker, origin); d_put(marker, ":"); cli_json_text(marker, relative); d_put(marker, "\n");
        valid = valid && marker.ok && !native_contains(d_buffer_text(seen), d_buffer_text(marker));
        d_put(seen, d_buffer_text(marker)); d_buffer_destroy(marker);
        sh28_platform_release_text(relative); sh28_platform_release_text(digest);
        if !valid || !seen.ok { return false; }
        if origin == "\"project\"" { if bytes > 4194304 { return false; } count = count + 1; }
    }
    return !state.failed && count == copied;
}

unsafe bool sh39_qualification_frozen_inputs(text root, text directory, text row, bool contract38) {
    text record = sh39_json_field(row, "frozen_inputs");
    text artifact = "raw/0-project-inputs.bin"; if contract38 { artifact = "raw/2-project-inputs.bin"; }
    if sh39_json_field(row, "id") != "\"isolated-copy-source-identities\"" ||
        !sh39_qualification_text_field(record, "artifact", artifact) ||
        !sh39_qualification_bound_record(directory, record, "artifact", 8388608) { return false; }
    text filename = sh39_workflow_join(directory, artifact);
    DBuffer frozen = sh39_library_read(filename, 8388608); sh28_platform_release_text(filename);
    ptr byte frozen_owner = reinterpret(ptr byte, &frozen); scope d_buffer_destroy_owner(frozen_owner);
    DBuffer current = d_buffer_create(8388608); ptr byte current_owner = reinterpret(ptr byte, &current); scope d_buffer_destroy_owner(current_owner);
    text ledger = d_buffer_text(frozen);
    if !frozen.ok || !sh39_discovery_inventory(root, current) || !current.ok ||
        !sh39_qualification_frozen_ledger(ledger, d_buffer_text(current), sh39_json_integer(row, "copied_files")) { return false; }
    text clone_relative = "isolated-inputs"; if contract38 { clone_relative = "stale-packaging-inputs"; }
    text clone = sh39_workflow_join(directory, clone_relative); scope sh28_platform_release_text(clone);
    JsonState state = JsonState{cursor = 0, failed = false}; text inputs = sh39_json_field(ledger, "inputs");
    while !state.failed {
        text input = sh39_scripting_next(inputs, state); if input == "" { break; }
        if sh39_json_field(input, "input_root") == "\"project\"" &&
            !sh39_qualification_bound_record(clone, input, "path", 4194304) { return false; }
    }
    return !state.failed;
}

text sh39_qualification_reference_case(text name, usize index) {
    if index >= 10 { return ""; }
    if name == "sh39-generator-freshness" {
        text[10] names = {"assets-full-check", "metadata-generate-and-check", "reference-full-all-check", "resources-full-check", "register-full-check",
            "assets-negative-drift", "metadata-negative-drift", "reference-negative-drift", "resources-negative-drift", "register-negative-drift"};
        return names[index];
    }
    if name == "sh39-source-registration" {
        text[10] names = {"all-compiler-source-units-registered", "source-inventory-completeness-and-release-plan", "sdk-reference-and-generated-resource-membership",
            "all-reference-authorities-fresh", "real-frontend-full-sdk-metadata", "every-declaration-field-and-raw-foundation-covered-once",
            "missing-and-duplicate-api-catalog-rejected", "new-sdk-contract-review-bindings-fresh", "missing-generated-source-membership", "missing-sdk-source-rejected"};
        return names[index];
    }
    return "";
}

unsafe bool sh39_qualification_reference_report(ref Sh39Options options, text name, text directory, text report) {
    bool generator = name == "sh37-generator-tests";
    bool programs38 = name == "sh38-programs-native" || name == "sh38-programs-script";
    bool frozen_inputs = name == "sh39-generator-freshness" || name == "sh39-source-registration";
    bool contract38 = name == "sh38-contract-tests";
    usize required_cases = 0;
    if name == "sh37-programs-native" || name == "sh37-programs-script" { required_cases = 27; }
    if programs38 { required_cases = 60; }
    if name == "hosted-differential" { required_cases = 134; }
    if name == "hosted-windows" { required_cases = 24; }
    if generator { required_cases = 17; } if name == "reference-examples" { required_cases = 32; } if frozen_inputs { required_cases = 10; }
    if name == "generated-reference" { required_cases = 5; }
    if name == "sh39-ci-controller" { required_cases = 75; }
    if name == "sh38-contract-tests" { required_cases = sh39_contract38_required_cases(); }
    if required_cases == 0 || !sh39_json_valid(report) || !sh39_qualification_text_field(report, "gate", name) ||
        sh39_json_field(report, "schema") != "\"openc.sh39.reference_gate.v1\"" || sh39_json_field(report, "implementation_language") != "\"OpenC\"" ||
        sh39_json_field(report, "python_invoked") != "false" || sh39_json_field(report, "reused_legacy_report") != "false" || sh39_json_field(report, "partial") != "false" ||
        sh39_json_field(report, "status") != "\"PASS\"" || sh39_json_integer(report, "required_cases") != required_cases || sh39_json_integer(report, "cases_total") != required_cases ||
        sh39_json_integer(report, "cases_passed") != required_cases || sh39_json_integer(report, "failures") != 0 { return false; }
    text image_hash = sh39_decoded_field(report, "compiler_sha256"); bool image = sh39_hash_matches(options.compiler, image_hash); sh28_platform_release_text(image_hash);
    usize bytes; status sized = sh39_file_size(options.compiler, out bytes); if !sized.ok { return false; }
    if !image || sh39_json_integer(report, "compiler_bytes") != bytes || bytes == 0 || bytes > 33554432 { return false; }
    JsonState bindings = JsonState{cursor = 0, failed = false}; text inputs = sh39_json_field(report, "source_bindings"); usize bound = 0;
    while !bindings.failed { text row = sh39_scripting_next(inputs, bindings); if row == "" { break; } if !sh39_qualification_bound_record(options.root, row, "path", 4194304) { return false; } bound = bound + 1; }
    if bindings.failed || (!frozen_inputs && bound == 0) { return false; }
    DBuffer seen = d_buffer_create(262144); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(seen_owner);
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_json_field(report, "rows"); usize count = 0; usize cases = 0; usize commands = 0;
    bool unicode_fixture = false; bool large_fixture = false; usize artifacts = 0; usize frozen_artifacts = 0;
    bool copy_required = false; bool original_unchanged = false; bool identities_unchanged = false;
    while !state.failed {
        text row = sh39_scripting_next(rows, state); if row == "" { break; }
        text id = sh39_decoded_field(row, "id"); DBuffer marker = d_buffer_create(text.byte_length(id) + 3); d_put(marker, "\n"); d_put(marker, id); d_put(marker, "\n");
        bool unique = id != "" && !native_contains(d_buffer_text(seen), d_buffer_text(marker)); d_put(seen, d_buffer_text(marker)); d_buffer_destroy(marker);
        if id == "complete-isolated-input-copy-required" { copy_required = true; }
        if id == "complete-original-inputs-unchanged" { original_unchanged = true; }
        if id == "complete-source-and-compiler-identities-unchanged" { identities_unchanged = true; }
        sh28_platform_release_text(id);
        if !unique || !seen.ok || sh39_json_field(row, "passed") != "true" { return false; }
        if sh39_json_field(row, "kind") == "\"retained-case\"" {
            if frozen_inputs && !sh39_qualification_text_field(row, "id", sh39_qualification_reference_case(name, cases)) { return false; }
            cases = cases + 1;
        }
        if sh39_json_field(row, "frozen_inputs") != "" {
            if (!frozen_inputs && !contract38) || frozen_artifacts != 0 || !sh39_qualification_frozen_inputs(options.root, directory, row, contract38) { return false; }
            frozen_artifacts = frozen_artifacts + 1;
        }
        text raw_fixture = sh39_json_field(row, "raw_fixture");
        if raw_fixture != "" {
            if !generator || !sh39_qualification_bound_record(directory, raw_fixture, "artifact", 65536) { return false; }
            text artifact = sh39_json_field(raw_fixture, "artifact"); usize artifact_bytes = sh39_json_integer(raw_fixture, "bytes");
            if artifact == "\"raw/0-unicode-fixture.bin\"" && artifact_bytes == 40960 && !unicode_fixture { unicode_fixture = true; }
            else if artifact == "\"raw/0-large-fixture.bin\"" && artifact_bytes == 65536 && !large_fixture { large_fixture = true; }
            else { return false; }
            artifacts = artifacts + 1;
        }
        text measurement = sh39_json_field(row, "measurement");
        if measurement != "" {
            if sh39_json_field(measurement, "launched") != "true" || sh39_json_field(measurement, "supervision_complete") != "true" ||
                sh39_json_field(measurement, "guarded_before_execution") != "true" || !sh39_qualification_observed_exit(sh39_json_field(measurement, "exit_code")) ||
                sh39_json_field(measurement, "timed_out") != "false" || sh39_json_field(measurement, "memory_limit_exceeded") != "false" ||
                sh39_json_field(measurement, "output_limit_exceeded") != "false" || sh39_json_integer(measurement, "peak_private_bytes") > 268435456 ||
                sh39_json_integer(measurement, "peak_job_private_bytes") > 268435456 || sh39_json_integer(measurement, "peak_working_set_bytes") > 67108864 { return false; }
            text stdout = sh39_json_field(row, "stdout"); text stderr = sh39_json_field(row, "stderr");
            usize output_bytes = sh39_json_integer(stdout, "bytes"); usize error_bytes = sh39_json_integer(stderr, "bytes");
            if output_bytes > 4194304 || error_bytes > 4194304 || output_bytes + error_bytes > 4194304 ||
                !sh39_qualification_bound_record(directory, stdout, "artifact", 4194304) || !sh39_qualification_bound_record(directory, stderr, "artifact", 4194304) { return false; }
            commands = commands + 1;
        }
        count = count + 1;
    }
    usize required_commands = 31; text execution = "\"native\"";
    if name == "sh37-programs-script" { required_commands = 28; execution = "\"cli-script\""; }
    if generator { required_commands = 0; }
    if name == "reference-examples" { required_commands = 70; }
    if name == "sh39-generator-freshness" { required_commands = 18; }
    if name == "sh39-source-registration" { required_commands = 7; }
    if name == "generated-reference" { required_commands = 6; }
    if name == "sh39-ci-controller" { required_commands = 55; }
    if name == "hosted-differential" { required_commands = 401; }
    if name == "hosted-windows" { required_commands = 70; }
    if name == "sh38-contract-tests" {
        if !sh39_contract38_report_inventory(options.compiler, options.root, directory, report) { return false; }
        required_commands = 4;
    }
    if programs38 {
        if !sh39_programs38_case_inventory(report, name == "sh38-programs-script") { return false; }
        if commands < 60 { return false; }
        required_commands = commands;
        if name == "sh38-programs-script" { execution = "\"cli-script\""; }
    }
    bool artifact_inventory = artifacts == 0;
    if generator { artifact_inventory = count == 22 && artifacts == 2 && unicode_fixture && large_fixture; }
    if frozen_inputs {
        usize required_rows = 61; if name == "sh39-source-registration" { required_rows = 28; }
        artifact_inventory = artifact_inventory && frozen_artifacts == 1 && count == required_rows && copy_required && original_unchanged;
    }
    if contract38 { artifact_inventory = artifact_inventory && frozen_artifacts == 1; }
    return !state.failed && cases == required_cases && commands == required_commands && artifact_inventory && identities_unchanged &&
        count == sh39_json_integer(report, "observations") && sh39_json_field(report, "execution") == execution;
}

unsafe bool sh39_qualification_module_graph_report(ref Sh39Options options, text directory, text report) {
    if sh39_json_field(report, "schema") != "\"openc.sh28.module_graph.public_windows.v2\"" ||
        sh39_json_field(report, "same_binary") != "true" || sh39_json_field(report, "partial") != "false" ||
        sh39_json_field(report, "python_invoked") != "false" || sh39_json_field(report, "reused_legacy_report") != "false" ||
        sh39_json_field(report, "implementation_language") != "\"OpenC\"" || sh39_json_field(report, "status") != "\"PASS\"" ||
        sh39_json_field(report, "compiler_size_goal_met") != "true" || sh39_json_integer(report, "local_passed") != 45 ||
        sh39_json_integer(report, "local_total") != 45 || sh39_json_integer(report, "required_local_total") != 45 { return false; }
    text[9] requirements = {"integrated_graph_verified", "profile_preservation_verified", "public_export_graph_parity_verified",
        "cross_source_execution_verified", "canonical_hosted_modules_verified", "complete_hosted_api_coverage",
        "complete_windows_api_coverage", "source_context_ownership_verified", "message_box_private_desktop"};
    usize index = 0;
    while index < 9 { if sh39_json_field(report, requirements[index]) != "true" { return false; } index = index + 1; }
    text component = sh39_json_field(report, "component_probe");
    if sh39_json_field(component, "execution") != "\"embedded\"" || sh39_json_field(component, "separate_executable") != "false" ||
        sh39_json_field(component, "inventory_complete") != "true" || sh39_json_field(component, "passed") != "true" ||
        sh39_json_integer(component, "required_cases") != 18 { return false; }
    text identity = sh39_decoded_field(sh39_json_field(report, "compiler"), "sha256");
    bool unchanged = sh39_hash_matches(options.compiler, identity) &&
        sh39_qualification_text_field(sh39_json_field(report, "evaluator"), "sha256", identity);
    sh28_platform_release_text(identity);
    text authority = sh39_decoded_field(report, "authority_sha256");
    unchanged = sh39_hash_matches(sh39_workflow_join(options.root, "compiler/selfhost/verify_sh28_eval_modules.py"), authority) && unchanged;
    sh28_platform_release_text(authority);
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    Sh39ReferenceGateNames names = sh39_gate_names_create(); bool complete = true;
    while !state.failed {
        text row = sh39_scripting_next(sh39_json_field(report, "tests"), state); if row == "" { break; }
        text name = sh39_decoded_field(row, "name");
        complete = name != "" && sh39_gate_name_find(names, name) == names.records.length && sh39_gate_name_add(names, name) &&
            sh39_json_field(row, "passed") == "true" && complete;
        sh28_platform_release_text(name); count = count + 1;
    }
    sh39_gate_names_destroy(names);
    return unchanged && complete && !state.failed && count == 45 && sh39_json_field(report, "coverage_gaps") == "[]" &&
        sh39_qualification_reference_report(options, "hosted-windows", sh39_workflow_join(directory, "public-windows"), sh39_json_field(report, "public_windows")) &&
        sh39_qualification_reference_report(options, "hosted-differential", sh39_workflow_join(directory, "public-hosted"), sh39_json_field(report, "public_hosted"));
}

unsafe bool sh39_qualification_core37_report(text name, text report) {
    usize required_checks = 0; usize required_observations = 0;
    if name == "sh37-language" { required_checks = 50; required_observations = 158; }
    if name == "sh37-console" { required_checks = 7; required_observations = 3; }
    text checks = sh39_json_field(report, "checks");
    if required_checks == 0 || !sh39_json_valid(report) || !sh39_qualification_text_field(report, "gate", name) ||
        sh39_json_field(report, "schema") != "\"openc.sh39.core_gate.v1\"" || sh39_json_field(report, "status") != "\"PASS\"" ||
        sh39_json_field(report, "partial") != "false" || sh39_json_field(report, "authority_executed") != "false" ||
        sh39_json_integer(report, "checks_total") != required_checks || sh39_json_integer(report, "checks_passed") != required_checks ||
        !sh39_qualification_true_checks(checks, required_checks) || sh39_json_field(checks, "supplied_compiler_and_fresh_directory") != "true" ||
        sh39_json_field(checks, "original_disk_headroom") != "true" || sh39_json_field(checks, "compiler_and_bound_inputs_unchanged") != "true" { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; text observations = sh39_json_field(report, "observations"); usize count = 0;
    while !state.failed {
        text row = sh39_scripting_next(observations, state); if row == "" { break; }
        text measurement = sh39_json_field(row, "measurement");
        if sh39_json_field(measurement, "launched") != "true" || sh39_json_field(measurement, "supervision_complete") != "true" ||
            sh39_json_field(measurement, "guarded_before_execution") != "true" || !sh39_qualification_observed_exit(sh39_json_field(measurement, "exit_code")) ||
            sh39_json_field(measurement, "timed_out") != "false" || sh39_json_field(measurement, "memory_limit_exceeded") != "false" ||
            sh39_json_field(measurement, "output_limit_exceeded") != "false" || sh39_json_field(measurement, "root_only_process_limit") != "false" ||
            sh39_json_integer(measurement, "private_limit_bytes") != 268435456 || sh39_json_integer(measurement, "job_private_limit_bytes") != 268435456 ||
            sh39_json_integer(measurement, "working_set_limit_bytes") != 67108864 || sh39_json_integer(measurement, "sample_interval_ms") != 5 ||
            sh39_json_field(measurement, "private_limit_enforcement") != "\"hard-inherited-process-before-resume\"" ||
            sh39_json_field(measurement, "job_limit_enforcement") != "\"hard-job-before-resume\"" ||
            sh39_json_integer(measurement, "sampled_peak_private_bytes") > 268435456 || sh39_json_integer(measurement, "peak_job_private_bytes") > 268435456 ||
            sh39_json_integer(measurement, "peak_working_set_bytes") > 67108864 || sh39_json_integer(measurement, "ticks_per_second") == 0 ||
            sh39_json_integer(measurement, "ticks_per_second") == ~cast(usize, 0) { return false; }
        count = count + 1;
    }
    return !state.failed && count == required_observations;
}

unsafe bool sh39_qualification_windows_report(text compiler, text directory, text report) {
    text checks = sh39_json_field(report, "checks");
    usize required = sh39_json_integer(report, "checks_total");
    if !sh39_json_valid(report) || sh39_json_field(report, "schema") != "\"openc.sh39.core_gate.v1\"" ||
        sh39_json_field(report, "status") != "\"PASS\"" || sh39_json_field(report, "partial") != "false" ||
        sh39_json_field(report, "authority_executed") != "false" || required != 21 ||
        sh39_json_integer(report, "checks_passed") != required || !sh39_qualification_true_checks(checks, required) ||
        sh39_json_field(checks, "legacy_strict_compiler_size_under_12_mib") != "true" { return false; }
    DBuffer result = sh39_library_read(sh39_workflow_join(directory, "result.json"), 65536);
    ptr byte owner = reinterpret(ptr byte, &result); scope d_buffer_destroy_owner(owner);
    text detail = d_buffer_text(result); text digest = sh39_decoded_field(detail, "compiler_sha256");
    bool valid = result.ok && sh39_json_valid(detail) && sh39_json_field(detail, "schema") == "\"openc.sh39.windows_backend.v1\"" &&
        sh39_json_field(detail, "status") == "\"PASS\"" && sh39_json_field(detail, "functional_status") == "\"PASS\"" &&
        sh39_json_field(detail, "legacy_strict_compiler_size_under_12_mib") == "true" &&
        sh39_json_integer(detail, "compiler_bytes") < 12582912 && sh39_hash_matches(compiler, digest) &&
        sh39_json_field(detail, "bootstrap_mode") == "false" && sh39_json_field(detail, "message_box_executed") == "false" &&
        sh39_json_field(detail, "visible_window_requested") == "false" && sh39_json_field(detail, "owned_STATIC_windows_only") == "true" &&
        sh39_json_field(detail, "imports_verified") == "true" && sh39_json_field(detail, "copied_alone") == "true" &&
        sh39_json_field(detail, "canonical_window_template") == "true";
    sh28_platform_release_text(digest);
    JsonState state = JsonState{cursor = 0, failed = false}; text windows = sh39_json_field(detail, "windows"); usize count = 0;
    usize[3] units = {0, 19, 32760};
    while !state.failed {
        text window = sh39_scripting_next(windows, state); if window == "" { break; }
        if count >= 3 { return false; }
        valid = valid && sh39_json_integer(window, "title_units") == units[count] && sh39_json_field(window, "status") == "\"PASS\"" &&
            sh39_json_field(window, "owned_and_hidden_before") == "true" && sh39_json_field(window, "owned_and_hidden_after") == "true" &&
            sh39_json_field(window, "destroyed") == "true";
        count = count + 1;
    }
    return valid && !state.failed && count == 3;
}

unsafe bool sh39_qualification_memory_report(text report) {
    text graph = sh39_json_field(report, "live_graph_contract");
    usize ticks = sh39_json_integer(graph, "elapsed_ticks"); usize frequency = sh39_json_integer(graph, "ticks_per_second");
    return sh39_json_integer(report, "memory_contract_cases") == 8 && sh39_json_field(report, "memory_contract_passed") == "true" &&
        sh39_json_field(report, "live_graph_passed") == "true" && sh39_json_field(graph, "complete") == "true" &&
        sh39_json_field(graph, "exit_code") == "0" && sh39_json_field(graph, "stdout") == "\"native-live-validation-12-memory-8-ok\\n\"" &&
        sh39_json_field(graph, "stderr") == "\"\"" && sh39_json_integer(graph, "peak_private_bytes") <= 268435456 &&
        sh39_json_integer(graph, "peak_job_private_bytes") <= 268435456 && sh39_json_integer(graph, "peak_working_set_bytes") <= 67108864 &&
        ticks != 0 && ticks != ~cast(usize, 0) && frequency != 0 && frequency != ~cast(usize, 0);
}

unsafe bool sh39_qualification_runtime_report(text report) {
    if !sh39_json_valid(report) || sh39_json_field(report, "schema") != "\"openc.sh39.compiler_runtime.v3\"" ||
        sh39_json_field(report, "status") != "\"PASS\"" || sh39_json_integer(report, "required_cases") != 8 ||
        sh39_json_integer(report, "passed_cases") != 8 || !sh39_qualification_memory_report(report) ||
        sh39_json_field(report, "source_contracts_passed") != "true" || sh39_json_field(report, "workflow_profile_contracts_passed") != "true" || sh39_json_integer(report, "narrow_update_cases") != 24 || sh39_json_field(report, "narrow_update_passed") != "true" ||
        sh39_json_field(sh39_json_field(report, "workflow_controller_launch"), "status") != "\"PASS\"" ||
        sh39_json_field(sh39_json_field(report, "workflow_controller_launch"), "timeout_admission_passed") != "true" ||
        !sh39_workflow_qualification_profile_valid(sh39_json_field(sh39_json_field(report, "workflow_controller_launch"), "profile")) ||
        sh39_qualification_array_count(sh39_json_field(report, "narrow_update_observations")) != 24 ||
        sh39_json_field(report, "literal_pool_contract") != "true" || sh39_json_field(report, "resource_index_contract") != "true" ||
        sh39_json_field(report, "native_stream_contract") != "true" ||
        sh39_json_field(report, "public_release_contract") != "true" ||
        sh39_json_integer(report, "process_exit_cases") != 20 || sh39_json_field(report, "process_exit_passed") != "true" ||
        sh39_json_integer(report, "current_copy_vectors") != 22 || sh39_json_integer(report, "current_copy_abi_cases") != 176 ||
        sh39_json_integer(report, "current_copy_rejections") != 2 || sh39_json_field(report, "current_copy_passed") != "true" ||
        sh39_json_integer(report, "initializer_location_cases") != 16 || sh39_json_field(report, "initializer_location_passed") != "true" ||
        sh39_json_integer(report, "out_forward_cases") != 13 || sh39_json_field(report, "out_forward_passed") != "true" ||
        sh39_json_field(sh39_json_field(report, "out_forward_contract"), "status") != "\"PASS\"" ||
        sh39_json_integer(sh39_json_field(report, "out_forward_contract"), "cases_total") != 13 ||
        sh39_json_integer(sh39_json_field(report, "out_forward_contract"), "cases_passed") != 13 ||
        sh39_json_field(sh39_json_field(report, "process_exit_contract"), "complete") != "true" ||
        sh39_json_integer(sh39_json_field(report, "process_exit_contract"), "exit_code") != 0 ||
        !sh39_qualification_text_field(sh39_json_field(report, "process_exit_contract"), "stdout", "process-exit-20-ok\n") ||
        !sh39_qualification_text_field(sh39_json_field(report, "process_exit_contract"), "stderr", "") ||
        sh39_json_integer(report, "platform_bridge_argument_cases") != 34 || sh39_json_integer(report, "platform_bridge_rejection_cases") != 2 || sh39_json_field(report, "platform_bridge_passed") != "true" ||
        sh39_json_integer(report, "branch_layout_cases") != 52 || sh39_json_integer(report, "diagnostic_sink_cases") != 2 || sh39_json_integer(report, "lexer_count_cases") != 6 ||
        sh39_json_field(report, "branch_layout_passed") != "true" ||
        sh39_json_field(sh39_json_field(report, "branch_layout_contract"), "complete") != "true" ||
        sh39_json_integer(sh39_json_field(report, "branch_layout_contract"), "exit_code") != 0 ||
        !sh39_qualification_text_field(sh39_json_field(report, "branch_layout_contract"), "stdout", "native-branch-layout-52-diagnostic-sink-2-lexer-count-6-ok\n") ||
        !sh39_qualification_text_field(sh39_json_field(report, "branch_layout_contract"), "stderr", "") ||
        sh39_json_integer(report, "latency_stream_cases") != 31 || sh39_json_field(report, "latency_stream_passed") != "true" ||
        sh39_json_field(sh39_json_field(report, "latency_stream_contract"), "complete") != "true" ||
        sh39_json_integer(sh39_json_field(report, "latency_stream_contract"), "exit_code") != 0 ||
        !sh39_qualification_text_field(sh39_json_field(report, "latency_stream_contract"), "stdout", "latency-and-stream-contracts-31-ok\n") ||
        !sh39_qualification_text_field(sh39_json_field(report, "latency_stream_contract"), "stderr", "") ||
        sh39_json_integer(report, "retained_memory_cases") != 31 || sh39_json_field(report, "retained_memory_passed") != "true" ||
        sh39_json_field(sh39_json_field(report, "retained_memory_contract"), "complete") != "true" ||
        sh39_json_integer(sh39_json_field(report, "retained_memory_contract"), "exit_code") != 0 ||
        !sh39_qualification_text_field(sh39_json_field(report, "retained_memory_contract"), "stdout", "retained-harness-memory-contracts-31-ok\n") ||
        !sh39_qualification_text_field(sh39_json_field(report, "retained_memory_contract"), "stderr", "") ||
        sh39_json_field(report, "parallel_diagnostics_passed") != "true" ||
        sh39_json_integer(report, "compiler_observation_cases") != 36 || sh39_json_field(report, "compiler_observation_passed") != "true" ||
        sh39_json_field(report, "network_evidence_contracts_passed") != "true" || sh39_json_integer(report, "library_protocol_groups") != 4 || sh39_json_field(report, "library_protocol_passed") != "true" ||
        sh39_json_field(report, "programs38_inventory_passed") != "true" ||
        sh39_json_integer(report, "frame_slot_cases") != 192 || sh39_json_field(report, "frame_slot_passed") != "true" ||
        sh39_json_field(report, "console_runtime_limits_passed") != "true" || sh39_json_field(report, "canonical_discovery_passed") != "true" ||
        sh39_json_integer(report, "scalar_forward_cases") != 48 || sh39_json_field(report, "scalar_forward_passed") != "true" ||
        sh39_json_field(sh39_json_field(report, "syntax_diagnostics"), "passed") != "true" || sh39_json_integer(sh39_json_field(report, "syntax_diagnostics"), "required_observations") != 2 ||
        sh39_json_integer(sh39_json_field(report, "parallel_diagnostics"), "required_observations") != 3 ||
        sh39_json_field(sh39_json_field(report, "parallel_diagnostics"), "passed") != "true" ||
        sh39_json_field(report, "compiler_unchanged") != "true" { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; text cases = sh39_json_field(report, "cases"); usize count = 0;
    while !state.failed {
        text row = sh39_scripting_next(cases, state); if row == "" { break; }
        if count >= 8 || !sh39_qualification_text_field(row, "name", sh39_compiler_case_name(count)) || sh39_json_field(row, "passed") != "true" { return false; }
        if (count == 3 || count == 7) && sh39_json_field(row, "long_path_objects") != "true" { return false; }
        count = count + 1;
    }
    return !state.failed && count == 8;
}
