import system.io;
import system.process;
import system.text;

unsafe bool sh39_release_contract_tests(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-release-contracts", false);
    sh39_gate_assert(gate, "embedded-release-contract-implementation-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_contract_tests.p") &&
        sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_contract_runner.p") &&
        sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_archive_contract_tests.p"));
    text names = "evidence\0policy\0io\0local\0set\0command\0inflate\0zip\0intent\0";
    usize[9] required = {47, 44, 10, 48, 39, 15, 79, 41, 27}; usize index = 0;
    while index < 9 {
        text name = sh39_ci_table_value(names, index);
        text inventory = text.concat(text.concat("tests/sh39/release-automation/", name), "-inventory.json");
        if index == 4 { inventory = "tests/sh39/release-automation/set.p"; }
        if index == 8 { inventory = "compiler/selfhost/source/sh39_release_intent_request.p"; }
        sh39_gate_assert(gate, text.concat(name, "-fixture-bound"), sh39_gate_bind(gate, inventory));
        text directory = sh39_reference_path(gate.output, name); i32 result = 1;
        if index == 0 { result = sh39_release_evidence_test_run(compiler, root, directory, false); }
        if index == 1 { result = sh39_release_policy_test_run(compiler, root, directory, false); }
        if index == 2 { result = sh39_release_io_test_run(root, directory, false); }
        if index == 3 { result = sh39_release_local_test_run(compiler, root, directory, false); }
        if index == 4 { result = sh39_release_set_test_run(compiler, root, directory, false); }
        if index == 5 { result = sh39_release_command_test_run(compiler, root, directory, false); }
        if index == 6 { result = sh39_release_inflate_test_run(compiler, root, directory, false); }
        if index == 7 { result = sh39_release_zip_test_run(compiler, root, directory, false); }
        if index == 8 { result = sh39_release_intent_test_run(compiler, root, directory); }
        text filename = sh39_reference_path(directory, "report.json");
        DBuffer component = sh39_library_read(filename, 131072); text observed = d_buffer_text(component);
        text identity_field = "source_and_compiler_unchanged"; if index >= 2 { identity_field = "source_unchanged"; }
        sh39_gate_case(gate, name, result == 0 && component.ok && sh39_library_field(observed, "status") == "PASS" &&
            sh39_library_raw(observed, "admitted") == "true" && sh39_json_integer(observed, "required") == required[index] &&
            sh39_json_integer(observed, "passed") == required[index] && sh39_library_raw(observed, identity_field) == "true");
        d_buffer_destroy(component); sh28_platform_release_text(directory); sh28_platform_release_text(filename); index = index + 1;
    }
    bool passed = sh39_gate_finish(gate, 9, report); sh39_gate_destroy(gate); return passed;
}

unsafe i32 sh39_release_contract_check_command() {
    if process.argument_count() != 4 { io.error("usage: openc tool release-contract-check ROOT FRESH_OUTPUT\n"); return 64; }
    text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3));
    if root == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if output != "" { sh28_platform_release_text(output); } return 64; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(output);
    DBuffer report = d_buffer_create(1048576);
    bool passed = sh39_release_contract_tests(process.executable_path(), root, output, report);
    io.print(d_buffer_text(report)); d_buffer_destroy(report); if passed { return 0; } return 1;
}
