import system.memory;
import system.text;

unsafe void sh39_contract38_diagnostics(ref Sh39ReferenceGate gate) {
    text invalid_fixture = "{\"kind\":\"compile-error\",\"stdout\":\"\",\"diagnostics\":[\"unknown\",\"bad_call\"]}";
    sh39_contract38_case(gate, "test_internal_bridge_error_never_counts_as_useful",
        !sh39_scripting_diagnostics(invalid_fixture, "task.p:1:2: error[SH28-BRIDGE]: unknown bad_call missing runtime bridge", "bad_call();", "task.p", "native-script"));
    text valid_diagnostic = "task.p:1:2: error[OPENC-NAME-UNKNOWN-001]: unknown function bad_call\n";
    sh39_contract38_case(gate, "test_diagnostics_need_user_location_and_explanation",
        sh39_scripting_diagnostics(invalid_fixture, valid_diagnostic, "bad_call();", "task.p", "native-script") &&
        !sh39_scripting_diagnostics(invalid_fixture, "unknown bad_call", "bad_call();", "task.p", "native-script") &&
        !sh39_scripting_diagnostics(invalid_fixture, "task.p:1:2: unrelated error", "bad_call();", "task.p", "native-script"));
    text runtime_fixture = "{\"kind\":\"runtime-error\",\"source\":\"println(read(\\\"missing.txt\\\"));\",\"native_callsite\":\"read(\",\"diagnostics\":[\"read\"]}";
    text source = "println(read(\"missing.txt\"));"; text source_path = sh39_reference_path(gate.output, "task.p");
    text prefix = "error: read failed\n  at @openc/system.script/script.p:33:5\n";
    DBuffer location = d_buffer_create(32768); sh39_scripting_windows_path(location, source_path);
    DBuffer trace = d_buffer_create(65536); d_put(trace, prefix); d_put(trace, "called from "); d_put(trace, d_buffer_text(location)); d_put(trace, ":1:9\n  | "); d_put(trace, source); d_put(trace, "\n");
    bool callsite = sh39_scripting_diagnostics(runtime_fixture, d_buffer_text(trace), source, source_path, "native-script") &&
        !sh39_scripting_diagnostics(runtime_fixture, prefix, source, source_path, "native-script");
    usize variant = 0;
    while variant < 3 {
        DBuffer changed = d_buffer_create(65536); d_put(changed, prefix);
        if variant == 1 { d_put(changed, "  at "); } else { d_put(changed, "called from "); }
        d_put(changed, d_buffer_text(location)); if variant == 0 { d_put(changed, ":1:1\n"); } else { d_put(changed, ":1:9\n"); }
        d_put(changed, "  | "); if variant == 2 { d_put(changed, "SDK source, not the user"); } else { d_put(changed, source); } d_put(changed, "\n");
        callsite = !sh39_scripting_diagnostics(runtime_fixture, d_buffer_text(changed), source, source_path, "native-script") && callsite;
        d_buffer_destroy(changed); variant = variant + 1;
    }
    sh39_contract38_case(gate, "test_native_failure_requires_actual_callsite_and_excerpt", callsite); d_buffer_destroy(trace); d_buffer_destroy(location);
    Sh39ReferenceJson fixtures = sh39_contract38_read(gate, "proposals/0002-friendly-scripting/fixtures/scripting.json");
    text[7] failures = {"input-eof", "input-line-limit", "input-invalid-utf8", "failure-cleanup", "failure-cleanup-lifo", "failed-argument-no-partial-output", "failed-write-cleanup"};
    bool boundaries = fixtures.ok; usize index = 0;
    while index < 7 {
        usize fixture = sh39_contract38_fixture(fixtures, failures[index]); index = index + 1;
        text call = sh39_jget(fixtures, fixture, "native_callsite");
        boundaries = boundaries && call != "" && native_contains(sh39_jget(fixtures, fixture, "source"), call) && sh39_jget(fixtures, fixture, "kind") == "runtime-error";
    }
    usize unsafe_fixture = sh39_contract38_fixture(fixtures, "unsafe-call-needs-explicit-region");
    usize core_fixture = sh39_contract38_fixture(fixtures, "core-tooling-name-no-privilege");
    boundaries = boundaries && sh39_contract38_modes(fixtures, unsafe_fixture) == 3 && sh39_contract38_mode(fixtures, core_fixture, 0) == "core" && sh39_jget(fixtures, core_fixture, "kind") == "compile-error";
    sh39_contract38_case(gate, "test_checked_failure_and_unsafe_boundaries_remain_mandatory", boundaries);
    text[3] identities = {"core-tooling-name-no-privilege", "core-assignment-actionable-diagnostic", "core-index-actionable-diagnostic"};
    text[3] reasons = {"functions/unsafe_call", "value_type", "index_base_type"};
    text[3] explanations = {"explicit unsafe block", "destination type", "array or slice"}; bool actionable = fixtures.ok; index = 0;
    while index < 3 {
        usize fixture = sh39_contract38_fixture(fixtures, identities[index]); usize patterns = sh39_jfield(fixtures, fixture, "diagnostics");
        bool reason = false; bool explanation = false; usize pattern = 0;
        while pattern < sh39_jcount(fixtures, patterns) {
            text value = sh39_jstr(fixtures, sh39_jat(fixtures, patterns, pattern)); pattern = pattern + 1;
            reason = reason || native_contains(value, reasons[index]); explanation = explanation || native_contains(value, explanations[index]);
        }
        actionable = actionable && reason && explanation && sh39_contract38_mode(fixtures, fixture, 0) == "core" &&
            sh39_jget(fixtures, fixture, "kind") == "compile-error" && sh39_jraw(fixtures, sh39_jfield(fixtures, fixture, "minimal_project")) == "true";
        index = index + 1;
    }
    sh39_contract38_case(gate, "test_actionable_core_diagnostics_keep_machine_reasons", actionable); sh39_jdestroy(fixtures);
    bool shared = sh39_contract38_before(gate, "compiler/selfhost/source/acceptance_driver_source.p", "sh38_script_tooling_entry(context)", "acceptance_mask_external_declarations(context)");
    text[3] callers = {"acceptance_driver_project.p", "backend_c_project_source.p", "sh28_eval_compile.p"}; index = 0;
    while index < 3 { shared = sh39_contract38_source(gate, text.concat("compiler/selfhost/source/", callers[index]), "acceptance_validate_context(context, timings)") && shared; index = index + 1; }
    shared = shared && sh39_contract38_source(gate, "compiler/selfhost/source/backend_emit.p", "sh38_native_flow_diagnostics(project_source, project_root, source_data, sources.length, error_data, errors)") &&
        sh39_contract38_source(gate, "compiler/selfhost/source/backend_emit.p", "flow_emit_errors(module_data, modules, error_data, errors)") &&
        sh39_contract38_before(gate, "compiler/selfhost/source/backend_native_image.p", "sh38_native_unresolved_target(context, target)", "error[OPENC-NATIVE-LINK-DETAIL]") &&
        sh39_contract38_source(gate, "compiler/selfhost/source/acceptance_functions.p", "read_record_field(context.symbol_data, function_symbol, 1) == context.source_record");
    sh39_contract38_case(gate, "test_native_entry_metadata_and_unsafe_diagnostics_use_shared_validation", shared);
    bool accepted = sh39_scripting_compile_rejected(invalid_fixture, "bad_call();", "task.p", "native-script", true, 1, false, true, "", valid_diagnostic);
    sh39_contract38_case(gate, "test_compile_failure_cannot_leave_native_artifact", accepted &&
        !sh39_scripting_compile_rejected(invalid_fixture, "bad_call();", "task.p", "native-script", true, 1, true, true, "", valid_diagnostic));
    sh39_contract38_case(gate, "test_compile_failure_cannot_execute_file_effect", accepted &&
        !sh39_scripting_compile_rejected(invalid_fixture, "bad_call();", "task.p", "native-script", true, 1, false, false, "", valid_diagnostic));
    text quoted = "task.p:1:2: unknown function bad_call\n  | println(\"MUST_NOT_RUN\"); bad_call();\n";
    sh39_contract38_case(gate, "test_native_error_source_excerpt_is_not_a_user_output_effect",
        sh39_scripting_compile_rejected(invalid_fixture, "bad_call();", "task.p", "native-script", true, 1, false, true, "", quoted) &&
        !sh39_scripting_compile_rejected(invalid_fixture, "bad_call();", "task.p", "native-script", true, 1, false, true, "MUST_NOT_RUN\n", quoted) &&
        !sh39_scripting_compile_rejected(invalid_fixture, "bad_call();", "task.p", "native-script", true, 1, false, true, "unanticipated output\n", quoted) &&
        !sh39_scripting_compile_rejected(invalid_fixture, "bad_call();", "task.p", "native-script", false, 1, false, true, "", quoted));
    DBuffer program = d_buffer_create(32768);
    bool built = sh39_gate_prepare(gate, "contract-prompt", "tests/sh39/host/prompt.p", "", false, false, false, false, program);
    Sh28Host host = sh39_scripting_host(); DBuffer command = d_buffer_create(32768); d_put(command, d_buffer_text(program));
    DBuffer input = d_buffer_create(32); d_put(input, "accepted\n");
    Sh39ScriptObservation observed = sh39_scripting_observe_prompt(host, d_buffer_text(command), sh39_reference_path(gate.output, "contract-prompt"), "prompt", input, "Name: ", 3000);
    bool prompt = built && command.ok && observed.guarded && observed.exit_observed && observed.exit_code == 0 && observed.prompt_observed &&
        d_buffer_text(observed.stdout) == "Name: accepted\n" && observed.stderr.length == 0;
    sh39_gate_row_begin(gate, "contract-prompt:observation", prompt); d_put(gate.rows, ",\"observation\":");
    sh39_scripting_put_observation(gate.rows, d_buffer_text(command), observed); d_put_byte(gate.rows, 125);
    sh39_contract38_case(gate, "test_prompt_is_observed_before_sending_input", prompt);
    sh39_scripting_observation_free(observed); sh28_host_free(host); d_buffer_destroy(command); d_buffer_destroy(program); d_buffer_destroy(input);
}
