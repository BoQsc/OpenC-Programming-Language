import system.io;
import system.text;

unsafe bool sh39_workflow_frozen_ledger_fixture(text rows, usize copied) {
    DBuffer ledger = d_buffer_create(4096);
    d_put(ledger, "{\"schema\":\"openc.sh39.frozen_source.v1\",\"input_roots\":{\"project\":\"C:/fixture\",\"repository-ci\":\"C:/\"},\"inputs\":[");
    d_put(ledger, rows); d_put(ledger, "]}");
    bool passed = ledger.ok && sh39_qualification_frozen_ledger(d_buffer_text(ledger), d_buffer_text(ledger), copied);
    d_buffer_destroy(ledger); return passed;
}

unsafe bool sh39_workflow_frozen_ledger_fixtures() {
    text digest = "96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7";
    DBuffer record = d_buffer_create(1024);
    d_put(record, "{\"input_root\":\"project\",\"path\":\"source/世界🙂.p\",\"bytes\":0,\"sha256\":");
    cli_json_text(record, digest); d_put(record, "}"); text row = d_buffer_text(record);
    bool passed = record.ok && sh39_workflow_frozen_ledger_fixture(row, 1) &&
        !sh39_workflow_frozen_ledger_fixture(row, 0) && !sh39_workflow_frozen_ledger_fixture(row, 2) &&
        !sh39_workflow_frozen_ledger_fixture(row, ~cast(usize, 0)) && !sh39_workflow_frozen_ledger_fixture("", 1) &&
        !sh39_workflow_frozen_ledger_fixture(text.concat(row, text.concat(",", row)), 2);
    text ci = "{\"input_root\":\"repository-ci\",\"path\":\".github/workflows/openc-sh39.yml\",\"bytes\":1,\"sha256\":\"96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7\"}";
    text both = text.concat(row, text.concat(",", ci));
    passed = passed && sh39_workflow_frozen_ledger_fixture(both, 1) && !sh39_workflow_frozen_ledger_fixture(both, 2) &&
        !sh39_workflow_frozen_ledger_fixture(ci, 1) &&
        !sh39_workflow_frozen_ledger_fixture("{\"input_root\":\"foreign\",\"path\":\"source/main.p\",\"bytes\":1,\"sha256\":\"96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7\"}", 1) &&
        !sh39_workflow_frozen_ledger_fixture("{\"input_root\":\"project\",\"path\":\"../main.p\",\"bytes\":1,\"sha256\":\"96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7\"}", 1) &&
        !sh39_workflow_frozen_ledger_fixture("{\"input_root\":\"project\",\"path\":\"source/main.p\",\"bytes\":1,\"sha256\":\"not-a-digest\"}", 1) &&
        !sh39_workflow_frozen_ledger_fixture("{\"input_root\":\"project\",\"path\":\"source/main.p\",\"sha256\":\"96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7\"}", 1) &&
        !sh39_workflow_frozen_ledger_fixture("{\"input_root\":\"project\",\"path\":\"source/main.p\",\"bytes\":4194305,\"sha256\":\"96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7\"}", 1);
    DBuffer ledger = d_buffer_create(4096);
    d_put(ledger, "{\"schema\":\"openc.sh39.frozen_source.v1\",\"input_roots\":{\"project\":\"C:/fixture\",\"repository-ci\":null},\"inputs\":[");
    d_put(ledger, row); d_put(ledger, "]}");
    passed = passed && ledger.ok && !sh39_qualification_frozen_ledger(d_buffer_text(ledger), text.concat(d_buffer_text(ledger), " "), 1) &&
        !sh39_qualification_frozen_ledger("{}", "{}", 1) && !sh39_qualification_frozen_ledger("{", "{", 1) &&
        !sh39_qualification_frozen_inputs("missing", "missing", "{}") &&
        !sh39_qualification_frozen_inputs("missing", "missing", "{\"id\":\"isolated-copy-source-identities\",\"frozen_inputs\":{\"artifact\":\"../project-inputs.bin\"}}");
    d_buffer_destroy(ledger); d_buffer_destroy(record); return passed;
}

unsafe bool sh39_workflow_memory_eight_fixtures() {
    usize mutation = 0;
    while mutation < 15 {
        DBuffer report = d_buffer_create(4096);
        d_put(report, "{\"memory_contract_cases\":"); usize cases = 8; if mutation == 1 { cases = 7; } d_put_usize(report, cases);
        d_put(report, ",\"memory_contract_passed\":"); native_put_bool(report, mutation != 12);
        d_put(report, ",\"live_graph_passed\":"); native_put_bool(report, mutation != 13);
        if mutation != 14 {
            d_put(report, ",\"live_graph_contract\":{\"complete\":"); native_put_bool(report, mutation != 6);
            d_put(report, ",\"exit_code\":"); usize code = 0; if mutation == 5 { code = 1; } d_put_usize(report, code);
            if mutation != 3 {
                text protocol = "native-live-validation-12-memory-8-ok\n";
                if mutation == 2 { protocol = "native-live-validation-12-memory-7-ok\n"; }
                d_put(report, ",\"stdout\":"); cli_json_text(report, protocol);
            }
            d_put(report, ",\"stderr\":"); text errors = ""; if mutation == 4 { errors = "unexpected\n"; } cli_json_text(report, errors);
            d_put(report, ",\"peak_private_bytes\":"); usize private_bytes = 100; if mutation == 7 { private_bytes = 268435457; } d_put_usize(report, private_bytes);
            d_put(report, ",\"peak_job_private_bytes\":"); usize job = 100; if mutation == 8 { job = 268435457; } d_put_usize(report, job);
            d_put(report, ",\"peak_working_set_bytes\":"); usize working_set = 100; if mutation == 9 { working_set = 67108865; } d_put_usize(report, working_set);
            d_put(report, ",\"elapsed_ticks\":"); usize ticks = 1; if mutation == 10 { ticks = 0; } d_put_usize(report, ticks);
            d_put(report, ",\"ticks_per_second\":"); usize frequency = 1000; if mutation == 11 { frequency = 0; } d_put_usize(report, frequency); d_put(report, "}");
        }
        d_put(report, "}"); bool accepted = report.ok && sh39_json_valid(d_buffer_text(report)) && sh39_qualification_memory_report(d_buffer_text(report));
        d_buffer_destroy(report); if accepted != (mutation == 0) { return false; } mutation = mutation + 1;
    }
    return true;
}

unsafe bool sh39_workflow_routed_inventory_fixtures() {
    usize index = 0; usize available = 0;
    while index < sh39_required_gate_count() {
        text name = sh39_qualification_gate_name(index); usize family = sh39_qualification_family(name);
        if family != 0 && !sh39_qualification_native_port(index) { return false; }
        if sh39_qualification_native_port(index) {
            if sh39_qualification_blocker(index) != "" || !sh39_qualification_component_port(index) { return false; }
            available = available + 1;
        }
        index = index + 1;
    }
    if available < 81 || sh39_qualification_family("unregistered-placeholder") != 0 || sh39_qualification_native_port(index) { return false; }
    if sh39_qualification_family("windows-backend") != 21 || sh39_qualification_family("sh39-ci-controller") != 22 ||
        sh39_qualification_family("generated-reference") != 18 || sh39_qualification_family("script-cli") != 7 { return false; }
    index = 0;
    while index < 19 {
        text name = sh39_script_cli_name(index); if name == "" { return false; }
        usize previous = 0; while previous < index { if sh39_script_cli_name(previous) == name { return false; } previous = previous + 1; }
        index = index + 1;
    }
    return sh39_script_cli_name(19) == "" && sh39_retained_gate_count("script-cli") == 22 && sh39_qualification_ci_exit_contract();
}

unsafe i32 sh39_workflow_fixture_main() {
    if !sh39_controller_contract_tests() { io.error("controller JSON/path/digest negatives failed\n"); return 1; }
    if !sh39_qualification_inventory_valid() { io.error("canonical retained matrix failed\n"); return 2; }
    if sh39_retained_gate_count() != 73 || sh39_required_gate_count() != 87 { return 3; }
    if sh39_qualification_native_port(sh39_required_gate_count()) { return 4; }
    if sh39_qualification_gate_name(sh39_required_gate_count()) != "" { return 5; }
    if sh39_native_record_valid("{\"status\":\"PASS\",\"python_invoked\":false}") { return 6; }
    if sh39_measurement_valid("{\"guard_succeeded\":true,\"peak_private_bytes\":1}") { return 7; }
    if sh39_bootstrap_proof_rows("[]", "missing", "missing", "missing") { return 8; }
    if sh39_conformance_report_valid("{\"total\":278,\"passed\":278,\"failed\":0,\"infrastructure_failures\":0,\"results\":[]}") { return 9; }
    if sh39_audit_report_valid("{\"schema\":\"openc.native_pe_coff_audit.v1\",\"status\":\"PASS\",\"checks_passed\":40,\"checks_total\":40,\"checks\":{}}", false) { return 10; }
    if sh39_audit_check_name(false, 39) != "no_external_build_tools" || sh39_audit_check_name(true, 32) != "no_external_build_tools" { return 11; }
    DBuffer name = d_buffer_create(16); d_put(name, "alpha");
    text first_path = sh39_workflow_join("root", d_buffer_text(name));
    name.length = 0; d_put(name, "omega");
    text second_path = sh39_workflow_join("root", d_buffer_text(name));
    bool paths_correct = first_path == "root/alpha" && second_path == "root/omega";
    sh28_platform_release_text(first_path); sh28_platform_release_text(second_path); d_buffer_destroy(name);
    if !paths_correct { return 12; }
    DBuffer decoded = d_buffer_create(64);
    bool unicode_correct = sh39_json_string("\"\\ud83c\\udf0d\"", decoded) && d_buffer_text(decoded) == "🌍";
    bool surrogate_rejected = !sh39_json_string("\"\\ud83c\"", decoded) && !sh39_json_string("\"\\udf0d\"", decoded);
    d_buffer_destroy(decoded);
    if !unicode_correct || !surrogate_rejected { return 13; }
    if sh39_qualification_family("native-semantics") != 5 || sh39_qualification_family("native-outputs") != 5 ||
        sh39_native_gate_count("native-semantics") != 45 || sh39_native_gate_count("native-outputs") != 14 ||
        !sh39_qualification_component_port(7) || !sh39_qualification_component_port(8) ||
        !sh39_qualification_native_port(7) || !sh39_qualification_native_port(8) { return 14; }
    Sh39Measurement measurement = Sh39Measurement{guarded = false, exit_observed = false, status_code = -1, exit_code = 0,
        private_bytes = 0, working_set_bytes = 0, elapsed_milliseconds = 0, output = ""};
    DBuffer measured = d_buffer_create(4096); sh39_measurement_json(measured, measurement);
    bool unknown_exit = sh39_json_field(d_buffer_text(measured), "exit_code") == "null" &&
        sh39_json_field(d_buffer_text(measured), "status_code") == "-1" && !sh39_measurement_valid(d_buffer_text(measured));
    measured.length = 0; measurement.exit_observed = true; measurement.exit_code = -2147483647 - 1;
    sh39_measurement_json(measured, measurement);
    bool signed_exit = sh39_json_field(d_buffer_text(measured), "exit_code") == "-2147483648";
    d_buffer_destroy(measured);
    if !unknown_exit || !signed_exit { return 15; }
    if !sh39_workflow_qualification_profile_contract_tests() { return 16; }
    if sh39_qualification_family("reference-examples") != 18 || sh39_qualification_family("sh39-generator-freshness") != 18 ||
        sh39_qualification_family("sh39-source-registration") != 18 || !sh39_qualification_component_port(59) ||
        !sh39_qualification_component_port(81) || !sh39_qualification_component_port(82) ||
        !sh39_qualification_native_port(59) || !sh39_qualification_native_port(81) || !sh39_qualification_native_port(82) { return 17; }
    if !sh39_workflow_frozen_ledger_fixtures() { return 18; }
    if sh39_qualification_reference_case("sh39-generator-freshness", 0) != "assets-full-check" ||
        sh39_qualification_reference_case("sh39-generator-freshness", 9) != "register-negative-drift" ||
        sh39_qualification_reference_case("sh39-source-registration", 0) != "all-compiler-source-units-registered" ||
        sh39_qualification_reference_case("sh39-source-registration", 9) != "missing-sdk-source-rejected" ||
        sh39_qualification_reference_case("sh39-source-registration", 10) != "" ||
        sh39_qualification_reference_case("unknown", 0) != "" { return 19; }
    if !sh39_workflow_memory_eight_fixtures() { return 20; }
    if !sh39_workflow_routed_inventory_fixtures() { return 21; }
    io.println("sh39-workflow-contract-ok");
    return 0;
}
