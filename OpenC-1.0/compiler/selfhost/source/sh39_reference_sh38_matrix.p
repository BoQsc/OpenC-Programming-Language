import system.file;
import system.memory;
import system.text;

unsafe bool sh39_contract38_matrix_protocol() {
    text image = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    text frozen = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb";
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    sh39_qualification_header(report, false);
    d_put(report, ",\"status\":\"PASS\",\"same_binary_orchestration\":true,\"fast_lanes_joined_before_serial\":true,\"passed_gates\":87,\"unsupported_first_party_ports\":0,\"unverified_first_party_ports\":0,\"compiler_sha256\":");
    cli_json_text(report, image); d_put(report, ",\"controller_sha256\":"); cli_json_text(report, image);
    d_put(report, ",\"source_freeze_sha256\":"); cli_json_text(report, frozen); d_put(report, ",\"gates\":[");
    usize index = 0;
    while index < sh39_required_gate_count() {
        if index != 0 { d_put_byte(report, 44); }
        d_put(report, "{\"name\":"); cli_json_text(report, sh39_qualification_gate_name(index));
        d_put(report, ",\"status\":\"PASS\",\"reused_legacy_row\":false,\"compiler_sha256\":"); cli_json_text(report, image);
        d_put(report, ",\"source_fingerprint\":"); cli_json_text(report, frozen); d_put_byte(report, 125); index = index + 1;
    }
    d_put(report, "]}");
    if !report.ok || !sh39_qualification_complete_report(d_buffer_text(report), image, frozen) { return false; }
    Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
    ptr Sh39CDNode original = cd_parse(context, d_buffer_text(report));
    text[11] fields = {"partial", "inventory_only", "same_binary_orchestration", "required_gate_count", "passed_gates", "unsupported_first_party_ports", "unverified_first_party_ports", "compiler_sha256", "controller_sha256", "source_freeze_sha256", "fast_lanes_joined_before_serial"};
    text[11] values = {"true", "true", "false", "86", "86", "1", "1", "null", "null", "null", "false"}; index = 0;
    while index < 11 {
        ptr Sh39CDNode changed = cd_copy(context, original); cd_set(context, changed, fields[index], cd_parse(context, values[index]));
        report.length = 0; cd_emit(changed, report);
        if !context.ok || !report.ok || sh39_qualification_complete_report(d_buffer_text(report), image, frozen) { return false; } index = index + 1;
    }
    usize mutation = 0;
    while mutation < 8 {
        ptr Sh39CDNode changed = cd_copy(context, original); ptr Sh39CDNode rows = cd_get(changed, "gates");
        if mutation == 0 { (*rows).child = (*(*rows).child).next; }
        if mutation == 1 { cd_set(context, cd_at(rows, 1), "name", cd_copy(context, cd_get(cd_at(rows, 0), "name"))); }
        if mutation == 2 { cd_puts(context, cd_at(rows, 0), "status", "FAIL"); }
        if mutation == 3 { cd_putb(context, cd_at(rows, 0), "reused_legacy_row", true); }
        if mutation == 4 { cd_puts(context, cd_at(rows, 0), "compiler_sha256", frozen); }
        if mutation == 5 { cd_puts(context, cd_at(rows, 0), "source_fingerprint", image); }
        if mutation == 6 { cd_set(context, changed, "required_gates", cd_arr(context)); }
        if mutation == 7 { (*cd_at(cd_get(changed, "required_gates"), 0)).value = "wrong-gate"; }
        report.length = 0; cd_emit(changed, report);
        if !context.ok || !report.ok || sh39_qualification_complete_report(d_buffer_text(report), image, frozen) { return false; } mutation = mutation + 1;
    }
    return context.ok;
}

unsafe void sh39_contract38_matrix(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson contract) {
    usize groups = sh39_jfield(contract, 0, "new_groups"); usize count = sh39_jcount(contract, groups);
    bool ordered = contract.ok && count == 10 && sh39_retained_gate_count() == 73 && sh39_required_gate_count() == 87 && sh39_qualification_gate_name(71) == "sh38-contract-tests";
    usize index = 0;
    while ordered && index < count {
        usize entry = sh39_jat(contract, groups, index);
        ordered = sh39_jget(contract, entry, "name") == sh39_qualification_gate_name(61 + index); index = index + 1;
    }
    sh39_contract38_case(gate, "test_complete_retained_matrix_is_extended", ordered && sh39_qualification_inventory_valid());
    sh39_contract38_case(gate, "test_matrix_forwards_machine_specific_network_profile", sh39_contract38_source(gate, "compiler/selfhost/source/sh39_workflow_common.p", "--load-profile=") &&
        sh39_contract38_source(gate, "compiler/selfhost/source/sh39_qualification.p", "options.network_profile") &&
        sh39_contract38_source(gate, "compiler/selfhost/source/sh39_workflow.p", "options.network_profile"));
    sh39_contract38_case(gate, "test_filesystem_is_an_independent_required_guarded_gate", sh39_qualification_family("sh38-filesystem") == 2 &&
        sh39_contract38_source(gate, "compiler/selfhost/source/sh39_files_gate.p", "268435456") && sh39_contract38_source(gate, "compiler/selfhost/source/sh39_files_gate.p", "67108864"));
    sh39_contract38_case(gate, "test_data_gate_uses_exact_frozen_bootstrap_project", sh39_qualification_requires_project("sh38-data") &&
        sh39_contract38_source(gate, "compiler/selfhost/source/sh39_qualification.p", "name, options.source_project, family_report") &&
        sh39_contract38_source(gate, "compiler/selfhost/source/sh39_library_gates_run.p", "batches.runtime_project, directory"));
    text[9] obligations = {"text-builders", "collections", "numeric-roundtrip", "json", "paths-files", "process-streams", "time-deadlines", "encoding-checksums", "limits-cleanup"};
    bool coverage = true; index = 0;
    while index < 9 {
        bool found = false; usize group_index = 0;
        while group_index < count { usize entry = sh39_jat(contract, groups, group_index); found = found || sh39_contract38_has(contract, sh39_jfield(contract, entry, "coverage"), obligations[index]); group_index = group_index + 1; }
        coverage = coverage && found; index = index + 1;
    }
    sh39_contract38_case(gate, "test_coverage_moves_to_owning_tracks_without_dropping_obligations", coverage);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " tool qualify");
    sh39_gate_named(command, "--root=", gate.root); sh39_gate_named(command, "--output=", sh39_reference_path(gate.output, "unported-gate"));
    sh39_gate_named(command, "--gate=", "nonexistent-gate-must-fail");
    DBuffer stdout = d_buffer_create(65536); DBuffer stderr = d_buffer_create(65536);
    bool rejected = sh39_gate_run(gate, "missing-verifier:invocation", command, gate.root, "", 1, 10000, stdout, stderr);
    DBuffer failed = sh39_gate_read(sh39_reference_path(gate.output, "unported-gate/component.json"), 65536);
    sh39_contract38_case(gate, "test_missing_verifier_is_failure_not_skip", rejected && failed.ok && sh39_json_field(d_buffer_text(failed), "status") == "\"FAIL\"" &&
        sh39_json_field(d_buffer_text(failed), "measurement") == "");
    d_buffer_destroy(failed); d_buffer_destroy(command); d_buffer_destroy(stdout); d_buffer_destroy(stderr);
    sh39_contract38_case(gate, "test_missing_acceptance_programs_are_errors", sh39_programs38_missing_inputs(sh39_reference_path(gate.output, "empty-program-root")) == 21 && sh39_programs38_missing_inputs(gate.root) == 0);
    sh39_contract38_case(gate, "test_subset_or_reordered_matrix_cannot_complete", sh39_contract38_matrix_protocol());
    sh39_contract38_case(gate, "test_two_fast_lanes_join_before_serial_and_native_retention",
        sh39_fast_pair_contracts(sh39_reference_path(gate.output, "paired-worker-contract")));
}
