import system.text;

unsafe text cd_fault_stderr(ref Sh39CD context, text source) {
    DBuffer output = d_buffer_create(text.byte_length(source) + 1); usize offset = 0;
    while offset < text.byte_length(source) {
        usize end = cd_line_end(source, offset); text line = cd_line(context, source, offset);
        if line != "OpenC checked failure" && line != "OpenC target fault" && !starts_with_ascii(line, 0, "fatal[OPENC-NATIVE-ALLOC-BUDGET]:") {
            d_put(output, cd_slice(context, source, offset, end - offset));
        }
        offset = end;
    }
    context.ok = context.ok && output.ok; text result = cd_slice(context, d_buffer_text(output), 0, output.length); d_buffer_destroy(output); return result;
}

unsafe bool cd_windows_fault(i32 code) {
    u32 value = reinterpret(u32, code);
    return value == 3221225477 || value == 3221225501 || value == 3221225620 || value == 3221225725 || value == 3221226505 || value == 2147483650;
}

unsafe void cd_positive_evidence(ref Sh39ReferenceGate gate, ref Sh39CD context, ptr Sh39CDNode row, ptr Sh39CDNode fixture, Sh39CDPrepared prepared,
    ref Sh39Capture script, text phase, text script_out, text program_error, ptr Sh39CDNode script_effects, ptr Sh39CDNode result) {
    text id = cd_s(fixture, "id"); DBuffer command = d_buffer_create(65536); native_put_quoted(command, prepared.binary); cd_case_arguments(command, fixture);
    Sh39Capture native = sh39_capture_create(4194304); ptr byte native_owner = reinterpret(ptr byte, &native); scope sh39_capture_destroy_owner(native_owner);
    bool budget = cd_truth(cd_get(fixture, "budget_policy")); bool observed = cd_observe(gate, cd_join(context, id, ":native-run"), command, prepared.native_directory, cd_s(fixture, "stdin"), 10000, budget, native);
    d_buffer_destroy(command); ptr Sh39CDNode native_effects = cd_effects(context, prepared.native_directory); cd_set(context, row, "native_effects", native_effects);
    if budget && native.timed_out {
        cd_putb(context, row, "behavior_parity", false); cd_puts(context, row, "resource_profile", "Hosted explicit nonterminating budget probe");
        bool expected_budget = observed && id == "core/infinite-budget-boundary" && cd_len(cd_get(cd_get(row, "native_ir_entry_candidates"), "calls")) == 0 &&
            phase == "step-budget" && script.exit_code != 0 && !script.timed_out && script_out == "" && cd_len(script_effects) == 0 &&
            native_contains(d_buffer_text(script.errors), "error[SH28-STEPS]:");
        if expected_budget {
            ptr Sh39CDNode budget_reasons = cd_arr(context); cd_push(context, budget_reasons, "native-timeout-and-explicit-vm-step-budget; not behavior parity");
            cd_set(context, row, "reasons", budget_reasons); cd_puts(context, row, "status", "budget-observed"); return;
        }
        cd_case_reason(context, row, "required-vm-step-budget-diagnostic-missing");
    }
    if !observed || native.timed_out { cd_case_reason(context, row, "native-timeout-or-launch-error"); }
    text native_out = d_buffer_text(native.output); text native_error = d_buffer_text(native.errors);
    bool checked = native.exit_code == 70 && native_contains(native_error, "OpenC checked failure");
    bool target = (native.exit_code == 70 || native.exit_code == 71) && native_contains(native_error, "OpenC target fault"); bool os_fault = cd_windows_fault(native.exit_code);
    text native_phase = "completed"; if checked { native_phase = "checked-runtime-fault"; } else if target { native_phase = "target-fault"; } else if os_fault { native_phase = "os-fault"; }
    cd_puts(context, row, "native_phase", native_phase); text expected = cd_s(fixture, "expected");
    if expected == "checked_failure" && !checked { cd_case_reason(context, row, "native-did-not-prove-expected-checked-failure"); }
    if expected == "target_fault" && !target && !os_fault { cd_case_reason(context, row, "native-did-not-prove-expected-target-fault"); }
    if (expected == "accept" || expected == "warning") && (checked || target || os_fault) { cd_case_reason(context, row, "native-did-not-complete-expected-positive"); }
    if checked || target || os_fault {
        if phase != "runtime-fault" { cd_case_reason(context, row, "script-did-not-produce-runtime-fault"); }
        bool script_target = native_contains(d_buffer_text(script.errors), "target.fault");
        text fault_kind = phase; if phase == "runtime-fault" { fault_kind = "runtime-fault-kind-not-emitted"; } if script_target { fault_kind = "target-fault"; }
        cd_puts(context, row, "script_fault_kind", fault_kind); cd_putb(context, row, "fault_kind_directly_observed", script_target);
        if phase == "runtime-fault" && script_target && checked { cd_case_reason(context, row, "runtime-fault-taxonomy-differs"); }
        native_error = cd_fault_stderr(context, native_error);
        cd_puts(context, row, "fault_diagnostic_equivalence", "wording and fault exit code intentionally differ; phase/output/effects must agree");
    } else if observed && !native.timed_out {
        if phase != "completed" { cd_case_reason(context, row, "script-did-not-complete"); }
        if cd_get(result, "return") == null || cd_uint(cd_get(result, "return")) != cast(usize, reinterpret(u32, native.exit_code)) { cd_case_reason(context, row, "main-return-value-differs-or-missing"); }
    }
    if native_out != script_out { cd_case_reason(context, row, "stdout-differs"); }
    if native_error != program_error { cd_case_reason(context, row, "program-stderr-differs"); }
    if !cd_equal(native_effects, script_effects) { cd_case_reason(context, row, "filesystem-effects-differ"); }
    if cd_get(fixture, "expected_stdout") != null && native_out != cd_s(fixture, "expected_stdout") { cd_case_reason(context, row, "native-stdout-differs-from-conformance-expectation"); }
    if cd_get(fixture, "stdout") != null && native_out != cd_s(fixture, "stdout") { cd_case_reason(context, row, "native-stdout-differs-from-supplement-expectation"); }
    usize expected_return = 0; bool has_expected_return = cd_get(fixture, "return") != null;
    if has_expected_return && (!cd_return_bits(cd_s(fixture, "return"), expected_return) || cast(usize, reinterpret(u32, native.exit_code)) != expected_return) { cd_case_reason(context, row, "native-return-differs-from-supplement-expectation"); }
    cd_putb(context, row, "script_matches_supplement_expectation", (cd_get(fixture, "stdout") == null || script_out == cd_s(fixture, "stdout")) &&
        (!has_expected_return || cd_get(result, "return") != null && cd_uint(cd_get(result, "return")) == expected_return));
    text status_value = "pass"; if cd_len(cd_get(row, "reasons")) != 0 { status_value = "fail"; } if !observed { status_value = "baseline-failure"; }
    ptr Sh39CDNode reason = null; ptr Sh39CDNode reasons = cd_get(row, "reasons"); if reasons != null { reason = (*reasons).child; }
    while reason != null {
        if starts_with_ascii((*reason).value, 0, "native-did-not-") || starts_with_ascii((*reason).value, 0, "native-stdout-differs-from-supplement") || starts_with_ascii((*reason).value, 0, "native-return-differs-from-supplement") { status_value = "baseline-failure"; }
        reason = (*reason).next;
    }
    cd_putb(context, row, "behavior_parity", status_value == "pass"); cd_puts(context, row, "status", status_value);
}
