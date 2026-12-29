import system.memory;
import system.text;

unsafe void sh39_release_legacy_test_request(text operation, text intent, text hash, ref DBuffer request) {
    d_put(request, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":"); cli_json_text(request, operation); d_put(request, ",\"intent\":"); cli_json_text(request, intent); d_put(request, ",\"intent_sha256\":"); cli_json_text(request, hash); d_put_byte(request, 125);
}

unsafe bool sh39_release_legacy_test_publication(text output) {
    text source = sh39_library_join(output, "v1-asset-source"); text native_directory = sh39_library_join(output, "v1-native-fixture"); text evidence = sh39_library_join(output, "v1-evidence-fixture");
    text candidate = sh39_library_join(output, "v1-candidate"); text published = sh39_library_join(output, "v1-published");
    text intent = "{\"version\":\"1.0.0\",\"release_scope\":\"windows_x86_64_hosted\",\"status\":\"AUTHORIZED\",\"authorized_by\":\"OpenC project owner\",\"authorized_utc\":\"2026-01-02T03:04:05Z\"}";
    DBuffer bindings = d_buffer_create(1048576); DBuffer errors = d_buffer_create(65536); DBuffer snapshot = d_buffer_create(131072);
    bool valid = sh39_release_assembly_fixture(source, native_directory, evidence) && sh39_release_assemble(source, native_directory, "", candidate, intent, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", bindings, errors) &&
        sh39_release_publish_prepare_at(candidate, published, intent, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "2026-02-03T04:05:06Z", snapshot, errors) && sh39_release_member_count(d_buffer_text(snapshot)) == 15;
    text record_path = sh39_library_join(published, "OpenC-Core-1.0-release-record.json"); DBuffer record = sh39_library_read(record_path, 4194304);
    valid = valid && record.ok && sh39_library_field(d_buffer_text(record), "published_utc") == "2026-02-03T04:05:06Z" && sh39_library_field(sh39_library_raw(d_buffer_text(record), "authorization"), "authorized_utc") == "2026-01-02T03:04:05Z";
    sh28_platform_release_text(record_path); d_buffer_destroy(record); d_buffer_destroy(bindings); d_buffer_destroy(errors); d_buffer_destroy(snapshot);
    sh28_platform_release_text(source); sh28_platform_release_text(native_directory); sh28_platform_release_text(evidence); sh28_platform_release_text(candidate); sh28_platform_release_text(published); return valid;
}

unsafe void sh39_release_legacy_tests(ref Sh39ReferenceGate gate) {
    sh39_gate_assert(gate, "legacy-release-implementation-and-contracts-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_legacy.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_legacy_tests.p"));
    sh39_gate_case(gate, "legacy-compiler-never-receives-newer-no-cache-switch", !sh39_release_bootstrap_no_cache(true, 1) && !sh39_release_bootstrap_no_cache(true, 2) && !sh39_release_bootstrap_no_cache(true, 3) && !sh39_release_bootstrap_no_cache(false, 1) && sh39_release_bootstrap_no_cache(false, 2) && sh39_release_bootstrap_no_cache(false, 3));
    text original_checks = "{\"a\":true,\"b\":true,\"c\":true,\"d\":true,\"e\":true,\"f\":true,\"g\":true,\"h\":true}";
    sh39_gate_case(gate, "legacy-eight-check-native-report-does-not-weaken-new-nine-check-contract", sh39_release_controller_checks(original_checks, 8) && !sh39_release_controller_all_checks(original_checks) && !sh39_release_controller_checks("{\"a\":true}", 8));
    DBuffer request = d_buffer_create(4096); DBuffer changed = d_buffer_create(8192); text hash = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    sh39_release_legacy_test_request("legacy-build", "intent.json", hash, request);
    sh39_gate_case(gate, "legacy-build-strict-four-field-native-admission", request.ok && sh39_release_legacy_shape(d_buffer_text(request)));
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(request), "\"operation\":\"legacy-build\"", "\"operation\":\"validate-legacy-intent\",\"release_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"");
    sh39_gate_case(gate, "legacy-publication-intent-requires-full-explicit-commit", changed.ok && sh39_release_legacy_shape(d_buffer_text(changed)));
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(request), "\"operation\":\"legacy-build\"", "\"operation\":\"legacy-package\",\"release_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"native_release\":\"native-release\"");
    sh39_gate_case(gate, "legacy-package-requires-native-directory-and-full-release-commit", changed.ok && sh39_release_legacy_shape(d_buffer_text(changed)));
    text[5] before = {"\"intent\":\"intent.json\"", "\"intent\":\"intent.json\"", "\"intent_sha256\":\"aaaa", "\"operation\":\"legacy-build\"", "\"operation\":\"legacy-build\""};
    text[5] after = {"\"intent\":\"../intent.json\"", "\"intent\":true", "\"intent_sha256\":\"zzzz", "\"operation\":\"legacy-build\",\"unknown\":0", "\"operation\":\"legacy-build\",\"operation\":\"legacy-build\""};
    bool rejected = true; usize index = 0;
    while index < 5 { changed.length = 0; sh39_library_replace(changed, d_buffer_text(request), before[index], after[index]); rejected = changed.ok && !sh39_release_legacy_shape(d_buffer_text(changed)) && rejected; index = index + 1; }
    sh39_gate_case(gate, "legacy-requests-reject-traversal-types-invalid-pins-unknown-and-duplicate-fields", rejected);
    text repository = sh39_library_join(gate.output, "v1-canonical-repository"); text root = sh39_library_join(repository, "OpenC-1.0");
    bool prepared = cli_release_ensure_directory(root);
    DBuffer observations = d_buffer_create(1048576); DBuffer ignored = d_buffer_create(65536);
    prepared = prepared && sh39_release_intent_git(root, "-c init.defaultBranch=master init --quiet", ignored, observations);
    text intent = "{\"schema\":\"openc.github_release_intent.v1\",\"version\":\"1.0.0\",\"tag\":\"v1.0.0\",\"status\":\"AUTHORIZED\",\"authorized_by\":\"OpenC project owner\",\"authorized_utc\":\"2026-01-02T03:04:05Z\",\"publish_on_push\":true,\"release_scope\":\"windows_x86_64_hosted\",\"expected_compiler_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"bootstrap\":{\"path\":\".github/bootstrap/openc-stage0.exe\",\"role\":\"pinned_previous_openc_compiler_for_bootstrap_continuity\",\"sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"}}";
    text state = "{\"self_hosting\":{\"sh25_acceptance\":{\"status\":\"PASS_COMPLETE\",\"native_compiler_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"open_p0\":0,\"open_p1\":0}}}";
    prepared = prepared && sh39_release_assembly_test_write(root, "intent.json", intent) && sh39_release_assembly_test_write(root, "VERSION", "1.0.0\n") && sh39_release_assembly_test_write(root, "DEVELOPMENT_STATE.json", state);
    DBuffer digest = d_buffer_create(65); text intent_path = sh39_library_join(root, "intent.json"); prepared = prepared && cli_workflow_sha256(intent_path, digest); sh28_platform_release_text(intent_path);
    request.length = 0; sh39_release_legacy_test_request("validate-legacy-intent", "intent.json", d_buffer_text(digest), request);
    DBuffer receipt = d_buffer_create(1048576); text positive = sh39_library_join(gate.output, "v1-intent-positive");
    bool accepted = prepared && request.ok && sh39_release_legacy_request(root, d_buffer_text(request), positive, receipt);
    sh39_gate_case(gate, "actual-canonical-git-v1-owner-VERSION-SH25-and-bootstrap-context", accepted && sh39_library_field(d_buffer_text(receipt), "status") == "PASS" && sh39_library_raw(d_buffer_text(receipt), "publication_attempted") == "false"); sh28_platform_release_text(positive);
    DBuffer loaded = d_buffer_create(1048576); DBuffer bindings = d_buffer_create(65536); DBuffer errors = d_buffer_create(65536);
    bool bound = prepared && sh39_release_legacy_intent(root, d_buffer_text(request), false, loaded, bindings, observations, errors) && sh39_platform_unchanged(bindings);
    text state_path = sh39_library_join(root, "DEVELOPMENT_STATE.json"); changed.length = 0; sh39_library_replace(changed, state, "\"open_p0\":0", "\"open_p0\":1");
    bool mutated = prepared && changed.ok && sh39_library_put_file(state_path, d_buffer_text(changed));
    text negative = sh39_library_join(gate.output, "v1-P0-negative"); receipt.length = 0; bool refused = mutated && !sh39_release_legacy_request(root, d_buffer_text(request), negative, receipt);
    sh39_gate_case(gate, "legacy-open-P0-is-a-real-metadata-admission-failure", refused && sh39_library_field(d_buffer_text(receipt), "status") == "FAIL"); sh28_platform_release_text(negative);
    bool drifted = bound && mutated && !sh39_platform_unchanged(bindings); bool restored = sh39_library_put_file(state_path, state);
    sh39_gate_case(gate, "legacy-source-bindings-detect-and-do-not-hide-state-mutation", drifted && restored && sh39_platform_unchanged(bindings)); sh28_platform_release_text(state_path);
    text version_path = sh39_library_join(root, "VERSION"); bool version_changed = prepared && sh39_library_put_file(version_path, "1.0.1\n");
    negative = sh39_library_join(gate.output, "v1-VERSION-negative"); receipt.length = 0; refused = version_changed && !sh39_release_legacy_request(root, d_buffer_text(request), negative, receipt);
    bool version_restored = sh39_library_put_file(version_path, "1.0.0\n");
    sh39_gate_case(gate, "legacy-canonical-VERSION-mismatch-refused-and-restored", refused && version_restored && sh39_library_field(d_buffer_text(receipt), "status") == "FAIL"); sh28_platform_release_text(negative); sh28_platform_release_text(version_path);
    sh39_gate_case(gate, "legacy-fifteen-file-published-layout-keeps-distinct-owner-and-publication-times", sh39_release_legacy_test_publication(gate.output));
    DBuffer timestamp = d_buffer_create(64); sh39_gate_case(gate, "actual-system-UTC-clock-is-normalized-to-release-Z-format", sh39_release_legacy_clock(timestamp) && sh39_release_utc(d_buffer_text(timestamp))); d_buffer_destroy(timestamp);
    d_buffer_destroy(request); d_buffer_destroy(changed); d_buffer_destroy(observations); d_buffer_destroy(ignored); d_buffer_destroy(digest); d_buffer_destroy(receipt); d_buffer_destroy(loaded); d_buffer_destroy(bindings); d_buffer_destroy(errors);
    sh28_platform_release_text(repository); sh28_platform_release_text(root);
}
