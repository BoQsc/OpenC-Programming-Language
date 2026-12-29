import system.memory;
import system.text;

unsafe ptr Sh39CDNode cd_run_case(ref Sh39ReferenceGate gate, ref Sh39CD context, ptr Sh39CDNode fixture, ptr Sh39CDNode native_contract) {
    ptr Sh39CDNode row = cd_copy(context, fixture); cd_set(context, row, "reasons", cd_arr(context)); cd_puts(context, row, "status", "harness-error");
    text id = cd_s(fixture, "id"); text kind = cd_s(fixture, "kind"); ptr Sh39CDNode contract = cd_named_record(cd_get(native_contract, "results"), "fixture", id);
    if kind == "command" || kind == "record" {
        bool passed = contract != null && cd_truth(cd_get(contract, "passed")); cd_putb(context, row, "native_contract_pass", passed);
        text status_value = "not-a-program"; if !passed { status_value = "fail"; cd_case_reason(context, row, "native-command-record-contract-not-proven"); }
        cd_puts(context, row, "status", status_value); return row;
    }
    if cd_s(fixture, "diagnostic_rule") != "" { cd_set(context, row, "native_catalog_contract", contract); }
    Sh39CDPrepared prepared = cd_prepare_case(gate, context, fixture, row);
    if !prepared.okay { cd_case_reason(context, row, "fixture-preparation-failed"); return row; }
    DBuffer command = d_buffer_create(65536); ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    Sh39Capture built = sh39_capture_create(4194304); ptr byte build_owner = reinterpret(ptr byte, &built); scope sh39_capture_destroy_owner(build_owner);
    cd_case_build_command(command, gate.compiler, prepared, prepared.project_build);
    bool build_observed = cd_observe(gate, cd_join(context, id, ":native-build"), command, prepared.directory, "", 20000, false, built);
    bool fallback = !prepared.project_build && cd_s(fixture, "expected") != "reject" && !prepared.frontend_only && build_observed && built.exit_code != 0;
    Sh39Capture fallback_build = sh39_capture_create(4194304); ptr byte fallback_owner = reinterpret(ptr byte, &fallback_build); scope sh39_capture_destroy_owner(fallback_owner);
    if fallback {
        cd_case_build_command(command, gate.compiler, prepared, true);
        bool retried = cd_observe(gate, cd_join(context, id, ":native-project-fallback"), command, prepared.directory, "", 20000, false, fallback_build);
        cd_puts(context, row, "native_build_mode", "project-fallback-after-file-cli-failure");
        cd_putb(context, row, "fallback_build_observed", retried);
    }
    Sh39Capture observed = sh39_capture_create(4194304); ptr byte ir_owner = reinterpret(ptr byte, &observed); scope sh39_capture_destroy_owner(ir_owner);
    cd_compiler_command(command, gate.compiler, "--semantic-ir-native", prepared.native_project);
    bool ir_observed = cd_observe(gate, cd_join(context, id, ":native-ir"), command, prepared.directory, "", 20000, false, observed);
    cd_ir_observation(context, row, observed);
    bool script_prepared = sh39_gate_write(prepared.script_project, prepared.script_document);
    cd_set(context, row, "script_project", cd_artifact(context, prepared.script_project));
    Sh39Capture evaluated = sh39_capture_create(4194304); ptr byte script_owner = reinterpret(ptr byte, &evaluated); scope sh39_capture_destroy_owner(script_owner);
    cd_compiler_command(command, gate.compiler, "script", prepared.script_source); d_put(command, " --"); cd_case_arguments(command, fixture);
    bool script_observed = false;
    if script_prepared { script_observed = cd_observe(gate, cd_join(context, id, ":script"), command, prepared.script_directory, cd_s(fixture, "stdin"), 10000, false, evaluated); }
    text phase = cd_script_phase(context, d_buffer_text(evaluated.errors), reinterpret(u32, evaluated.exit_code), !script_observed);
    ptr Sh39CDNode result = cd_main_result(context, d_buffer_text(evaluated.output), prepared.marker, prepared.trailer, cd_truth(cd_get(fixture, "terminates_process")), phase, evaluated.exit_code);
    text script_out = cd_s(result, "stdout"); text program_error = cd_program_stderr(context, d_buffer_text(evaluated.errors));
    if phase == "executor-checked-runtime-fault" || phase == "executor-target-fault" { program_error = cd_fault_stderr(context, program_error); cd_putb(context, row, "unhandled_executor_fault", true); }
    ptr Sh39CDNode script_effects = cd_effects(context, prepared.script_directory);
    cd_puts(context, row, "script_phase", phase); cd_set(context, row, "script_main_result", cd_get(result, "return"));
    cd_puts(context, row, "script_program_stdout", script_out); cd_puts(context, row, "script_program_stderr", program_error); cd_set(context, row, "script_effects", script_effects);
    ptr Sh39CDNode native_warnings = cd_warning_diagnostics(context, d_buffer_text(built.errors), prepared.native_source, prepared.original_source, prepared.script_source);
    ptr Sh39CDNode script_warnings = cd_warning_diagnostics(context, d_buffer_text(evaluated.errors), prepared.native_source, prepared.original_source, prepared.script_source);
    text warning_rule = ""; if cd_s(fixture, "expected") == "warning" { warning_rule = cd_s(fixture, "diagnostic_rule"); }
    ptr Sh39CDNode warning_comparison = cd_warning_comparison(context, native_warnings, script_warnings, warning_rule); cd_set(context, row, "warning_comparison", warning_comparison);
    if cd_s(warning_comparison, "status") != "pass" { cd_case_reason(context, row, "warning-identity-source-span-phase-not-proven"); }
    if cd_s(fixture, "expected") == "warning" && (cd_len(native_warnings) == 0 || cd_len(script_warnings) == 0) { cd_case_reason(context, row, "expected-native-or-script-warning-missing"); }
    if !build_observed || !script_observed || !ir_observed { cd_case_reason(context, row, "timeout-or-launch-error"); }
    if !context.ok { return row; }
    if cd_s(fixture, "expected") == "reject" {
        cd_rejection_evidence(gate, context, row, fixture, prepared, built, observed, evaluated, phase, script_out, program_error, script_effects);
    } else if prepared.frontend_only {
        bool accepted = ir_observed && observed.exit_code == 0; cd_putb(context, row, "frontend_acceptance", accepted);
        if !accepted { cd_case_reason(context, row, "native-frontend-did-not-accept"); }
        if phase != "completed" || script_out != "" || program_error != "" || cd_len(script_effects) != 0 { cd_case_reason(context, row, "script-frontend-did-not-accept-declarations-without-effects"); }
        text status_value = "frontend-pass"; if cd_len(cd_get(row, "reasons")) != 0 { status_value = "fail"; } cd_puts(context, row, "status", status_value);
    } else {
        bool produced = built.exit_code == 0; if fallback { produced = fallback_build.exit_code == 0; }
        if !produced || sh39_links_attributes(prepared.binary) == 4294967295 { cd_case_reason(context, row, "native-baseline-unavailable"); cd_puts(context, row, "status", "baseline-failure"); }
        else { cd_set(context, row, "native_generated_artifact", cd_artifact(context, prepared.binary)); cd_positive_evidence(gate, context, row, fixture, prepared, evaluated, phase, script_out, program_error, script_effects, result); }
    }
    if fallback && !prepared.frontend_only {
        cd_puts(context, row, "project_behavior_status", cd_s(row, "status"));
        if cd_s(row, "status") == "pass" { cd_puts(context, row, "status", "fail"); }
        cd_case_reason(context, row, "file-cli-build-failed-project-fallback-attempted");
    }
    if cd_truth(cd_get(fixture, "required_libraries")) && cd_s(row, "status") == "baseline-failure" {
        cd_puts(context, row, "behavior_status", "baseline-failure"); cd_puts(context, row, "status", "coverage-gap"); cd_case_reason(context, row, "published-hosted-library-import-or-lowering-unresolved");
    }
    return row;
}

unsafe ptr Sh39CDNode cd_run_environment_case(ref Sh39ReferenceGate gate, ref Sh39CD context, ptr Sh39CDNode fixture, ptr Sh39CDNode native_contract, text helper) {
    if cd_s(fixture, "id") != "sh37/execution-environment" { return cd_run_case(gate, context, fixture, native_contract); }
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    Sh39FilesEnvironment environment = Sh39FilesEnvironment{helper = d_buffer_create(65536), value = d_buffer_create(65536), missing = d_buffer_create(65536),
        had_helper = false, had_value = false, had_missing = false, active = false};
    bool ready = host.ok && helper != "" && sh39_files_environment_begin(host, helper, environment);
    ptr Sh39CDNode row = cd_obj(context);
    if ready { row = cd_run_case(gate, context, fixture, native_contract); }
    else {
        cd_puts(context, row, "id", cd_s(fixture, "id")); cd_puts(context, row, "status", "harness-error"); cd_set(context, row, "reasons", cd_arr(context));
        cd_case_reason(context, row, "guarded-native-environment-helper-unavailable");
    }
    bool restored = sh39_files_environment_end(host, environment); cd_putb(context, row, "environment_restored", restored);
    if !restored { cd_case_reason(context, row, "process-environment-not-restored"); cd_puts(context, row, "status", "fail"); }
    return row;
}
