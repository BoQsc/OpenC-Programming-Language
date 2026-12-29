import system.memory;
import system.text;

unsafe bool sh39_contract38_utility_ids() {
    Sh39ReferenceGateNames identities = sh39_gate_names_create(); bool valid = true; usize index = 0;
    text[3] operations = {"parse", "format", "vectors"};
    while valid && index < 18 {
        text mode = "native"; if index >= 9 { mode = "script"; }
        usize operation = index / 3 % 3; usize batch = index % 3; if operation != 2 { batch = batch * 4; }
        DBuffer descriptor = d_buffer_create(1024); d_put(descriptor, "{\"name\":\"unit\",\"program\":\"numeric\",\"operation\":");
        cli_json_text(descriptor, operations[operation]); d_put(descriptor, ",\"batch\":"); d_put_usize(descriptor, batch); d_put_byte(descriptor, 125);
        DBuffer identity = d_buffer_create(1024); DBuffer name = d_buffer_create(1024); DBuffer expected = d_buffer_create(1024);
        d_put(expected, mode); d_put_byte(expected, 58); d_put(expected, operations[operation]); d_put_byte(expected, 58); d_put_usize(expected, batch);
        valid = descriptor.ok && sh39_library_row_labels("sh38-utilities", d_buffer_text(descriptor), mode, identity, name) &&
            sh39_library_same(identity, expected) && d_buffer_text(name) == operations[operation] &&
            sh39_gate_name_find(identities, d_buffer_text(identity)) == identities.records.length && sh39_gate_name_add(identities, d_buffer_text(identity));
        d_buffer_destroy(descriptor); d_buffer_destroy(identity); d_buffer_destroy(name); d_buffer_destroy(expected); index = index + 1;
    }
    DBuffer invalid_id = d_buffer_create(1024); DBuffer invalid_name = d_buffer_create(1024);
    valid = valid && identities.records.length == 18 && !sh39_library_row_labels("sh38-utilities", "{\"name\":\"unit\",\"program\":\"numeric\",\"operation\":\"parse\"}", "native", invalid_id, invalid_name);
    d_buffer_destroy(invalid_id); d_buffer_destroy(invalid_name); sh39_gate_names_destroy(identities); return valid;
}

unsafe bool sh39_contract38_failed_binary(ref Sh39ReferenceGate gate) {
    DBuffer report = d_buffer_create(1048576); text directory = sh39_reference_path(gate.output, "failed-binary-producer");
    bool succeeded = sh39_library_gate(sh39_reference_path(gate.output, "not-a-compiler.exe"), gate.root, directory, "sh38-binary", "", report);
    DBuffer retained = sh39_gate_read(sh39_reference_path(directory, "report.json"), 1048576);
    bool valid = !succeeded && report.ok && sh39_library_same(report, retained) && sh39_json_valid(d_buffer_text(report)) &&
        sh39_json_field(d_buffer_text(report), "status") == "\"FAIL\"" && sh39_json_field(d_buffer_text(report), "partial") == "true" &&
        sh39_json_field(d_buffer_text(report), "coverage") == "[]" && sh39_json_field(d_buffer_text(report), "cases") == "[]" &&
        sh39_json_integer(d_buffer_text(report), "observations") == 0;
    d_buffer_destroy(report); d_buffer_destroy(retained); return valid;
}

unsafe void sh39_contract38_evidence(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson contract) {
    bool utilities = sh39_library_protocol_contract(gate.root, "sh38-utilities");
    bool binary = sh39_library_protocol_contract(gate.root, "sh38-binary");
    bool documents = sh39_library_protocol_contract(gate.root, "sh38-documents");
    bool data = sh39_library_protocol_contract(gate.root, "sh38-data");
    bool identities = sh39_contract38_utility_ids();
    bool observations = sh39_compiler_observation_contract();
    bool artifacts = sh39_contract38_artifact_binding(gate.output);
    bool bindings = sh39_contract38_runtime_bindings(gate.output);
    bool programs = sh39_programs38_inventory_contract();
    bool metrics = sh39_network_metrics_contract(gate.root);
    bool profile = sh39_network_selected_contract(gate.root, gate.output);
    bool driver = sh39_contract38_driver_binding(gate.root, gate.output);
    bool wide = sh39_contract38_wide_vectors();
    bool contract_valid = contract.ok;
    sh39_contract38_case(gate, "test_utility_batch_identities_are_unique", identities && utilities);
    sh39_contract38_case(gate, "test_failed_or_missing_provider_cannot_synthesize_passing_rows", sh39_contract38_missing_provider(gate));
    sh39_contract38_case(gate, "test_exact_guarded_compiler_command_is_hash_bound", observations && artifacts);
    sh39_contract38_case(gate, "test_partial_overbudget_unguarded_and_changed_commands_fail", observations);
    sh39_contract38_case(gate, "test_network_requires_all_eight_fresh_compiler_observations", sh39_contract38_eight_compilers(gate.output));
    sh39_contract38_case(gate, "test_real_compiler_helper_emits_bound_measurement_and_exact_guards", sh39_contract38_real_compiler(gate));
    sh39_contract38_case(gate, "test_every_native_binary_and_document_build_is_mandatory", binary && documents && artifacts);
    sh39_contract38_case(gate, "test_binary_default_producer_emits_complete_consumer_protocol", binary);
    sh39_contract38_case(gate, "test_binary_diagnostic_producer_reports_honest_partial_subsets", binary);
    sh39_contract38_case(gate, "test_binary_summary_rejects_missing_duplicate_failed_or_unexpected_rows", binary);
    sh39_contract38_case(gate, "test_binary_failed_producer_never_advertises_full_coverage", sh39_contract38_failed_binary(gate));
    sh39_contract38_case(gate, "test_filesystem_requires_both_exact_case_and_guarded_build_inventories", sh39_contract38_files_inventory());
    sh39_contract38_case(gate, "test_utilities_require_complete_bound_wide_copy_evidence", utilities && wide && artifacts);
    sh39_contract38_case(gate, "test_utility_multiple_batches_use_real_producer_ids_without_weakening_uniqueness", utilities && identities);
    sh39_contract38_case(gate, "test_wide_copy_abi_requires_known_vectors_and_actual_compact_bytes", wide);
    sh39_contract38_case(gate, "test_wrong_identity_partial_empty_or_missing_coverage_fails", contract_valid && binary && documents && data && utilities);
    sh39_contract38_case(gate, "test_failed_or_duplicate_cases_fail_even_with_pass_header", binary && documents && data && utilities);
    sh39_contract38_case(gate, "test_data_allocator_probe_is_fail_closed_and_frozen", data && bindings);
    sh39_contract38_case(gate, "test_data_cache_evidence_rejects_missing_stale_subset_or_unguarded_observations", data && bindings && observations);
    sh39_contract38_case(gate, "test_gate_bindings_reject_profile_and_runtime_source_changes", bindings);
    sh39_contract38_case(gate, "test_program_report_must_include_all_seven_and_mode", programs);
    sh39_contract38_case(gate, "test_repeated_program_usage_scenarios_keep_actual_program_scoped_ids", programs);
    sh39_contract38_case(gate, "test_unfrozen_network_profile_is_not_qualification", profile && driver);
    sh39_contract38_case(gate, "test_network_metrics_and_independent_driver_are_bound", metrics && driver);
    sh39_contract38_case(gate, "test_ci_machine_resolution_keeps_committed_budgets_and_driver", profile && driver && sh39_ci_profile_contracts());
}

unsafe bool sh39_contract38_authority_inventory(ref Sh39ReferenceGate gate) {
    DBuffer source = sh39_gate_read(sh39_reference_path(gate.root, "tests/test_sh38_contract.py"), 131072);
    NativeCursor cursor = NativeCursor{value = 0}; Sh39ReferenceGateNames names = sh39_gate_names_create(); bool valid = source.ok; usize count = 0;
    while cursor.value < source.length {
        TextSpan span = native_next_line(d_buffer_text(source), cursor); text line = text.from_utf8(source.data + span.start, span.length);
        if !starts_with_ascii(line, 0, "    def test_") { continue; }
        usize end = 8; while end < text.byte_length(line) && byte_at_or_zero(line, end) != 40 { end = end + 1; }
        text name = text.from_utf8(source.data + span.start + 8, end - 8); text id = text.concat("contract38:", name);
        valid = valid && end < text.byte_length(line) && sh39_gate_name_find(names, name) == names.records.length &&
            sh39_gate_name_add(names, name) && sh39_gate_name_find(gate.ids, id) < gate.ids.records.length;
        sh28_platform_release_text(id); count = count + 1;
    }
    valid = valid && count == 64 && names.records.length == 64 && gate.cases == 141;
    d_buffer_destroy(source); sh39_gate_names_destroy(names); return valid;
}

usize sh39_contract38_required_cases() { return 141; }

unsafe bool sh39_contract38_report_names(text root, text relative, text prefix, ref Sh39ReferenceGateNames identities, usize required) {
    DBuffer source = sh39_gate_read(sh39_reference_path(root, relative), 131072); NativeCursor cursor = NativeCursor{value = 0};
    Sh39ReferenceGateNames declared = sh39_gate_names_create(); bool valid = source.ok; usize count = 0;
    while cursor.value < source.length {
        TextSpan span = native_next_line(d_buffer_text(source), cursor); text line = text.from_utf8(source.data + span.start, span.length);
        if !starts_with_ascii(line, 0, "    def test_") { continue; }
        usize end = 8; while end < text.byte_length(line) && byte_at_or_zero(line, end) != 40 { end = end + 1; }
        text name = text.from_utf8(source.data + span.start + 8, end - 8); text id = text.concat(prefix, name);
        valid = valid && end < text.byte_length(line) && sh39_gate_name_find(declared, name) == declared.records.length &&
            sh39_gate_name_add(declared, name) && sh39_gate_name_find(identities, id) < identities.records.length;
        sh28_platform_release_text(id); count = count + 1;
    }
    valid = valid && count == required && declared.records.length == required;
    d_buffer_destroy(source); sh39_gate_names_destroy(declared); return valid;
}

unsafe bool sh39_contract38_report_inventory(text compiler, text root, text directory, text report) {
    Sh39ReferenceJson document = sh39_jcreate(report); usize rows = sh39_jfield(document, 0, "rows"); usize index = 0;
    Sh39ReferenceGateNames identities = sh39_gate_names_create(); usize retained = 0; usize guards = 0; usize compilers = 0; bool valid = document.ok;
    while valid && index < sh39_jcount(document, rows) {
        usize row = sh39_jat(document, rows, index); text id = sh39_jget(document, row, "id");
        if sh39_jget(document, row, "kind") == "retained-case" {
            valid = id != "" && sh39_gate_name_find(identities, id) == identities.records.length && sh39_gate_name_add(identities, id); retained = retained + 1;
        }
        usize receipt = sh39_jfield(document, row, "compiler_receipt");
        if receipt < document.nodes.length {
            valid = valid && id == "contract-real-compiler-proof" && sh39_library_build_evidence(sh39_jraw(document, receipt), compiler, sh39_reference_path(directory, "real-compiler-receipt"), false); compilers = compilers + 1;
        }
        usize observation = sh39_jfield(document, row, "guard_observation");
        if observation < document.nodes.length {
            text measured = sh39_jraw(document, observation);
            valid = valid && starts_with_ascii(id, 0, "memory-guard-capture:") && sh39_json_field(measured, "launched") == "true" &&
                sh39_json_field(measured, "supervision_complete") == "true" && sh39_json_field(measured, "guarded_before_execution") == "true" &&
                sh39_json_field(measured, "timed_out") == "false" && sh39_json_field(measured, "memory_limit_exceeded") == "false" && sh39_json_field(measured, "output_limit_exceeded") == "false" &&
                sh39_json_field(measured, "root_only_process_limit") == "false" && sh39_json_integer(measured, "exit_code") == 0 &&
                sh39_json_integer(measured, "private_limit_bytes") == 268435456 && sh39_json_integer(measured, "job_private_limit_bytes") == 268435456 &&
                sh39_json_integer(measured, "working_set_limit_bytes") == 67108864 && sh39_json_integer(measured, "sample_interval_ms") == 5 &&
                sh39_json_integer(measured, "sampled_peak_private_bytes") <= 268435456 && sh39_json_integer(measured, "peak_job_private_bytes") <= 268435456 &&
                sh39_json_integer(measured, "peak_working_set_bytes") <= 67108864 && sh39_json_field(measured, "stdout_hex") != "\"\"";
            guards = guards + 1;
        }
        index = index + 1;
    }
    valid = valid && retained == 141 && guards == 2 && compilers == 1 &&
        sh39_contract38_report_names(root, "tests/test_sh38_contract.py", "contract38:", identities, 64) &&
        sh39_contract38_report_names(root, "tests/sh28_core_differential/test_diagnostic_evidence.py", "diagnostic-evidence:", identities, 47) &&
        sh39_contract38_report_names(root, "docs/sh38/test_harness_memory.py", "harness-memory:", identities, 30);
    sh39_gate_names_destroy(identities); sh39_jdestroy(document); return valid;
}
