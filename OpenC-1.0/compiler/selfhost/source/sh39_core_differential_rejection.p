import system.memory;
import system.text;

unsafe void cd_case_reason(ref Sh39CD context, ptr Sh39CDNode row, text reason) {
    cd_push(context, cd_get(row, "reasons"), reason);
}

unsafe text cd_native_rejection_phase(text stdout, text stderr) {
    if native_contains(stdout, "SEMANTIC_ERROR") || native_contains(stdout, "ACCEPTANCE_ERROR") || native_contains(stdout, " flow OPENC-") ||
        native_contains(stdout, " type OPENC-") || native_contains(stdout, " ownership OPENC-") || native_contains(stderr, "SEMANTIC_ERROR") { return "semantic-rejection"; }
    if native_contains(stdout, "PARSE_ERROR") || native_contains(stdout, "LEX_ERROR") || native_contains(stdout, "SYNTAX_ERROR") ||
        native_contains(stdout, "SOURCE_ERROR") || native_contains(stderr, "SOURCE_ERROR") { return "syntax-rejection"; }
    return "unclassified-rejection";
}

unsafe void cd_script_source_keys(ref Sh39CD context, ptr Sh39CDNode records, Sh39CDPrepared prepared) {
    ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null {
        if cd_get(record, "source") != null && cd_uint(cd_get(record, "source")) == 0 { cd_puts(context, record, "source_key", prepared.script_source); }
        else if cd_s(record, "path") != "" {
            text origin = cd_path(context, prepared.directory, cd_s(record, "path"));
            if origin == prepared.native_source { origin = prepared.original_source; }
            cd_puts(context, record, "source_key", origin);
        }
        record = (*record).next;
    }
}

unsafe void cd_parser_observations(ref Sh39ReferenceGate gate, ref Sh39CD context, ptr Sh39CDNode row, ptr Sh39CDNode native, text id, text directory) {
    ptr Sh39CDNode origins = cd_arr(context); ptr Sh39CDNode record = null; if native != null { record = (*native).child; }
    while record != null {
        if cd_s(record, "phase") == "unknown" && cd_s(record, "source_key") != "" { cd_setadd(context, origins, cd_s(record, "source_key")); }
        record = (*record).next;
    }
    ptr Sh39CDNode parsers = cd_arr(context); ptr Sh39CDNode observations = cd_arr(context); usize index = 0;
    while context.ok && index < cd_len(origins) {
        text origin = cd_text(cd_at(origins, index)); index = index + 1; DBuffer command = d_buffer_create(32768);
        cd_compiler_command(command, gate.compiler, "--parse", origin);
        Sh39Capture captured = sh39_capture_create(4194304); bool observed = cd_observe(gate, cd_join(context, cd_join(context, id, ":parse:"), origin), command, directory, "", 20000, false, captured);
        if observed && (captured.exit_code == 0 || captured.exit_code == 1) {
            ptr Sh39CDNode records = cd_native_diagnostics(context, d_buffer_text(captured.output), d_buffer_text(captured.errors)); usize record_index = 0;
            while record_index < cd_len(records) {
                ptr Sh39CDNode parser = cd_at(records, record_index); record_index = record_index + 1;
                cd_puts(context, parser, "source_key", origin); cd_add(context, parsers, parser);
            }
        }
        ptr Sh39CDNode item = cd_obj(context); cd_puts(context, item, "source_key", origin); cd_set(context, item, "records", parsers); cd_add(context, observations, item);
        sh39_capture_destroy_owner(reinterpret(ptr byte, &captured)); d_buffer_destroy(command);
    }
    cd_set(context, row, "native_parser_phase_observations", observations); cd_parser_phase_evidence(context, native, parsers);
}

unsafe void cd_rejection_evidence(ref Sh39ReferenceGate gate, ref Sh39CD context, ptr Sh39CDNode row, ptr Sh39CDNode fixture, Sh39CDPrepared prepared,
    ref Sh39Capture build, ref Sh39Capture ir, ref Sh39Capture script, text phase, text script_out, text program_error, ptr Sh39CDNode script_effects) {
    text id = cd_s(fixture, "id"); DBuffer command = d_buffer_create(65536);
    cd_compiler_command(command, gate.compiler, "--project", prepared.native_project);
    Sh39Capture observed = sh39_capture_create(4194304); ptr byte observation_owner = reinterpret(ptr byte, &observed); scope sh39_capture_destroy_owner(observation_owner);
    bool actual = cd_observe(gate, cd_join(context, id, ":rejection-project"), command, prepared.directory, "", 20000, false, observed);
    text observation_stdout = cd_slice(context, d_buffer_text(observed.output), 0, observed.output.length);
    ptr Sh39CDNode native = cd_native_diagnostics(context, observation_stdout, d_buffer_text(observed.errors)); bool frontend = cd_len(native) != 0;
    if observed.exit_observed && observed.exit_code == 0 {
        command.length = 0; cd_compiler_command(command, gate.compiler, "--native-check", prepared.native_project);
        Sh39Capture checked = sh39_capture_create(4194304);
        bool checked_actual = cd_observe(gate, cd_join(context, id, ":rejection-native-check"), command, prepared.directory, "", 20000, false, checked);
        ptr Sh39CDNode checked_records = cd_native_diagnostics(context, d_buffer_text(checked.output), d_buffer_text(checked.errors));
        if checked_actual && cd_len(checked_records) != 0 {
            native = checked_records; frontend = true;
            observation_stdout = cd_join(context, observation_stdout, d_buffer_text(checked.output));
        }
        actual = actual && checked_actual;
        sh39_capture_destroy_owner(reinterpret(ptr byte, &checked));
    }
    if cd_len(native) == 0 { native = cd_native_diagnostics(context, d_buffer_text(build.output), d_buffer_text(build.errors)); }
    if cd_len(native) == 0 { native = cd_native_diagnostics(context, d_buffer_text(ir.output), d_buffer_text(ir.errors)); }
    if cd_len(native) == 0 {
        text mode = "--semantic-flow-safety"; text rule = cd_s(fixture, "diagnostic_rule");
        if starts_with_ascii(rule, 0, "OPENC-NAME-") || starts_with_ascii(rule, 0, "OPENC-CALL-") { mode = "--semantic-resolve"; }
        cd_compiler_command(command, gate.compiler, mode, prepared.native_project);
        Sh39Capture detail = sh39_capture_create(4194304);
        bool detailed = cd_observe(gate, cd_join(context, id, ":rejection-detail"), command, prepared.directory, "", 20000, false, detail);
        if detailed { native = cd_native_diagnostics(context, d_buffer_text(detail.output), d_buffer_text(detail.errors)); }
        sh39_capture_destroy_owner(reinterpret(ptr byte, &detail));
    }
    ptr Sh39CDNode canonical = null; bool cycle = false; usize native_index = 0;
    while native_index < cd_len(native) { cycle = cd_s(cd_at(native, native_index), "rule") == "OPENC-MODULE-CYCLE-001" || cycle; native_index = native_index + 1; }
    if cycle && !prepared.trailer && cd_read(context, prepared.script_source) == "import system.io;\n" {
        canonical = cd_copy(context, native); cd_locate_native(context, canonical, observation_stdout, prepared.native_source, prepared.original_source);
        cd_compiler_command(command, gate.compiler, "--project", prepared.script_project);
        Sh39Capture adapter = sh39_capture_create(4194304);
        bool adapted = cd_observe(gate, cd_join(context, id, ":cycle-adapter-project"), command, prepared.directory, "", 20000, false, adapter);
        ptr Sh39CDNode adapted_records = cd_native_diagnostics(context, d_buffer_text(adapter.output), d_buffer_text(adapter.errors));
        if adapted && cd_len(adapted_records) != 0 {
            native = adapted_records; frontend = true; observation_stdout = cd_slice(context, d_buffer_text(adapter.output), 0, adapter.output.length);
        } else { cd_case_reason(context, row, "native-diagnostic-adapter-observation-unavailable"); }
        sh39_capture_destroy_owner(reinterpret(ptr byte, &adapter));
    }
    text build_stdout = d_buffer_text(build.output); text build_stderr = d_buffer_text(build.errors);
    bool genuine = build.exit_observed && build.exit_code != 0 && (cd_len(native) != 0 || native_contains(build_stdout, "ACCEPTANCE_ERROR") ||
        native_contains(build_stdout, "SEMANTIC_ERROR") || native_contains(build_stdout, "ERROR ") || native_contains(build_stderr, "OPENC-BACKEND-SYNTAX"));
    if !genuine { cd_case_reason(context, row, "native-baseline-did-not-prove-expected-compile-rejection"); }
    if script_out != "" || program_error != "" || cd_len(script_effects) != 0 { cd_case_reason(context, row, "rejected-script-produced-side-effects"); }
    cd_locate_native(context, native, observation_stdout, prepared.native_source, prepared.original_source);
    cd_parser_observations(gate, context, row, native, id, prepared.directory);
    ptr Sh39CDNode script_records = cd_script_diagnostics(context, d_buffer_text(script.errors)); cd_script_source_keys(context, script_records, prepared);
    cd_set(context, row, "script_diagnostics", script_records);
    text native_phase = cd_native_rejection_phase(build_stdout, build_stderr);
    if cd_len(native) != 0 {
        native_phase = "semantic-rejection";
        text first_phase = cd_s(cd_at(native, 0), "phase");
        if frontend && (first_phase == "source" || first_phase == "lexical" || first_phase == "syntax") { native_phase = "syntax-rejection"; }
    }
    cd_puts(context, row, "native_rejection_phase", native_phase);
    if phase != "syntax-rejection" && phase != "semantic-rejection" { cd_case_reason(context, row, "script-did-not-reject-before-execution"); }
    else if native_phase != "unclassified-rejection" && phase != native_phase { cd_case_reason(context, row, "compile-rejection-phase-differs"); }
    ptr Sh39CDNode comparison = cd_diagnostic_comparison(context, native, script_records, cd_s(fixture, "diagnostic_rule"));
    if canonical != null {
        ptr Sh39CDNode normalized = cd_cycle_comparison(context, canonical, native, script_records, prepared.script_source, "import system.io;\n", cd_s(fixture, "diagnostic_rule"));
        comparison = cd_get(normalized, "comparison"); cd_set(context, row, "generated_diagnostic_normalization", cd_get(normalized, "normalization"));
    }
    cd_set(context, row, "diagnostic_comparison", comparison);
    if cd_s(comparison, "status") != "pass" { cd_case_reason(context, row, "diagnostic-identity-source-span-phase-not-proven"); }
    if !actual { cd_case_reason(context, row, "native-project-observation-incomplete"); }
    text status_value = "pass"; if cd_len(cd_get(row, "reasons")) != 0 { status_value = "fail"; } if !genuine { status_value = "baseline-failure"; }
    cd_puts(context, row, "status", status_value); d_buffer_destroy(command);
}
