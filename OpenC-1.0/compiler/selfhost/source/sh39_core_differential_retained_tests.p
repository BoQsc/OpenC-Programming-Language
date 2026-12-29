import system.text;

unsafe ptr Sh39CDNode cd_one(ref Sh39CD context, ptr Sh39CDNode record) {
    ptr Sh39CDNode result = cd_arr(context); cd_add(context, result, record); return result;
}

unsafe bool cd_parity_status(ref Sh39CD context, ptr Sh39CDNode native, ptr Sh39CDNode script, text rule, text expected) {
    return cd_s(cd_diagnostic_comparison(context, native, script, rule), "status") == expected;
}

unsafe void cd_retained_protocol_tests(ref Sh39ReferenceGate gate) {
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    context.catalog = cd_parse(context, cd_read(context, sh39_reference_path(gate.root, "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json")));
    ptr Sh39CDNode native = cd_native_diagnostics(context, "ERROR 0 flow OPENC-SAFE-INIT-001 0 0 90 5\n", "");
    ptr Sh39CDNode script = cd_script_diagnostics(context, "error[SH28-CHECK]: rejected\nerror[OPENC-SAFE-INIT-001] source=0 cell=true byte=90 length=5 line=1 column=91 phase=3\n");
    sh39_cd_test_locate(context, native); sh39_cd_test_locate(context, script);
    ptr Sh39CDNode result = cd_diagnostic_comparison(context, native, script, "OPENC-SAFE-INIT-001");
    cd_retained_case(gate, "test_native_flow_and_vm_original_span_agree", cd_s(result, "status") == "pass" && cd_s(result, "core_rule_identity") == "direct-match");
    native = cd_native_diagnostics(context, "ACCEPTANCE_DETAIL calls arity 0 52 6\nACCEPTANCE_ERROR calls 0 1\n", "");
    script = cd_script_diagnostics(context, "error[SH28-ACCEPTANCE]: category=calls reason=arity source=0 cell=true byte=52 length=6 line=1 column=53\n");
    sh39_cd_test_locate(context, native); sh39_cd_test_locate(context, script); result = cd_diagnostic_comparison(context, native, script, "OPENC-CALL-ARGS-001");
    cd_retained_case(gate, "test_native_acceptance_reason_and_span_without_invented_rule", cd_s(result, "status") == "pass" && !cd_truth(cd_get(result, "native_primary_matches_contract")) && cd_get(cd_at(script, 0), "rule") == null);
    native = cd_native_diagnostics(context, "ACCEPTANCE_DETAIL calls unknown_function 0 52 6\nACCEPTANCE_ERROR calls 0 1\n", ""); sh39_cd_test_locate(context, native);
    text wire = "error[OPENC-NAME-UNKNOWN-001]: unknown function: 'absent' (calls/unknown_function) source=1 byte=52 length=6 line=1 column=53 path=original.p\n";
    script = cd_script_diagnostics(context, wire); sh39_cd_test_locate(context, script);
    cd_retained_case(gate, "test_explicit_public_carrier_matches_the_shared_machine_event", cd_parity_status(context, native, script, "", "pass") &&
        cd_s(cd_at(script, 0), "explicit_carrier") == "calls/unknown_function" && cd_s(cd_at(script, 0), "public_rule") == "OPENC-NAME-UNKNOWN-001" && cd_get(cd_at(script, 0), "rule") == null);
    ptr Sh39CDNode public_records = script;
    script = cd_script_diagnostics(context, "error[OPENC-NAME-UNKNOWN-001]: unknown function: 'absent' source=1 byte=52 length=6 line=1 column=53 path=original.p\n"); sh39_cd_test_locate(context, script);
    cd_retained_case(gate, "test_old_public_rule_without_explicit_carrier_cannot_match_machine_event", cd_s(cd_at(script, 0), "rule") == "OPENC-NAME-UNKNOWN-001" && cd_parity_status(context, native, script, "", "fail"));
    text[2] carriers = {"calls/arity", "locals/unknown_function"}; usize index = 0; bool failed = true;
    while index < 2 {
        wire = cd_join(context, cd_join(context, "error[OPENC-NAME-UNKNOWN-001]: unknown function: 'absent' (", carriers[index]), ") source=1 byte=52 length=6 line=1 column=53 path=original.p\n");
        script = cd_script_diagnostics(context, wire); sh39_cd_test_locate(context, script);
        failed = cd_parity_status(context, native, script, "", "fail") && failed; index = index + 1;
    }
    cd_retained_case(gate, "test_mismatched_explicit_carrier_cannot_pass", failed);
    ptr Sh39CDNode combined = cd_one(context, cd_at(native, 0)); cd_add(context, combined, cd_at(public_records, 0));
    result = cd_diagnostic_comparison(context, combined, public_records, "");
    bool deduplicated = cd_s(result, "status") == "pass" && cd_len(cd_get(result, "native")) == 2 && cd_uint(cd_get(result, "native_duplicate_span_count")) == 1;
    text[4] changed_keys = {"reason", "byte", "length", "source_key"}; text[4] changed_values = {"\"arity\"", "51", "5", "\"other.p\""}; index = 0;
    while index < 4 {
        ptr Sh39CDNode changed = cd_copy(context, cd_at(public_records, 0)); cd_set(context, changed, changed_keys[index], cd_parse(context, changed_values[index]));
        combined = cd_one(context, cd_at(native, 0)); cd_add(context, combined, changed);
        deduplicated = cd_parity_status(context, combined, public_records, "", "fail") && deduplicated; index = index + 1;
    }
    cd_retained_case(gate, "test_public_and_machine_presentations_deduplicate_only_identical_carrier_and_span", deduplicated);
    script = cd_script_diagnostics(context, "error[OPENC-NAME-UNKNOWN-001]: unknown function: '(calls/unknown_function)' source=1 byte=52 length=6 line=1 column=53 path=original.p\n"); sh39_cd_test_locate(context, script);
    cd_retained_case(gate, "test_carrier_in_quoted_name_is_not_protocol_metadata", cd_get(cd_at(script, 0), "rule") != null && cd_parity_status(context, native, script, "", "fail"));
    native = cd_native_diagnostics(context, "ACCEPTANCE_ERROR locals 0 1\n", ""); script = cd_script_diagnostics(context, "error[SH28-ACCEPTANCE]: locals count=1\n");
    result = cd_diagnostic_comparison(context, native, script, "");
    cd_retained_case(gate, "test_count_only_rejection_cannot_prove_required_spans", cd_s(result, "status") == "unproven" && cd_has(cd_get(result, "gaps"), "native:missing-detail-spans:locals") && cd_has(cd_get(result, "gaps"), "script:missing-detail-spans:locals"));
    native = cd_parse(context, "[{\"rule\":\"OPENC-NONCATALOG-PROBE-001\",\"source_key\":\"a.p\",\"byte\":3,\"length\":1,\"line\":1,\"column\":4,\"phase\":\"unknown\"}]"); result = cd_diagnostic_comparison(context, native, native, "");
    cd_retained_case(gate, "test_unknown_wire_rule_phase_is_reported_without_catalog_invention", cd_s(result, "status") == "fail" && cd_has(cd_get(result, "gaps"), "native:unknown-phase:OPENC-NONCATALOG-PROBE-001"));
    ptr Sh39CDNode parser = cd_native_diagnostics(context, "OPENC-PARSE-OBSERVATION 1\r\nERROR OPENC-STATUS-FIELD-001 31 2 1 32\r\n", ""); cd_puts(context, cd_at(parser, 0), "source_key", "original.p");
    native = cd_copy(context, parser); cd_puts(context, cd_at(native, 0), "phase", "unknown"); cd_puts(context, cd_at(native, 0), "phase_basis", "");
    ptr Sh39CDNode mismatch = cd_copy(context, parser); cd_putn(context, cd_at(mismatch, 0), "byte", 30); cd_parser_phase_evidence(context, native, mismatch);
    bool provenance = cd_s(cd_at(native, 0), "phase") == "unknown"; mismatch = cd_copy(context, parser); cd_puts(context, cd_at(mismatch, 0), "source_key", "other.p"); cd_parser_phase_evidence(context, native, mismatch);
    provenance = cd_s(cd_at(native, 0), "phase") == "unknown" && provenance; cd_parser_phase_evidence(context, native, parser);
    script = cd_script_diagnostics(context, "error[SH28-MODULE-SYNTAX]: original.p rule=OPENC-STATUS-FIELD-001 byte=31 length=2 line=1 column=32\n"); cd_puts(context, cd_at(script, 0), "source_key", "original.p");
    bool invented = false; ptr Sh39CDNode rules = cd_get(context.catalog, "rules"); index = 0;
    while index < cd_len(rules) { invented = invented || cd_s(cd_at(rules, index), "rule") == "OPENC-STATUS-FIELD-001"; index = index + 1; }
    cd_retained_case(gate, "test_parser_phase_requires_matching_same_binary_source_rule_and_span", provenance && cd_s(cd_at(native, 0), "phase") == "syntax" && cd_s(cd_at(native, 0), "phase_basis") == "same-binary-parser-observation" && cd_parity_status(context, native, script, "OPENC-STATUS-FIELD-001", "pass") && !invented);
    cd_retained_case(gate, "test_six_field_record_is_not_a_parser_record_without_protocol_header", cd_len(cd_native_diagnostics(context, "ERROR OPENC-STATUS-FIELD-001 31 2 1 32\n", "")) == 0 && cd_len(cd_native_diagnostics(context, "ERROR\n", "")) == 0);
    native = cd_native_diagnostics(context, "ACCEPTANCE_ERROR locals 0 1\nERROR 0 ownership OPENC-OWN-EXIT-001 0 0 51 29\n", "");
    script = cd_script_diagnostics(context, "error[OPENC-OWN-EXIT-001] source=0 byte=51 length=29 phase=4\n"); sh39_cd_test_locate(context, native); sh39_cd_test_locate(context, script);
    cd_retained_case(gate, "test_missing_checker_detail_does_not_pass_due_to_other_flow_errors", cd_parity_status(context, native, script, "", "fail"));
    native = cd_parse(context, "[{\"rule\":\"OPENC-SAFE-INIT-001\",\"source_key\":\"a.p\",\"byte\":3,\"length\":1,\"line\":1,\"column\":4,\"phase\":\"flow\"}]"); script = cd_copy(context, native); cd_puts(context, cd_at(script, 0), "source_key", "b.p");
    cd_retained_case(gate, "test_wrong_source_identity_cannot_pass", cd_parity_status(context, native, script, "", "fail"));
    script = cd_copy(context, native); cd_putb(context, cd_at(script, 0), "generated", true);
    cd_retained_case(gate, "test_generated_position_cannot_stand_in_for_original_source", cd_parity_status(context, native, script, "", "fail"));
    cd_add(context, script, cd_at(native, 0));
    cd_retained_case(gate, "test_extra_generated_error_is_not_silently_discarded", cd_parity_status(context, native, script, "", "fail"));
    native = cd_parse(context, "[{\"category\":\"calls\",\"reason\":\"arity\",\"source_key\":\"a.p\",\"byte\":3,\"length\":1,\"line\":1,\"column\":4}]"); script = cd_copy(context, native); cd_puts(context, cd_at(script, 0), "reason", "argument_type");
    cd_retained_case(gate, "test_changed_reason_cannot_pass", cd_parity_status(context, native, script, "", "fail"));
    script = cd_copy(context, native); cd_add(context, script, cd_at(native, 0)); result = cd_diagnostic_comparison(context, native, script, "");
    cd_retained_case(gate, "test_duplicate_shared_details_remain_visible_without_changing_identity", cd_s(result, "status") == "pass" && cd_uint(cd_get(result, "script_duplicate_span_count")) == 1);
    native = cd_parse(context, "[{\"rule\":\"OPENC-SYNTAX-BRACES-001\",\"source_key\":\"a.p\",\"byte\":3,\"length\":1,\"line\":1,\"column\":4,\"phase\":\"syntax\"}]"); script = cd_copy(context, native);
    ptr Sh39CDNode recovery = cd_copy(context, cd_at(native, 0)); cd_putn(context, recovery, "byte", 8); cd_putn(context, recovery, "length", 0); cd_putn(context, recovery, "column", 9); cd_add(context, native, recovery);
    result = cd_diagnostic_comparison(context, native, script, "OPENC-SYNTAX-BRACES-001");
    cd_retained_case(gate, "test_parser_primary_contract_does_not_require_same_recovery_cascade", cd_s(result, "status") == "pass" && !cd_truth(cd_get(result, "all_unique_records_parity")) && cd_s(result, "comparison_contract") == "primary-parser-identity-and-span");
    cd_puts(context, cd_at(script, 0), "rule", "OPENC-SYNTAX-SEMICOLON-001");
    cd_retained_case(gate, "test_different_primary_parser_rule_cannot_pass", cd_parity_status(context, native, script, "", "fail"));
    native = cd_native_diagnostics(context, "ACCEPTANCE_DETAIL flow OPENC-STMT-UNREACHABLE-001 0 31 14\nACCEPTANCE_ERROR functions 0 1\n", "");
    script = cd_script_diagnostics(context, "error[SH28-ACCEPTANCE]: functions count=1\nerror[SH28-ACCEPTANCE]: category=flow reason=OPENC-STMT-UNREACHABLE-001 source=1 byte=31 length=14 line=1 column=32\n");
    sh39_cd_test_locate(context, native); sh39_cd_test_locate(context, script); result = cd_diagnostic_comparison(context, native, script, "OPENC-STMT-UNREACHABLE-001");
    bool reachable = cd_s(result, "status") == "pass" && cd_s(cd_at(script, 1), "reason") == "OPENC-STMT-UNREACHABLE-001" && cd_get(cd_at(script, 1), "rule") == null && !cd_truth(cd_get(result, "script_primary_matches_contract"));
    cd_puts(context, cd_at(script, 1), "reason", "OPENC-STMT-OTHER-001");
    cd_retained_case(gate, "test_hyphenated_reason_is_preserved_and_reachability_counts_under_functions", reachable && cd_parity_status(context, native, script, "", "fail"));
    sh39_gate_assert(gate, "diagnostic-protocol-retained-arena-valid", context.ok); cd_destroy(reinterpret(ptr byte, &context));
}

unsafe void cd_retained_cycle_tests(ref Sh39ReferenceGate gate) {
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    ptr Sh39CDNode native = cd_parse(context, "[{\"rule\":\"OPENC-MODULE-CYCLE-001\",\"phase\":\"name\",\"source_key\":\"a.p\",\"byte\":0,\"length\":40,\"line\":1,\"column\":1},{\"rule\":\"OPENC-MODULE-CYCLE-001\",\"phase\":\"name\",\"source_key\":\"b.p\",\"byte\":0,\"length\":36,\"line\":1,\"column\":1}]");
    ptr Sh39CDNode generated = cd_copy(context, cd_at(native, 0)); cd_puts(context, generated, "source_key", "adapter.p"); cd_putn(context, generated, "length", 18);
    ptr Sh39CDNode script = cd_one(context, generated); cd_add(context, script, cd_at(native, 0)); cd_add(context, script, cd_at(native, 1));
    bool exact = cd_parity_status(context, native, script, "OPENC-MODULE-CYCLE-001", "fail") && cd_parity_status(context, script, script, "OPENC-MODULE-CYCLE-001", "pass");
    ptr Sh39CDNode changed = cd_copy(context, script); cd_putn(context, cd_at(changed, 1), "length", 39);
    cd_retained_case(gate, "test_adapter_cycle_diagnostic_requires_matching_native_evidence", exact && cd_parity_status(context, script, changed, "OPENC-MODULE-CYCLE-001", "fail"));
    text adapter = cd_path(context, gate.output, "cycle-test/script.p"); text content = "import system.io;\n";
    bool written = sh39_gate_write(adapter, content); native = cd_one(context, cd_at(native, 0)); generated = cd_copy(context, cd_at(native, 0));
    cd_puts(context, generated, "source_key", adapter); cd_putn(context, generated, "length", text.byte_length(content));
    script = cd_one(context, generated); cd_add(context, script, cd_at(native, 0));
    ptr Sh39CDNode result = cd_cycle_comparison(context, native, native, script, adapter, content, "OPENC-MODULE-CYCLE-001");
    bool normalized = written && cd_s(cd_get(result, "comparison"), "status") == "pass" && cd_s(cd_get(cd_get(result, "normalization"), "raw_comparison"), "status") == "fail" &&
        cd_equal(cd_get(cd_get(cd_get(result, "normalization"), "generated_records"), "script"), cd_one(context, generated));
    text[4] keys = {"byte", "length", "rule", "phase"}; text[4] values = {"1", "17", "\"OPENC-NAME-LOOKUP-001\"", "\"flow\""}; usize index = 0;
    while index < 4 {
        changed = cd_copy(context, script); cd_set(context, cd_at(changed, 0), keys[index], cd_parse(context, values[index]));
        result = cd_cycle_comparison(context, native, native, changed, adapter, content, "OPENC-MODULE-CYCLE-001"); normalized = cd_s(cd_get(result, "comparison"), "status") == "fail" && normalized; index = index + 1;
    }
    changed = cd_copy(context, native); cd_putn(context, cd_at(changed, 0), "length", 39); script = cd_one(context, generated); cd_add(context, script, cd_at(changed, 0));
    normalized = cd_s(cd_get(cd_cycle_comparison(context, native, changed, script, adapter, content, "OPENC-MODULE-CYCLE-001"), "comparison"), "status") == "fail" && normalized;
    normalized = cd_s(cd_get(cd_cycle_comparison(context, native, native, cd_one(context, generated), adapter, content, "OPENC-MODULE-CYCLE-001"), "comparison"), "status") == "fail" && normalized;
    changed = cd_copy(context, cd_at(native, 0)); cd_putb(context, changed, "generated", true); script = cd_one(context, generated); cd_add(context, script, changed);
    normalized = cd_s(cd_get(cd_cycle_comparison(context, native, native, script, adapter, content, "OPENC-MODULE-CYCLE-001"), "comparison"), "status") == "fail" && normalized;
    script = cd_one(context, generated); cd_add(context, script, cd_at(native, 0));
    normalized = cd_s(cd_get(cd_cycle_comparison(context, native, native, script, adapter, "import system.io;\n// changed", "OPENC-MODULE-CYCLE-001"), "comparison"), "status") == "fail" && normalized;
    cd_retained_case(gate, "test_cycle_stub_normalization_retains_raw_mismatch_and_requires_canonical_parity", context.ok && normalized);
    cd_destroy(reinterpret(ptr byte, &context));
}
