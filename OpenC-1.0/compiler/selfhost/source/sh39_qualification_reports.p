import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

text sh39_audit_check_name(bool com, usize index) {
    if com {
        if index == 0 { return "com_module_registered"; }
        if index == 1 { return "winrt_module_registered"; }
        if index == 2 { return "projection_project_build_a"; }
        if index == 3 { return "projection_project_build_b"; }
        if index == 4 { return "deterministic_native_image"; }
        if index == 5 { return "native_execution"; }
        if index == 6 { return "pe32_plus_amd64"; }
        if index == 7 { return "kernel32_only_static_imports"; }
        if index == 8 { return "forbidden_crt_absent"; }
        if index == 9 { return "unwind_information"; }
        if index == 10 { return "guid_layout_contract"; }
        if index == 11 { return "hresult_conversion"; }
        if index == 12 { return "com_apartment_lifetime"; }
        if index == 13 { return "iunknown_vtable_calls"; }
        if index == 14 { return "query_interface_executed"; }
        if index == 15 { return "reference_counting_executed"; }
        if index == 16 { return "utf8_to_hstring_executed"; }
        if index == 17 { return "activation_factory_executed"; }
        if index == 18 { return "runtime_instance_activation_executed"; }
        if index == 19 { return "iinspectable_iid_projected"; }
        if index == 20 { return "runtime_class_name_executed"; }
        if index == 21 { return "trust_level_executed"; }
        if index == 22 { return "iinspectable_vtable_order"; }
        if index == 23 { return "secure_system32_loader"; }
        if index == 24 { return "documented_ole32_boundary"; }
        if index == 25 { return "documented_combase_boundary"; }
        if index == 26 { return "com_projection_manifest"; }
        if index == 27 { return "winrt_projection_manifest"; }
        if index == 28 { return "raw_winmd_interface_backing"; }
        if index == 29 { return "core_language_independent"; }
        if index == 30 { return "optional_dynamic_dependencies"; }
        if index == 31 { return "no_direct_syscalls"; }
        if index == 32 { return "no_external_build_tools"; }
        return "";
    }
    if index == 0 { return "coff_amd64_five_sections"; }
    if index == 1 { return "coff_symbol_table"; }
    if index == 2 { return "coff_rel32_relocations"; }
    if index == 3 { return "coff_unwind_relocations"; }
    if index == 4 { return "coff_c_abi_exports"; }
    if index == 5 { return "coff_kernel32_undefined_symbols"; }
    if index == 6 { return "static_archive_format"; }
    if index == 7 { return "static_archive_object_member"; }
    if index == 8 { return "import_archive_format"; }
    if index == 9 { return "short_import_object"; }
    if index == 10 { return "import_library_c_abi_symbols"; }
    if index == 11 { return "dll_pe32_plus_amd64"; }
    if index == 12 { return "dll_image_characteristic"; }
    if index == 13 { return "dll_export_directory"; }
    if index == 14 { return "dll_named_exports"; }
    if index == 15 { return "dll_resource_directory"; }
    if index == 16 { return "dll_manifest_and_resource_payload"; }
    if index == 17 { return "dll_unwind_directory"; }
    if index == 18 { return "dll_crt_free"; }
    if index == 19 { return "gui_subsystem"; }
    if index == 20 { return "gui_manifest_and_resource"; }
    if index == 21 { return "console_subsystem"; }
    if index == 22 { return "console_crt_free"; }
    if index == 23 { return "coff_object_generated"; }
    if index == 24 { return "static_library_generated"; }
    if index == 25 { return "import_library_generated"; }
    if index == 26 { return "dll_generated"; }
    if index == 27 { return "gui_executable_generated"; }
    if index == 28 { return "console_executable_generated"; }
    if index == 29 { return "coff_deterministic"; }
    if index == 30 { return "static_library_deterministic"; }
    if index == 31 { return "import_library_deterministic"; }
    if index == 32 { return "dll_deterministic"; }
    if index == 33 { return "gui_executable_deterministic"; }
    if index == 34 { return "console_executable_deterministic"; }
    if index == 35 { return "load_time_probe_generated"; }
    if index == 36 { return "load_time_dll_import_call"; }
    if index == 37 { return "secure_runtime_dll_call"; }
    if index == 38 { return "secure_loader_source_contract"; }
    if index == 39 { return "no_external_build_tools"; }
    return "";
}

unsafe bool sh39_audit_report_valid(text source, bool com) {
    usize expected = 40;
    text schema = "\"openc.native_pe_coff_audit.v1\"";
    if com { expected = 33; schema = "\"openc.com_winrt_audit.v1\""; }
    if !sh39_json_valid(source) || sh39_json_field(source, "schema") != schema ||
        sh39_json_field(source, "status") != "\"PASS\"" ||
        sh39_json_integer(source, "checks_passed") != expected ||
        sh39_json_integer(source, "checks_total") != expected { return false; }
    text checks = sh39_json_field(source, "checks");
    usize index = 0;
    while index < expected {
        if sh39_json_field(checks, sh39_audit_check_name(com, index)) != "true" { return false; }
        index = index + 1;
    }
    return sh39_audit_check_name(com, index) == "";
}

unsafe bool sh39_conformance_report_valid(text source) {
    if !sh39_json_valid(source) || sh39_json_field(source, "schema") != "\"openc.conformance_result.v2\"" ||
        sh39_json_field(source, "evidence_state") != "\"EXECUTED_NATIVE\"" || sh39_json_integer(source, "total") != 278 ||
        sh39_json_integer(source, "passed") != 278 || sh39_json_integer(source, "failed") != 0 ||
        sh39_json_integer(source, "infrastructure_failures") != 0 { return false; }
    text rows = sh39_json_field(source, "results");
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(rows, state, 91) { return false; }
    usize count = 0;
    DBuffer seen = d_buffer_create(1048576);
    bool passed = true;
    project_json_skip_space(rows, state);
    while passed && byte_at_or_zero(rows, state.cursor) != 93 {
        usize start = state.cursor;
        if !sh39_json_value(rows, state, 1) { passed = false; break; }
        text row = project_slice(rows, start, state.cursor - start);
        text fixture = sh39_json_field(row, "fixture");
        DBuffer marker = d_buffer_create(text.byte_length(fixture) + 3);
        d_put(marker, "\n"); d_put(marker, fixture); d_put(marker, "\n");
        passed = fixture != "" && fixture != "\"\"" &&
            sh39_json_field(row, "passed") == "true" &&
            !native_contains(d_buffer_text(seen), d_buffer_text(marker));
        d_put(seen, d_buffer_text(marker));
        passed = passed && seen.ok;
        d_buffer_destroy(marker);
        count = count + 1;
        project_json_skip_space(rows, state);
        if byte_at_or_zero(rows, state.cursor) == 93 { break; }
        if !project_json_take(rows, state, 44) { passed = false; }
        project_json_skip_space(rows, state);
    }
    if !project_json_take(rows, state, 93) { passed = false; }
    project_json_skip_space(rows, state);
    d_buffer_destroy(seen);
    return passed && count == 278 && !state.failed && state.cursor == text.byte_length(rows);
}

unsafe bool sh39_qualification_text_field(text source, text field, text expected) {
    DBuffer quoted = d_buffer_create(text.byte_length(expected) * 2 + 3);
    cli_json_text(quoted, expected);
    bool passed = quoted.ok && sh39_json_field(source, field) == d_buffer_text(quoted);
    d_buffer_destroy(quoted); return passed;
}

unsafe bool sh39_conformance_bindings(text root, text source) {
    text manifest;
    status manifest_read = file.read_text(sh39_workflow_join(root, "conformance/fixtures/MANIFEST.json"), out manifest);
    if !manifest_read.ok { return false; }
    scope sh28_platform_release_text(manifest);
    text plan;
    status plan_read = file.read_text(sh39_workflow_join(root, "conformance/fixtures/NATIVE_PLAN.tsv"), out plan);
    if !plan_read.ok { return false; }
    scope sh28_platform_release_text(plan);
    if !sh39_json_valid(manifest) || sh39_json_integer(manifest, "fixture_count") != 278 { return false; }
    text fixtures = sh39_json_field(manifest, "fixtures");
    text rows = sh39_json_field(source, "results");
    JsonState fixture_state = JsonState{cursor = 0, failed = false};
    JsonState row_state = JsonState{cursor = 0, failed = false};
    NativeCursor plan_cursor = NativeCursor{value = 0};
    TextSpan header = native_next_line(plan, plan_cursor);
    if !span_equals_ascii(plan, header.start, header.length, "openc.native_conformance_plan.v1\t1\t278") { return false; }
    usize count = 0;
    while plan_cursor.value < text.byte_length(plan) {
        TextSpan line_span = native_next_line(plan, plan_cursor);
        if line_span.length == 0 { continue; }
        text line = project_slice(plan, line_span.start, line_span.length);
        NativeCursor fields = NativeCursor{value = 0};
        TextSpan identity = native_next_field(line, fields);
        TextSpan kind = native_next_field(line, fields);
        TextSpan expected = native_next_field(line, fields);
        TextSpan rule = native_next_field(line, fields);
        text fixture = sh39_scripting_next(fixtures, fixture_state);
        text row = sh39_scripting_next(rows, row_state);
        text name = project_slice(line, identity.start, identity.length);
        text kind_value = project_slice(line, kind.start, kind.length);
        bool kind_matches = sh39_qualification_text_field(fixture, "kind", kind_value);
        if kind_value == "record" { kind_matches = sh39_qualification_text_field(fixture, "kind", "records"); }
        if kind_value == "runtime" && sh39_qualification_text_field(fixture, "kind", "invalid") {
            text metadata;
            status metadata_read = file.read_text(sh39_workflow_join(root, text.concat(text.concat("conformance/fixtures/", name), "/fixture.json")), out metadata);
            if !metadata_read.ok { return false; }
            text fixture_expected = sh39_json_field(metadata, "expected");
            kind_matches = sh39_json_valid(metadata) && sh39_qualification_text_field(metadata, "id", name) &&
                sh39_qualification_text_field(fixture_expected, "fixture_kind", "runtime") &&
                sh39_qualification_text_field(sh39_json_field(fixture_expected, "expected"), "result", project_slice(line, expected.start, expected.length));
            sh28_platform_release_text(metadata);
        }
        if fixture == "" || row == "" ||
            !sh39_qualification_text_field(fixture, "id", name) ||
            !kind_matches ||
            !sh39_qualification_text_field(row, "fixture", name) ||
            !sh39_qualification_text_field(row, "fixture_kind", kind_value) ||
            !sh39_qualification_text_field(row, "expected", project_slice(line, expected.start, expected.length)) ||
            !sh39_qualification_text_field(row, "expected_rule", project_slice(line, rule.start, rule.length)) { return false; }
        count = count + 1;
    }
    return count == 278 && !fixture_state.failed && !row_state.failed &&
        sh39_scripting_next(fixtures, fixture_state) == "" && sh39_scripting_next(rows, row_state) == "";
}

unsafe bool sh39_retention_capture_valid(text source, usize frequency) {
    usize ticks = sh39_json_integer(source, "elapsed_ticks");
    return sh39_json_field(source, "launched") == "true" && sh39_json_field(source, "supervision_complete") == "true" &&
        sh39_json_field(source, "guarded_before_execution") == "true" && sh39_json_field(source, "timed_out") == "false" &&
        sh39_json_field(source, "memory_limit_exceeded") == "false" && sh39_json_field(source, "output_limit_exceeded") == "false" &&
        sh39_json_field(source, "exit_code") == "0" && ticks != 0 && ticks != ~cast(usize, 0) && frequency != 0 && frequency != ~cast(usize, 0) &&
        sh39_json_integer(source, "ticks_per_second") == frequency &&
        sh39_json_integer(source, "sample_interval_ms") == 10 &&
        sh39_json_integer(source, "job_private_limit_bytes") == 536870912 && sh39_json_field(source, "root_only_process_limit") == "false" &&
        sh39_json_field(source, "private_limit_enforcement") == "\"hard-inherited-process-before-resume\"" &&
        sh39_json_field(source, "job_limit_enforcement") == "\"hard-job-before-resume\"" &&
        sh39_json_integer(source, "private_limit_bytes") == 536870912 && sh39_json_integer(source, "working_set_limit_bytes") == 536870912 &&
        sh39_json_integer(source, "sampled_peak_private_bytes") <= 536870912 && sh39_json_integer(source, "peak_job_private_bytes") <= 536870912 &&
        sh39_json_integer(source, "peak_working_set_bytes") <= 536870912;
}

unsafe bool sh39_retention_execution_valid(text source, usize frequency, bool runtime) {
    text measurement = sh39_json_field(source, "measurement"); text stdout = sh39_json_field(measurement, "stdout_hex");
    bool output = stdout == "\"\"";
    if runtime { output = stdout == "\"534832375f52554e54494d455f4f4b\"" || stdout == "\"534832375f52554e54494d455f4f4b0a\"" || stdout == "\"534832375f52554e54494d455f4f4b0d0a\""; }
    return sh39_retention_capture_valid(measurement, frequency) && sh39_json_field(source, "passed") == "true" &&
        sh39_json_field(source, "executable_unchanged") == "true" && sh39_json_field(source, "payload_matches") == "true" &&
        sh39_json_field(source, "execution_pending") == "false" && sh39_json_field(measurement, "stderr_hex") == "\"\"" && output;
}

unsafe bool sh39_retention_compile_valid(text source, usize frequency) {
    text digest = sh39_json_field(source, "output_sha256");
    return sh39_json_field(source, "compile_passed") == "true" && sh39_json_field(source, "execution_pending") == "true" &&
        sh39_retention_capture_valid(sh39_json_field(source, "measurement"), frequency) && text.byte_length(digest) == 66 &&
        byte_at_or_zero(digest, 0) == 34 && byte_at_or_zero(digest, 65) == 34 && sh39_digest_valid(project_slice(digest, 1, 64));
}

unsafe bool sh39_retention_report_valid(text source) {
    bool advisory = sh39_library_field(source, "schema") == "openc.sh39.native_retention.v2";
    if advisory && (sh39_library_field(source, "assessment_policy") != sh39_assessment_schema() || sh39_library_raw(source, "missing_evidence_advisory") != "false" || sh39_library_raw(source, "absolute_resource_limits_advisory") != "false") { return false; }
    if !sh39_json_valid(source) || (!advisory && sh39_json_field(source, "schema") != "\"openc.sh39.native_retention.v1\"") ||
        sh39_json_field(source, "status") != "\"PASS\"" || sh39_json_field(source, "partial") != "false" ||
        sh39_json_field(source, "historical_measurements_reused") != "false" || sh39_json_field(source, "source_and_compiler_unchanged") != "true" ||
        sh39_json_integer(source, "effective_private_limit_bytes") != 536870912 || sh39_json_integer(source, "effective_working_set_limit_bytes") != 536870912 ||
        sh39_json_integer(source, "original_private_limit_bytes") != 536870912 || sh39_json_integer(source, "original_working_set_limit_bytes") != 536870912 ||
        sh39_json_integer(source, "required_workloads") != 5 || sh39_json_integer(source, "completed_workloads") != 5 ||
        sh39_json_integer(source, "passed_workloads") != 5 || sh39_json_integer(source, "pairs_per_workload") != 31 ||
        !sh39_qualification_text_field(source, "baseline_sha256", sh39_retention_baseline_digest()) { return false; }
    JsonState workloads = JsonState{cursor = 0, failed = false}; text rows = sh39_json_field(source, "workloads"); usize index = 0; usize warnings = 0;
    while index < 5 {
        text row = sh39_scripting_next(rows, workloads);
        usize frequency = sh39_json_integer(row, "ticks_per_second");
        if !sh39_qualification_text_field(row, "name", sh39_retention_name(index)) || sh39_json_field(row, "status") != "\"PASS\"" ||
            sh39_json_field(row, "golden_inputs_match") != "true" || sh39_json_field(row, "inputs_unchanged") != "true" ||
            sh39_json_integer(row, "required_pairs") != 31 || sh39_json_integer(row, "completed_pairs") != 31 || sh39_json_integer(row, "passed_pairs") != 31 ||
            frequency == 0 || frequency == ~cast(usize, 0) || sh39_json_field(row, "maximum_ratio") != "1.05" ||
            sh39_json_field(row, "noise_floor_waiver") != "false" { return false; }
        usize baseline_median = sh39_json_integer(row, "baseline_median_ticks"); usize candidate_median = sh39_json_integer(row, "candidate_median_ticks");
        bool threshold = sh39_retention_ratio(baseline_median, candidate_median);
        if baseline_median == 0 || candidate_median == 0 || baseline_median == ~cast(usize, 0) || candidate_median == ~cast(usize, 0) || !sh39_assessment_accept(true, threshold, advisory) { return false; }
        if advisory {
            text expected = "false"; if threshold { expected = "true"; }
            if sh39_library_raw(row, "historical_threshold_met") != expected || sh39_library_field(row, "threshold_severity") != "advisory" { return false; }
            if threshold { if sh39_library_raw(row, "warning") != "null" { return false; } }
            else { if sh39_library_field(row, "warning") != "candidate median exceeds the historical 1.05 baseline ratio" { return false; } warnings = warnings + 1; }
        }
        text pairs = sh39_json_field(row, "pairs"); JsonState sequence = JsonState{cursor = 0, failed = false}; usize pair = 0;
        ptr byte baseline_samples = memory.alloc(248); ptr byte candidate_samples = memory.alloc(248);
        scope memory.free(baseline_samples); scope memory.free(candidate_samples);
        if baseline_samples == null || candidate_samples == null { return false; }
        while pair < 31 {
            text observation = sh39_scripting_next(pairs, sequence);
            text order = "[\"baseline\",\"candidate\"]"; if pair % 2 != 0 { order = "[\"candidate\",\"baseline\"]"; }
            if sh39_json_integer(observation, "pair") != pair + 1 || sh39_json_field(observation, "passed") != "true" ||
                sh39_json_field(observation, "both_compiled_before_either_execution") != "true" ||
                sh39_json_field(observation, "execution_pending") != "false" || sh39_json_field(observation, "order") != order { return false; }
            text baseline_compile = sh39_json_field(observation, "baseline_compile"); text candidate_compile = sh39_json_field(observation, "candidate_compile");
            if !sh39_retention_compile_valid(baseline_compile, frequency) || !sh39_retention_compile_valid(candidate_compile, frequency) ||
                !sh39_retention_execution_valid(sh39_json_field(observation, "baseline_execution"), frequency, index == 4) ||
                !sh39_retention_execution_valid(sh39_json_field(observation, "candidate_execution"), frequency, index == 4) { return false; }
            write_usize(baseline_samples, pair * 8, sh39_json_integer(sh39_json_field(baseline_compile, "measurement"), "elapsed_ticks"));
            write_usize(candidate_samples, pair * 8, sh39_json_integer(sh39_json_field(candidate_compile, "measurement"), "elapsed_ticks"));
            pair = pair + 1;
        }
        if sequence.failed || sh39_scripting_next(pairs, sequence) != "" { return false; }
        if sh39_retention_median(baseline_samples) != sh39_json_integer(row, "baseline_median_ticks") ||
            sh39_retention_median(candidate_samples) != sh39_json_integer(row, "candidate_median_ticks") { return false; }
        index = index + 1;
    }
    return !workloads.failed && sh39_scripting_next(rows, workloads) == "" && (!advisory || (sh39_json_integer(source, "advisory_warning_count") == warnings && sh39_json_integer(source, "historical_threshold_passed_workloads") == 5 - warnings));
}

unsafe bool sh39_qualification_complete_report(text source, text compiler_hash, text freeze_hash) {
    bool revised = sh39_library_field(source, "schema") == "openc.sh39.qualification.v2";
    if revised && (sh39_library_field(source, "assessment_policy") != sh39_assessment_schema() || sh39_library_raw(source, "missing_evidence_advisory") != "false" || sh39_library_raw(source, "absolute_resource_limits_advisory") != "false") { return false; }
    if !sh39_json_valid(source) || (!revised && sh39_json_field(source, "schema") != "\"openc.sh39.qualification.v1\"") ||
        sh39_json_field(source, "status") != "\"PASS\"" || sh39_json_field(source, "partial") != "false" ||
        sh39_json_field(source, "inventory_only") != "false" || sh39_json_field(source, "same_binary_orchestration") != "true" ||
        sh39_json_field(source, "fast_lanes_joined_before_serial") != "true" ||
        sh39_json_integer(source, "required_gate_count") != sh39_required_gate_count() ||
        sh39_json_integer(source, "passed_gates") != sh39_required_gate_count() ||
        sh39_json_integer(source, "unsupported_first_party_ports") != 0 ||
        sh39_json_integer(source, "unverified_first_party_ports") != 0 ||
        !sh39_qualification_text_field(source, "compiler_sha256", compiler_hash) ||
        !sh39_qualification_text_field(source, "controller_sha256", compiler_hash) ||
        !sh39_qualification_text_field(source, "source_freeze_sha256", freeze_hash) { return false; }
    text rows = sh39_json_field(source, "gates");
    text required = sh39_json_field(source, "required_gates");
    JsonState state = JsonState{cursor = 0, failed = false};
    JsonState required_state = JsonState{cursor = 0, failed = false};
    usize index = 0;
    while index < sh39_required_gate_count() {
        text row = sh39_scripting_next(rows, state);
        text name = sh39_qualification_gate_name(index);
        text required_name = sh39_scripting_next(required, required_state);
        DBuffer quoted = d_buffer_create(text.byte_length(name) + 3); cli_json_text(quoted, name);
        bool matches = quoted.ok && required_name == d_buffer_text(quoted);
        d_buffer_destroy(quoted);
        if !matches || !sh39_qualification_text_field(row, "name", name) ||
            sh39_json_field(row, "status") != "\"PASS\"" || sh39_json_field(row, "reused_legacy_row") != "false" ||
            !sh39_qualification_text_field(row, "compiler_sha256", compiler_hash) ||
            !sh39_qualification_text_field(row, "source_fingerprint", freeze_hash) { return false; }
        index = index + 1;
    }
    return !state.failed && !required_state.failed && sh39_scripting_next(rows, state) == "" &&
        sh39_scripting_next(required, required_state) == "";
}
