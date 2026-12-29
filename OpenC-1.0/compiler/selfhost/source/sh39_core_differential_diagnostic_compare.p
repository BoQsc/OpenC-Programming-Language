import system.text;

unsafe void cd_diagnostic_issues(ref Sh39CD context, ptr Sh39CDNode records, ptr Sh39CDNode counts, text label, ptr Sh39CDNode issues) {
    ptr Sh39CDNode details = cd_diagnostic_counts(context, records, true);
    ptr Sh39CDNode category = null; if counts != null { category = (*counts).child; }
    while category != null {
        ptr Sh39CDNode available = cd_get(details, (*category).key); usize count = 0; if available != null { count = cd_uint(available); }
        if cd_uint(category) > count { cd_push(context, issues, cd_join(context, cd_join(context, label, ":missing-detail-spans:"), (*category).key)); }
        category = (*category).next;
    }
    bool located = false; bool unmapped = false; ptr Sh39CDNode unknown = cd_arr(context);
    ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null {
        if cd_get(record, "byte") != null { located = true; if cd_s(record, "source_key") == "" { unmapped = true; } }
        if cd_get(record, "rule") != null && cd_s(record, "phase") == "unknown" { cd_setadd(context, unknown, cd_s(record, "rule")); }
        record = (*record).next;
    }
    if !located { cd_push(context, issues, cd_join(context, label, ":no-located-records")); }
    if unmapped { cd_push(context, issues, cd_join(context, label, ":unmapped-source")); }
    ptr Sh39CDNode sorted = cd_sorted(context, unknown); ptr Sh39CDNode rule = (*sorted).child;
    while rule != null { cd_push(context, issues, cd_join(context, cd_join(context, label, ":unknown-phase:"), (*rule).value)); rule = (*rule).next; }
}

unsafe bool cd_diagnostic_primary_rule(ptr Sh39CDNode records, text required) {
    if required == "" { return true; }
    ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null { if cd_get(record, "rule") != null { return cd_s(record, "rule") == required; } record = (*record).next; }
    return false;
}

unsafe ptr Sh39CDNode cd_diagnostic_comparison(ref Sh39CD context, ptr Sh39CDNode native, ptr Sh39CDNode script, text expected_rule) {
    if !context.ok { return null; }
    ptr Sh39CDNode native_spans = cd_diagnostic_spans(context, native);
    ptr Sh39CDNode script_spans = cd_diagnostic_spans(context, script);
    ptr Sh39CDNode native_unique = cd_unique(context, native_spans);
    ptr Sh39CDNode script_unique = cd_unique(context, script_spans);
    ptr Sh39CDNode native_counts = cd_diagnostic_counts(context, native, false);
    ptr Sh39CDNode script_counts = cd_diagnostic_counts(context, script, false);
    if !context.ok { return null; }
    ptr Sh39CDNode details = cd_diagnostic_counts(context, native, true); ptr Sh39CDNode unlocated = cd_arr(context);
    ptr Sh39CDNode category = (*native_counts).child;
    while category != null {
        ptr Sh39CDNode present = cd_get(details, (*category).key); usize count = 0; if present != null { count = cd_uint(present); }
        if cd_uint(category) > count { cd_push(context, unlocated, (*category).key); } category = (*category).next;
    }
    bool complete = cd_diagnostic_complete(native_unique) && cd_diagnostic_complete(script_unique);
    bool all_parity = complete && cd_equal(native_unique, script_unique);
    bool primary_parity = complete && cd_equal(cd_at(native_unique, 0), cd_at(script_unique, 0));
    text primary_phase = cd_s(cd_at(native_unique, 0), "phase");
    bool parser = primary_phase == "source" || primary_phase == "lexical" || primary_phase == "syntax";
    bool spans = all_parity; if parser { spans = primary_parity; }
    usize generated = 0; ptr Sh39CDNode record = null; if script != null { record = (*script).child; }
    while record != null { if cd_truth(cd_get(record, "generated")) { generated = generated + 1; } record = (*record).next; }
    bool count_parity = cd_len(script_counts) == 0 || cd_equal(native_counts, script_counts);
    bool exact = spans && generated == 0 && cd_len(unlocated) == 0 && count_parity;
    ptr Sh39CDNode issues = cd_arr(context);
    cd_diagnostic_issues(context, native, native_counts, "native", issues); cd_diagnostic_issues(context, script, script_counts, "script", issues);
    if generated != 0 { cd_push(context, issues, "script:generated-locations"); }
    if !count_parity { cd_push(context, issues, "acceptance-category-counts-differ"); }
    if !cd_equal(native_unique, script_unique) && !(parser && primary_parity) { cd_push(context, issues, "ordered-unique-wire-identities-or-spans-differ"); }
    bool native_rule = cd_diagnostic_primary_rule(native, expected_rule); bool script_rule = cd_diagnostic_primary_rule(script, expected_rule);
    ptr Sh39CDNode result = cd_obj(context); cd_set(context, result, "native", native); cd_set(context, result, "script", script);
    cd_putb(context, result, "span_and_phase_parity", exact); cd_set(context, result, "gaps", issues);
    cd_set(context, result, "native_acceptance_counts", native_counts); cd_set(context, result, "script_acceptance_counts", script_counts);
    cd_set(context, result, "native_categories_without_complete_spans", unlocated); cd_putn(context, result, "generated_diagnostic_count", generated);
    cd_putb(context, result, "primary_span_parity", primary_parity); cd_putb(context, result, "all_unique_records_parity", all_parity);
    cd_putn(context, result, "native_duplicate_span_count", cd_len(native_spans) - cd_len(native_unique));
    cd_putn(context, result, "script_duplicate_span_count", cd_len(script_spans) - cd_len(script_unique));
    text contract = "ordered-unique-shared-details-and-spans"; if parser { contract = "primary-parser-identity-and-span"; }
    cd_puts(context, result, "comparison_contract", contract); cd_putb(context, result, "native_primary_matches_contract", native_rule);
    cd_putb(context, result, "script_primary_matches_contract", script_rule);
    text identity = "not-directly-matched; native catalog adapter reported separately"; if native_rule && script_rule { identity = "direct-match"; }
    cd_puts(context, result, "core_rule_identity", identity);
    text status_value = "fail"; if cd_len(native_spans) == 0 { status_value = "unproven"; } if exact { status_value = "pass"; }
    cd_puts(context, result, "status", status_value); return result;
}

unsafe ptr Sh39CDNode cd_warning_comparison(ref Sh39CD context, ptr Sh39CDNode native, ptr Sh39CDNode script, text expected_rule) {
    ptr Sh39CDNode compared = cd_obj(context);
    if cd_len(native) != 0 || cd_len(script) != 0 { compared = cd_diagnostic_comparison(context, native, script, expected_rule); }
    else {
        cd_set(context, compared, "native", cd_arr(context)); cd_set(context, compared, "script", cd_arr(context));
        cd_puts(context, compared, "status", "pass"); cd_set(context, compared, "gaps", cd_arr(context));
    }
    if expected_rule != "" && (cd_len(native) == 0 || cd_len(script) == 0 || !cd_truth(cd_get(compared, "native_primary_matches_contract")) || !cd_truth(cd_get(compared, "script_primary_matches_contract"))) {
        cd_puts(context, compared, "status", "fail");
        cd_putb(context, compared, "span_and_phase_parity", false);
        ptr Sh39CDNode gaps = cd_get(compared, "gaps");
        if gaps == null { context.ok = false; return compared; }
        cd_push(context, gaps, "warning-primary-does-not-match-contract");
    }
    return compared;
}
