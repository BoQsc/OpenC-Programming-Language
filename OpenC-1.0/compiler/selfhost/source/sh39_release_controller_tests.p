import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_release_controller_test_request() {
    return "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"candidate\",\"intent\":\"intent.json\",\"intent_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"qualification_sha256\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\",\"verification_root\":\".\",\"authenticated\":false}";
}

unsafe bool sh39_release_controller_test_payload(bool reverse, ref DBuffer payload) {
    DBuffer snapshot = d_buffer_create(32768); d_put_byte(snapshot, 123); usize index = 0;
    while index < 15 {
        usize selected = index; if reverse { selected = 14 - index; } if index != 0 { d_put_byte(snapshot, 44); }
        cli_json_text(snapshot, sh39_release_asset_name(selected, "1.0.0")); d_put(snapshot, ":{\"sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"bytes\":7}"); index = index + 1;
    }
    d_put_byte(snapshot, 125); bool valid = snapshot.ok && sh39_release_controller_payload(d_buffer_text(snapshot), payload); d_buffer_destroy(snapshot); return valid;
}

unsafe bool sh39_release_controller_asset_inventory(text output) {
    text fixture = sh39_library_join(output, "asset-map-source"); text work = sh39_library_join(output, "asset-map-work"); text evidence = sh39_library_join(output, "asset-map-evidence"); text native_directory = sh39_library_join(work, "native-release");
    scope sh28_platform_release_text(fixture); scope sh28_platform_release_text(work); scope sh28_platform_release_text(evidence); scope sh28_platform_release_text(native_directory);
    DBuffer snapshot = d_buffer_create(131072); DBuffer payload = d_buffer_create(131072); DBuffer errors = d_buffer_create(65536);
    bool prepared = sh39_release_assembly_fixture(fixture, native_directory, evidence);
    bool valid = prepared && sh39_release_candidate_assets(fixture, work, evidence, "{\"version\":\"1.0.1\",\"release_scope\":\"windows_x86_64_hosted\"}", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", snapshot, errors) &&
        sh39_release_member_count(d_buffer_text(snapshot)) == 16 && sh39_library_raw(d_buffer_text(snapshot), "OpenC-Core-1.0-release-record.json") != "" &&
        sh39_release_controller_payload(d_buffer_text(snapshot), payload) && sh39_release_member_count(d_buffer_text(payload)) == 15 && sh39_library_raw(d_buffer_text(payload), "OpenC-Core-1.0-release-record.json") == "";
    d_buffer_destroy(snapshot); d_buffer_destroy(payload); d_buffer_destroy(errors); return valid;
}

unsafe bool sh39_release_controller_tests(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-release-controller-contracts", false);
    sh39_gate_assert(gate, "controller-implementation-and-contracts-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_controller.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_controller_integer.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_controller_tests.p"));
    text request = sh39_release_controller_test_request();
    sh39_gate_case(gate, "candidate-seven-fields-native-admission", sh39_release_candidate_shape(request));
    DBuffer changed = d_buffer_create(32768); sh39_library_replace(changed, request, "\"authenticated\":false", "\"authenticated\":\"false\"");
    sh39_gate_case(gate, "candidate-refuses-string-boolean", changed.ok && !sh39_release_candidate_shape(d_buffer_text(changed)));
    changed.length = 0; sh39_library_replace(changed, request, "\"operation\":\"candidate\"", "\"operation\":\"publish\"");
    sh39_gate_case(gate, "candidate-cannot-admit-publication", changed.ok && !sh39_release_candidate_shape(d_buffer_text(changed)));
    changed.length = 0; sh39_library_replace(changed, request, "\"authenticated\":false", "\"authenticated\":false,\"unknown\":0");
    sh39_gate_case(gate, "candidate-refuses-unknown-fields", changed.ok && !sh39_release_candidate_shape(d_buffer_text(changed)));
    changed.length = 0; sh39_library_replace(changed, request, "\"authenticated\":false", "\"authenticated\":false,\"authenticated\":false");
    sh39_gate_case(gate, "candidate-refuses-duplicate-fields", changed.ok && !sh39_release_candidate_shape(d_buffer_text(changed)));
    DBuffer checks = d_buffer_create(4096); d_put_byte(checks, 123); usize index = 0;
    while index < 9 { if index != 0 { d_put_byte(checks, 44); } d_put(checks, "\"case-"); d_put_usize(checks, index); d_put(checks, "\":true"); index = index + 1; } d_put_byte(checks, 125);
    sh39_gate_case(gate, "all-nine-native-release-checks-required", checks.ok && sh39_release_controller_all_checks(d_buffer_text(checks)));
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(checks), "\"case-0\":true", "\"case-0\":false");
    sh39_gate_case(gate, "native-release-false-check-rejected", changed.ok && !sh39_release_controller_all_checks(d_buffer_text(changed)));
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(checks), "\"case-0\":true", "\"case-0\":\"true\"");
    sh39_gate_case(gate, "native-release-string-true-rejected", changed.ok && !sh39_release_controller_all_checks(d_buffer_text(changed)));
    sh39_gate_case(gate, "native-release-missing-count-rejected", !sh39_release_controller_all_checks("{\"one\":true}"));
    DBuffer first = d_buffer_create(32768); DBuffer second = d_buffer_create(32768);
    bool canonical = sh39_release_controller_test_payload(false, first) && sh39_release_controller_test_payload(true, second) && sh39_library_same(first, second);
    sh39_gate_case(gate, "payload-canonicalizes-permutations-and-nested-field-order", canonical && sh39_release_member_count(d_buffer_text(first)) == 14);
    sh39_gate_case(gate, "payload-excludes-record-from-owner-manifest", canonical && sh39_library_raw(d_buffer_text(first), "OpenC-Core-1.0-release-record.json") == "");
    text local = sh39_release_controller_path(root, "."); text unc = sh39_release_controller_path(root, "\\\\untrusted-host\\share");
    sh39_gate_case(gate, "declared-local-paths-without-UNC-credential-probes", local != "" && unc == "" && read_usize(reinterpret(ptr byte, &unc), 0) == 0); sh28_platform_release_text(local); sh28_platform_release_text(unc);
    DBuffer command = d_buffer_create(32768); DBuffer observations = d_buffer_create(1048576); sh39_host_quote(command, compiler); d_put(command, " tool size");
    text passed_path = sh39_library_join(output, "actual-success.json"); scope sh28_platform_release_text(passed_path);
    bool executed = sh39_release_controller_run(root, command, passed_path, false, observations); DBuffer passed = sh39_library_read(passed_path, 1048576);
    sh39_gate_case(gate, "actual-same-image-guarded-command-and-receipt", executed && passed.ok && sh39_library_field(d_buffer_text(passed), "status") == "PASS" && sh39_json_integer(sh39_library_raw(d_buffer_text(passed), "measurement"), "exit_code") == 0);
    command.length = 0; sh39_host_quote(command, compiler); d_put(command, " tool deliberately-unknown-controller-regression");
    text failed_path = sh39_library_join(output, "actual-failure.json"); scope sh28_platform_release_text(failed_path);
    bool failed = !sh39_release_controller_run(root, command, failed_path, false, observations); DBuffer rejected = sh39_library_read(failed_path, 1048576);
    sh39_gate_case(gate, "actual-nonzero-command-keeps-failure-measurement", failed && rejected.ok && sh39_library_field(d_buffer_text(rejected), "status") == "FAIL" && sh39_json_integer(sh39_library_raw(d_buffer_text(rejected), "measurement"), "exit_code") == 64);
    DBuffer candidate = d_buffer_create(1048576); text rejected_directory = sh39_library_join(output, "rejected-candidate"); text fixture_root = sh39_library_join(output, "empty-source-root");
    scope sh28_platform_release_text(rejected_directory); scope sh28_platform_release_text(fixture_root);
    bool prepared = sh39_library_mkdir(fixture_root); bool refused = prepared && !sh39_release_candidate_request(fixture_root, request, rejected_directory, candidate);
    text receipt_path = sh39_library_join(rejected_directory, "release-receipt.json"); DBuffer retained = sh39_library_read(receipt_path, 1048576); sh28_platform_release_text(receipt_path);
    sh39_gate_case(gate, "candidate-input-pin-failure-stops-before-network-or-compilation", refused && retained.ok && sh39_library_field(d_buffer_text(candidate), "status") == "FAIL" && sh39_library_field(d_buffer_text(candidate), "phase") == "input-pins" && sh39_library_raw(d_buffer_text(candidate), "commands") == "[]" && sh39_library_raw(d_buffer_text(candidate), "publication_attempted") == "false" && sh39_library_raw(d_buffer_text(candidate), "release_authorized") == "false");
    d_buffer_destroy(retained); d_buffer_destroy(candidate); d_buffer_destroy(passed); d_buffer_destroy(rejected); d_buffer_destroy(command); d_buffer_destroy(observations);
    d_buffer_destroy(changed); d_buffer_destroy(checks); d_buffer_destroy(first); d_buffer_destroy(second);
    sh39_release_approved_tests(gate);
    sh39_release_publish_tests(gate);
    sh39_gate_case(gate, "candidate-retains-sixteen-asset-records-and-separate-fifteen-item-owner-manifest", sh39_release_controller_asset_inventory(output));
    sh39_release_legacy_tests(gate);
    bool complete = sh39_gate_finish(gate, 46, report); sh39_gate_destroy(gate); return complete;
}

unsafe i32 sh39_release_controller_check_command() {
    if process.argument_count() != 4 { io.error("usage: openc tool release-controller-check ROOT FRESH_OUTPUT\n"); return 64; }
    text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3));
    if root == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if output != "" { sh28_platform_release_text(output); } return 64; }
    DBuffer report = d_buffer_create(1048576); bool passed = root != "" && output != "" && sh39_release_controller_tests(process.executable_path(), root, output, report);
    io.print(d_buffer_text(report)); d_buffer_destroy(report); sh28_platform_release_text(root); sh28_platform_release_text(output); if passed { return 0; } return 1;
}
