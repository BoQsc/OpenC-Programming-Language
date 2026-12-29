import system.text;

unsafe ptr Sh39CDNode cd_named_record(ptr Sh39CDNode records, text key, text value) {
    ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null { if cd_s(record, key) == value { return record; } record = (*record).next; } return null;
}

unsafe void cd_retained_policy_tests(ref Sh39ReferenceGate gate) {
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    ptr Sh39CDNode manifest = cd_parse(context, cd_read(context, sh39_reference_path(gate.root, "conformance/fixtures/MANIFEST.json")));
    ptr Sh39CDNode fixtures = cd_get(manifest, "fixtures");
    ptr Sh39CDNode warning = cd_named_record(fixtures, "id", "invalid/flow_unreachable_after_return");
    text plan = cd_read(context, sh39_reference_path(gate.root, "conformance/fixtures/NATIVE_PLAN.tsv")); ptr Sh39CDNode lines = cd_split(context, plan, 10); usize index = 0; bool expected_warning = false;
    while index < cd_len(lines) {
        ptr Sh39CDNode fields = cd_split(context, cd_text(cd_at(lines, index)), 9); index = index + 1;
        if cd_text(cd_at(fields, 0)) == "invalid/flow_unreachable_after_return" {
            expected_warning = cd_len(fields) == 9 && cd_text(cd_at(fields, 2)) == "warning" && cd_text(cd_at(fields, 3)) == "OPENC-STMT-UNREACHABLE-001";
        }
    }
    ptr Sh39CDNode cases = cd_parse(context, cd_read(context, sh39_reference_path(gate.root, "tests/sh28_core_differential/cases.json")));
    ptr Sh39CDNode branch = cd_named_record(cd_get(cases, "programs"), "id", "core/flow-returning-branch");
    cd_retained_case(gate, "test_warning_fixture_and_initialization_rule_have_distinct_evidence", context.ok && warning != null && expected_warning &&
        !cd_has(cd_get(warning, "rules"), "OPENC-FLOW-REACHABLE-001") && cd_has(cd_get(branch, "rules"), "OPENC-FLOW-REACHABLE-001") && cd_uint(cd_get(branch, "return")) == 18);
    ptr Sh39CDNode policies = cd_parse(context, cd_read(context, sh39_reference_path(gate.root, "tests/sh28_core_differential/policies.json")));
    ptr Sh39CDNode budgets = cd_get(policies, "native_timeout_vm_budget"); ptr Sh39CDNode returns = cd_get(policies, "expected_terminating_returns");
    text[3] names = {"valid/flow_loop_preinitialized", "valid/slice_sum", "valid/subslice"}; usize[3] values = {4, 6, 5}; index = 0; bool finite = true;
    while index < 3 { finite = !cd_has(budgets, names[index]) && cd_uint(cd_get(returns, names[index])) == values[index] && finite; index = index + 1; }
    cd_retained_case(gate, "test_finite_canonical_loops_are_not_budget_exemptions", context.ok && finite && cd_has(budgets, "core/infinite-budget-boundary"));
    cd_destroy(reinterpret(ptr byte, &context));
}

unsafe void cd_retained_diagnostic_suite(ref Sh39ReferenceGate gate) {
    sh39_gate_assert(gate, "diagnostic-unit-authority-bound", sh39_gate_bind(gate, "tests/sh28_core_differential/test_diagnostic_evidence.py") &&
        sh39_gate_bind(gate, "tests/sh28_core_differential/cases.json") && sh39_gate_bind(gate, "tests/sh28_core_differential/policies.json") &&
        sh39_gate_bind(gate, "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json") && sh39_gate_bind(gate, "conformance/fixtures/NATIVE_PLAN.tsv") && sh39_gate_bind(gate, "conformance/fixtures/MANIFEST.json"));
    usize before = gate.cases;
    cd_retained_protocol_tests(gate); cd_retained_cycle_tests(gate); cd_retained_stream_tests(gate); cd_retained_ir_tests(gate); cd_retained_policy_tests(gate);
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    text source = cd_read(context, sh39_reference_path(gate.root, "tests/sh28_core_differential/test_diagnostic_evidence.py"));
    usize offset = 0; usize count = 0; bool inventory = true; ptr Sh39CDNode names = cd_arr(context);
    while offset < text.byte_length(source) {
        text line = cd_line(context, source, offset); offset = cd_line_end(source, offset);
        if !starts_with_ascii(line, 0, "    def test_") { continue; }
        usize end = cd_find(line, "(", 8);
        if end == ~cast(usize, 0) { inventory = false; continue; }
        text name = cd_slice(context, line, 8, end - 8); count = count + 1;
        inventory = !cd_has(names, name) && sh39_gate_name_find(gate.ids, cd_join(context, "diagnostic-evidence:", name)) < gate.ids.records.length && inventory;
        cd_push(context, names, name);
    }
    sh39_gate_assert(gate, "diagnostic-unit-complete-47-retained-cases", context.ok && inventory && count == 47 && gate.cases - before == count);
    cd_destroy(reinterpret(ptr byte, &context));
}
