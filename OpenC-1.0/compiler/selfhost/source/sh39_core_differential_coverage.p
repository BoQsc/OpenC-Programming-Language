import system.text;

unsafe ptr Sh39CDNode cd_coverage_row(ref Sh39CD context, ptr Sh39CDNode source) {
    ptr Sh39CDNode result = cd_obj(context);
    text[22] fields = {"id", "origin", "kind", "expected", "status", "rules", "completes", "entry_depth", "frontend_only", "behavior_parity",
        "diagnostic_rule", "diagnostic_comparison", "warning_comparison", "native_ir_opcodes", "native_ir_calls", "native_ir_entry_candidates",
        "source_hosted_call_candidates", "native_contract_pass", "native_catalog_contract", "reasons", "native_build_mode", "script_phase"};
    usize index = 0;
    while index < 22 {
        text field = fields[index]; index = index + 1;
        if cd_get(source, field) != null { cd_set(context, result, field, cd_copy(context, cd_get(source, field))); }
    }
    return result;
}

unsafe bool cd_full_program(ptr Sh39CDNode row) {
    return cd_s(row, "status") == "pass" && cd_s(row, "entry_depth") == "full-main" && cd_truth(cd_get(row, "behavior_parity"));
}

unsafe ptr Sh39CDNode cd_full_candidates(ref Sh39CD context, ptr Sh39CDNode rows, text name, bool hosted) {
    ptr Sh39CDNode evidence = cd_obj(context); ptr Sh39CDNode emitted = cd_arr(context); ptr Sh39CDNode reachable = cd_arr(context);
    ptr Sh39CDNode passing = cd_arr(context); ptr Sh39CDNode source_calls = cd_arr(context); ptr Sh39CDNode row = null;
    if rows != null { row = (*rows).child; }
    while row != null {
        text id = cd_s(row, "id"); text field = "native_ir_opcodes"; text entry_field = "opcodes";
        if hosted { field = "native_ir_calls"; entry_field = "calls"; }
        bool from_source = cd_has(cd_get(row, "source_hosted_call_candidates"), name);
        bool from_entry = cd_has(cd_get(cd_get(row, "native_ir_entry_candidates"), entry_field), name);
        if cd_has(cd_get(row, field), name) { cd_push(context, emitted, id); }
        if from_entry { cd_push(context, reachable, id); }
        if from_source { cd_push(context, source_calls, id); }
        if from_entry && (!hosted || from_source) && cd_full_program(row) { cd_push(context, passing, id); }
        row = (*row).next;
    }
    cd_set(context, evidence, "emitted_in", emitted); cd_set(context, evidence, "entry_reachable_candidates_in", reachable);
    cd_set(context, evidence, "present_in_passing_full_program", passing);
    if hosted {
        cd_set(context, evidence, "source_call_candidates_in", source_calls); cd_puts(context, evidence, "signature_branch_coverage", "unknown");
    } else { cd_puts(context, evidence, "dynamic_hits", "unknown"); }
    return evidence;
}

unsafe ptr Sh39CDNode cd_coverage_analysis(ref Sh39ReferenceGate gate, ref Sh39CD context, ptr Sh39CDNode inventory, ptr Sh39CDNode rows) {
    ptr Sh39CDNode report = cd_obj(context); cd_set(context, report, "inventory", inventory);
    ptr Sh39CDNode completion = cd_obj(context); ptr Sh39CDNode frontend_gaps = cd_arr(context); ptr Sh39CDNode diagnostic_gaps = cd_arr(context);
    ptr Sh39CDNode diagnostic_details = cd_obj(context); ptr Sh39CDNode warning_gaps = cd_arr(context); ptr Sh39CDNode unknown_rules = cd_obj(context);
    ptr Sh39CDNode identities = cd_arr(context); bool all_cases = true; bool all_contracts = true; usize conformance = 0; usize sessions = 0;
    ptr Sh39CDNode row = null; if rows != null { row = (*rows).child; }
    while row != null {
        text id = cd_s(row, "id"); text state = cd_s(row, "status");
        all_cases = all_cases && !cd_has(identities, id) && id != "" && (state == "pass" || state == "frontend-pass" || state == "budget-observed" || state == "not-a-program");
        cd_push(context, identities, id);
        if cd_s(row, "origin") == "conformance" {
            conformance = conformance + 1;
            if state == "not-a-program" { all_contracts = all_contracts && cd_truth(cd_get(row, "native_contract_pass")); }
        }
        if cd_s(row, "origin") == "session" { sessions = sessions + 1; }
        if cd_truth(cd_get(row, "frontend_only")) {
            ptr Sh39CDNode supplements = cd_arr(context); ptr Sh39CDNode other = (*rows).child;
            while other != null {
                if cd_s(other, "origin") == "supplement" && cd_full_program(other) && cd_has(cd_get(other, "completes"), id) { cd_push(context, supplements, cd_s(other, "id")); }
                other = (*other).next;
            }
            cd_set(context, completion, id, supplements); if cd_len(supplements) == 0 { cd_push(context, frontend_gaps, id); }
        }
        ptr Sh39CDNode comparison = cd_get(row, "diagnostic_comparison");
        if cd_s(row, "expected") == "reject" && cd_s(comparison, "status") != "pass" {
            cd_push(context, diagnostic_gaps, id); cd_set(context, diagnostic_details, id, cd_copy(context, cd_get(comparison, "gaps")));
        }
        if cd_get(row, "warning_comparison") != null && cd_s(cd_get(row, "warning_comparison"), "status") != "pass" { cd_push(context, warning_gaps, id); }
        usize side_index = 0;
        while side_index < 2 {
            text side = "native"; if side_index == 1 { side = "script"; } side_index = side_index + 1;
            ptr Sh39CDNode diagnostics = cd_get(comparison, side); ptr Sh39CDNode diagnostic = null; if diagnostics != null { diagnostic = (*diagnostics).child; }
            while diagnostic != null {
                text rule = cd_s(diagnostic, "rule");
                if rule != "" && cd_named_record(cd_get(context.catalog, "rules"), "rule", rule) == null {
                    ptr Sh39CDNode examples = cd_get(unknown_rules, rule); if examples == null { cd_set(context, unknown_rules, rule, cd_arr(context)); examples = cd_get(unknown_rules, rule); }
                    cd_setadd(context, examples, id);
                }
                diagnostic = (*diagnostic).next;
            }
        }
        row = (*row).next;
    }
    cd_set(context, report, "frontend_completion", completion); cd_set(context, report, "frontend_execution_gaps", frontend_gaps);
    cd_set(context, report, "diagnostic_gaps", diagnostic_gaps); cd_set(context, report, "diagnostic_gap_details", diagnostic_details);
    cd_set(context, report, "warning_gaps", warning_gaps); cd_set(context, report, "wire_rules_without_catalog_entry", unknown_rules);
    ptr Sh39CDNode rule_document = cd_parse(context, cd_read(context, cd_path(context, context.root, "standard/core/conformance/OpenC_Core_Rule_Coverage.json")));
    ptr Sh39CDNode rules = cd_get(rule_document, "rules"); ptr Sh39CDNode rule_coverage = cd_obj(context); ptr Sh39CDNode rule_gaps = cd_arr(context); usize rule_index = 0;
    while context.ok && rule_index < cd_len(rules) {
        ptr Sh39CDNode entry = cd_at(rules, rule_index); rule_index = rule_index + 1; text rule = cd_s(entry, "rule");
        context.ok = context.ok && rule != "" && cd_get(rule_coverage, rule) == null;
        ptr Sh39CDNode evidence = cd_obj(context); ptr Sh39CDNode fixture_status = cd_obj(context); ptr Sh39CDNode supplements = cd_obj(context); bool covered = false;
        ptr Sh39CDNode fixtures = cd_get(entry, "fixtures"); usize fixture_index = 0;
        while fixture_index < cd_len(fixtures) {
            text name = cd_text(cd_at(fixtures, fixture_index)); fixture_index = fixture_index + 1;
            ptr Sh39CDNode fixture = cd_named_record(rows, "id", name); text state = cd_s(fixture, "status"); if state == "" { state = "unselected"; }
            cd_puts(context, fixture_status, name, state);
            covered = covered || state == "pass" || state == "frontend-pass" && cd_len(cd_get(completion, name)) != 0 || cd_truth(cd_get(fixture, "native_contract_pass"));
        }
        ptr Sh39CDNode supplement = (*rows).child;
        while supplement != null {
            if cd_s(supplement, "origin") == "supplement" && cd_has(cd_get(supplement, "rules"), rule) {
                cd_puts(context, supplements, cd_s(supplement, "id"), cd_s(supplement, "status")); covered = covered || cd_s(supplement, "status") == "pass";
            }
            supplement = (*supplement).next;
        }
        cd_puts(context, evidence, "phase", cd_s(entry, "phase")); cd_putb(context, evidence, "covered", covered);
        cd_set(context, evidence, "fixture_status", fixture_status); cd_set(context, evidence, "supplemental_behavior_evidence", supplements);
        cd_puts(context, evidence, "note", "Fixture behavior evidence does not establish exact diagnostic ID/location parity.");
        cd_set(context, rule_coverage, rule, evidence); if !covered { cd_push(context, rule_gaps, rule); }
    }
    cd_set(context, report, "rule_coverage", rule_coverage); cd_set(context, report, "rules_without_passing_fixture", rule_gaps); cd_putn(context, report, "core_rule_count", cd_len(rules));
    ptr Sh39CDNode ir_coverage = cd_obj(context); ptr Sh39CDNode ir_gaps = cd_arr(context); ptr Sh39CDNode opcodes = cd_get(inventory, "opcode_names"); usize opcode_index = 0;
    while opcode_index < cd_len(opcodes) {
        text name = cd_text(cd_at(opcodes, opcode_index)); opcode_index = opcode_index + 1;
        ptr Sh39CDNode evidence = cd_full_candidates(context, rows, name, false); cd_set(context, ir_coverage, name, evidence);
        if cd_len(cd_get(evidence, "present_in_passing_full_program")) == 0 { cd_push(context, ir_gaps, name); }
    }
    cd_set(context, report, "ir_coverage", ir_coverage); cd_set(context, report, "ir_without_passing_full_program", ir_gaps);
    ptr Sh39CDNode hosted_names = cd_copy(context, cd_get(inventory, "native_source_builtin_name_candidates")); ptr Sh39CDNode exports = cd_get(inventory, "hosted_public_exports");
    ptr Sh39CDNode module = null; if exports != null { module = (*exports).child; }
    while module != null {
        ptr Sh39CDNode name = (*module).child;
        while name != null { cd_setadd(context, hosted_names, cd_join(context, cd_join(context, cd_join(context, "system.", (*module).key), "."), cd_text(name))); name = (*name).next; }
        module = (*module).next;
    }
    ptr Sh39CDNode hosted_coverage = cd_obj(context); ptr Sh39CDNode hosted_gaps = cd_arr(context); hosted_names = cd_sorted(context, hosted_names); usize hosted_index = 0;
    while hosted_index < cd_len(hosted_names) {
        text name = cd_text(cd_at(hosted_names, hosted_index)); hosted_index = hosted_index + 1;
        ptr Sh39CDNode evidence = cd_full_candidates(context, rows, name, true);
        cd_putb(context, evidence, "native_static_dispatch_candidate", cd_has(cd_get(inventory, "native_source_builtin_name_candidates"), name));
        cd_putb(context, evidence, "evaluator_static_dispatch_candidate", cd_has(cd_get(inventory, "evaluator_source_dispatch_name_candidates"), name));
        cd_set(context, hosted_coverage, name, evidence); if cd_len(cd_get(evidence, "present_in_passing_full_program")) == 0 { cd_push(context, hosted_gaps, name); }
    }
    cd_set(context, report, "hosted_coverage", hosted_coverage); cd_set(context, report, "required_hosted_api_gaps", hosted_gaps);
    ptr Sh39CDNode checks = cd_obj(context);
    cd_putb(context, checks, "complete_selection", all_cases && cd_len(rows) == 359 && conformance == 278 && sessions == 16);
    cd_putb(context, checks, "native_command_record_contracts", all_contracts);
    cd_putb(context, checks, "frontend_runtime_supplements", cd_len(frontend_gaps) == 0);
    cd_putb(context, checks, "diagnostic_identity_source_span_phase", cd_len(diagnostic_gaps) == 0);
    cd_putb(context, checks, "warning_identity_source_span_phase", cd_len(warning_gaps) == 0);
    cd_putb(context, checks, "hosted_api_names", cd_len(hosted_gaps) == 0 && cd_len(hosted_names) > 0);
    cd_putb(context, checks, "emitted_ir_full_programs", cd_len(ir_gaps) == 0 && cd_len(opcodes) >= 34);
    cd_putb(context, checks, "all_rules_have_evidence", cd_len(rule_gaps) == 0 && cd_len(rules) == 466);
    cd_putb(context, checks, "analysis_complete", context.ok);
    cd_set(context, report, "gate_checks", checks); ptr Sh39CDNode check = (*checks).child;
    while check != null { sh39_gate_assert(gate, cd_join(context, "coverage:", (*check).key), cd_truth(check)); check = (*check).next; }
    return report;
}
