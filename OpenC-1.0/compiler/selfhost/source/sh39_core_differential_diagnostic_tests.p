import system.memory;
import system.process;

unsafe void sh39_cd_native_protocol_checks(ref Sh39ReferenceGate gate) {
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    context.catalog = cd_parse(context, cd_read(context, sh39_reference_path(gate.root, "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json")));
    ptr Sh39CDNode records = cd_native_diagnostics(context, "ERROR 0 flow OPENC-SAFE-INIT-001 0 0 90 5\n", "");
    ptr Sh39CDNode first = cd_at(records, 0);
    sh39_gate_assert(gate, "diagnostic-protocol:native-flow-identity", context.ok && cd_len(records) == 1 &&
        cd_s(first, "rule") == "OPENC-SAFE-INIT-001" && cd_s(first, "phase") == "flow" &&
        cd_uint(cd_get(first, "byte")) == 90 && cd_uint(cd_get(first, "length")) == 5 && cd_uint(cd_get(first, "source")) == 0);
    records = cd_native_diagnostics(context, "ACCEPTANCE_DETAIL calls arity 0 52 6\nACCEPTANCE_ERROR calls 0 1\n", "");
    first = cd_at(records, 0); ptr Sh39CDNode second = cd_at(records, 1);
    sh39_gate_assert(gate, "diagnostic-protocol:acceptance-without-invented-rule", context.ok && cd_len(records) == 2 &&
        cd_s(first, "kind") == "acceptance" && cd_s(first, "category") == "calls" && cd_s(first, "reason") == "arity" &&
        cd_get(first, "rule") == null && cd_s(second, "kind") == "acceptance-count" && cd_uint(cd_get(second, "count")) == 1);
    records = cd_native_diagnostics(context, "OPENC-PARSE-OBSERVATION 1\r\nERROR OPENC-UNRECOGNIZED-PARSER-999 17 2 3 4\r\n", "");
    first = cd_at(records, 0);
    sh39_gate_assert(gate, "diagnostic-protocol:actual-parser-provenance", context.ok && cd_len(records) == 1 &&
        cd_s(first, "phase") == "syntax" && cd_s(first, "phase_basis") == "same-binary-parser-observation" && cd_uint(cd_get(first, "line")) == 3);
    records = cd_native_diagnostics(context, "ERROR 0 flow OPENC-SAFE-INIT-001 0 0 invalid 5\nACCEPTANCE_DETAIL calls arity 0 52 invalid\nACCEPTANCE_ERROR calls invalid 1\n", "");
    sh39_gate_assert(gate, "diagnostic-protocol:malformed-integers-not-evidence", context.ok && cd_len(records) == 0 &&
        cd_diagnostic_integer("18446744073709551615") && !cd_diagnostic_integer("18446744073709551616") && !cd_diagnostic_integer("-1"));
    records = cd_parse(context, "[{\"rule\":\"OPENC-UNKNOWN-PARSER-999\",\"source_key\":\"fixture/main.p\",\"byte\":40,\"length\":2,\"line\":1,\"column\":41,\"phase\":\"unknown\"}]");
    ptr Sh39CDNode candidates = cd_parse(context, "[{\"rule\":\"OPENC-UNKNOWN-PARSER-999\",\"source_key\":\"fixture/main.p\",\"byte\":40,\"length\":2,\"line\":1,\"column\":41,\"phase\":\"syntax\",\"phase_basis\":\"same-binary-parser-observation\"}]");
    ptr Sh39CDNode mismatch = cd_copy(context, records); cd_putn(context, cd_at(mismatch, 0), "byte", 39);
    cd_parser_phase_evidence(context, records, candidates); cd_parser_phase_evidence(context, mismatch, candidates);
    sh39_gate_assert(gate, "diagnostic-protocol:parser-phase-needs-exact-source-and-span", context.ok &&
        cd_s(cd_at(records, 0), "phase") == "syntax" && cd_s(cd_at(mismatch, 0), "phase") == "unknown");
    ptr Sh39CDNode complete = cd_diagnostic_spans(context, records); ptr Sh39CDNode incomplete = cd_diagnostic_spans(context, mismatch);
    sh39_gate_assert(gate, "diagnostic-protocol:unknown-phase-fails-completeness", context.ok && cd_diagnostic_complete(complete) && !cd_diagnostic_complete(incomplete));
    records = cd_native_diagnostics(context, "ACCEPTANCE_DETAIL flow OPENC-STMT-UNREACHABLE-001 0 52 6\nACCEPTANCE_ERROR functions 0 1\n", "");
    ptr Sh39CDNode counts = cd_diagnostic_counts(context, records, false); ptr Sh39CDNode details = cd_diagnostic_counts(context, records, true);
    sh39_gate_assert(gate, "diagnostic-protocol:reachability-detail-count-owner", context.ok && cd_equal(counts, details) && cd_uint(cd_get(counts, "functions")) == 1);
    cd_destroy(reinterpret(ptr byte, &context));
}

unsafe void sh39_cd_test_locate(ref Sh39CD context, ptr Sh39CDNode records) {
    ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null {
        if cd_get(record, "byte") != null {
            cd_puts(context, record, "source_key", "fixture/main.p"); cd_putn(context, record, "line", 1);
            cd_putn(context, record, "column", cd_uint(cd_get(record, "byte")) + 1);
        }
        record = (*record).next;
    }
}

unsafe void sh39_cd_script_protocol_checks(ref Sh39ReferenceGate gate) {
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    context.catalog = cd_parse(context, cd_read(context, sh39_reference_path(gate.root, "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json")));
    ptr Sh39CDNode native = cd_native_diagnostics(context, "ERROR 0 flow OPENC-SAFE-INIT-001 0 0 90 5\n", "");
    ptr Sh39CDNode script = cd_script_diagnostics(context, "error[SH28-CHECK]: rejected\nerror[OPENC-SAFE-INIT-001] source=0 cell=true byte=90 length=5 line=1 column=91 phase=3\n");
    sh39_cd_test_locate(context, native); sh39_cd_test_locate(context, script);
    ptr Sh39CDNode compared = cd_diagnostic_comparison(context, native, script, "OPENC-SAFE-INIT-001");
    sh39_gate_assert(gate, "diagnostic-protocol:shared-flow-span-and-phase", context.ok && cd_s(compared, "status") == "pass" && cd_s(compared, "core_rule_identity") == "direct-match");
    native = cd_native_diagnostics(context, "ACCEPTANCE_DETAIL calls arity 0 52 6\nACCEPTANCE_ERROR calls 0 1\n", "");
    script = cd_script_diagnostics(context, "error[SH28-ACCEPTANCE]: category=calls reason=arity source=0 cell=true byte=52 length=6 line=1 column=53\n");
    sh39_cd_test_locate(context, native); sh39_cd_test_locate(context, script);
    compared = cd_diagnostic_comparison(context, native, script, "OPENC-CALL-ARGS-001");
    sh39_gate_assert(gate, "diagnostic-protocol:shared-acceptance-is-not-a-catalog-invention", context.ok && cd_s(compared, "status") == "pass" &&
        !cd_truth(cd_get(compared, "native_primary_matches_contract")) && cd_get(cd_at(script, 0), "rule") == null);
    native = cd_native_diagnostics(context, "ACCEPTANCE_DETAIL calls unknown_function 0 52 6\nACCEPTANCE_ERROR calls 0 1\n", "");
    script = cd_script_diagnostics(context, "error[OPENC-NAME-UNKNOWN-001]: unknown function 'absent' (calls/unknown_function) source=0 byte=52 length=6 line=1 column=53\n");
    sh39_cd_test_locate(context, native); sh39_cd_test_locate(context, script);
    compared = cd_diagnostic_comparison(context, native, script, "");
    sh39_gate_assert(gate, "diagnostic-protocol:explicit-public-carrier", context.ok && cd_s(compared, "status") == "pass" &&
        cd_s(cd_at(script, 0), "explicit_carrier") == "calls/unknown_function");
    script = cd_script_diagnostics(context, "error[OPENC-NAME-UNKNOWN-001]: unknown function 'fake (calls/unknown_function)' source=0 byte=52 length=6 line=1 column=53\n");
    sh39_cd_test_locate(context, script); compared = cd_diagnostic_comparison(context, native, script, "");
    sh39_gate_assert(gate, "diagnostic-protocol:quoted-name-is-not-carrier-metadata", context.ok && cd_s(compared, "status") == "fail" && cd_s(cd_at(script, 0), "kind") == "");
    script = cd_script_diagnostics(context, "error[SH28-ACCEPTANCE]: category=calls reason=unknown_function source=0 generated=true byte=52 length=6 line=1 column=53\n");
    sh39_cd_test_locate(context, script); compared = cd_diagnostic_comparison(context, native, script, "");
    sh39_gate_assert(gate, "diagnostic-protocol:generated-locations-block-parity", context.ok && cd_s(compared, "status") != "pass" &&
        cd_has(cd_get(compared, "gaps"), "script:generated-locations"));
    native = cd_native_diagnostics(context, "ACCEPTANCE_ERROR calls 0 1\n", "");
    script = cd_script_diagnostics(context, "error[SH28-ACCEPTANCE]: category=calls reason=arity source=0 byte=52 length=6 line=1 column=53\n");
    sh39_cd_test_locate(context, script); compared = cd_diagnostic_comparison(context, native, script, "");
    sh39_gate_assert(gate, "diagnostic-protocol:count-only-is-not-span-evidence", context.ok && cd_s(compared, "status") == "unproven" &&
        cd_has(cd_get(compared, "gaps"), "native:missing-detail-spans:calls"));
    script = cd_script_diagnostics(context, "error[OPENC-SAFE-INIT-001] source=1 byte=44 length=13 line=1 column=45 path=C:/folder with spaces/bad.p\n  | export i32 bad(){ i32 uninitialized; return uninitialized; }\n  |                                             ^~~~~~~~~~~~~ phase=3\n");
    sh39_gate_assert(gate, "diagnostic-protocol:source-excerpt-phase-and-space-path", context.ok && cd_len(script) == 1 &&
        cd_s(cd_at(script, 0), "phase") == "flow" && cd_s(cd_at(script, 0), "path") == "C:/folder with spaces/bad.p");
    script = cd_script_diagnostics(context, "error[SH28-MODULE-SYNTAX]: C:/folder with spaces/bad.p rule=OPENC-SYNTAX-TOP-DECL-001 byte=4 length=1 line=1 column=5\n");
    sh39_gate_assert(gate, "diagnostic-protocol:module-parser-provenance", context.ok && cd_len(script) == 1 &&
        cd_s(cd_at(script, 0), "phase") == "syntax" && cd_s(cd_at(script, 0), "path") == "C:/folder with spaces/bad.p" &&
        cd_s(cd_at(script, 0), "phase_basis") == "SH28-MODULE-SYNTAX-parser-protocol");
    cd_destroy(reinterpret(ptr byte, &context));
}
