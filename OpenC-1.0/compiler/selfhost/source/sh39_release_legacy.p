import system.memory;
import system.process;
import system.text;

unsafe bool sh39_release_legacy_intent(text root, text request, bool publication, ref DBuffer intent, ref DBuffer bindings, ref DBuffer observations, ref DBuffer errors) {
    text relative = sh39_library_field(request, "intent"); text expected = sh39_library_field(request, "intent_sha256");
    if !sh39_release_relative(relative) || !sh39_digest_valid(expected) { return false; }
    text filename = sh39_release_input(root, relative); DBuffer loaded = sh39_library_read(filename, 1048576);
    bool valid = loaded.ok && sh39_library_hash(filename, expected) && sh39_library_hash_input(filename, 1048576, bindings); sh28_platform_release_text(filename);
    if valid { d_put(intent, d_buffer_text(loaded)); } d_buffer_destroy(loaded);
    text version_path = sh39_library_join(root, "VERSION"); text state_path = sh39_library_join(root, "DEVELOPMENT_STATE.json");
    DBuffer version = sh39_library_read(version_path, 4096); DBuffer state = sh39_library_read(state_path, 8388608);
    DBuffer repository = d_buffer_create(32768); DBuffer master = d_buffer_create(128); DBuffer head = d_buffer_create(128);
    valid = valid && intent.ok && version.ok && state.ok && sh39_release_object(d_buffer_text(state), "", 0) && sh39_library_hash_input(version_path, 4096, bindings) && sh39_library_hash_input(state_path, 8388608, bindings) &&
        sh39_release_intent_git(root, "rev-parse --show-toplevel", repository, observations) && sh39_release_intent_product_root(root, sh39_retained_trim(d_buffer_text(repository)));
    text commit = "";
    if valid && publication {
        commit = sh39_library_field(request, "release_commit");
        valid = sh39_release_hex(commit, 40) && sh39_release_intent_git(root, "rev-parse --verify HEAD", head, observations) && sh39_retained_trim(d_buffer_text(head)) == commit && sh39_release_intent_git(root, "rev-parse --verify origin/master", master, observations);
    }
    if valid {
        Sh39ReleaseContext context = Sh39ReleaseContext{version = sh39_retained_trim(d_buffer_text(version)), source_commit = "", release_commit = commit, master_commit = sh39_retained_trim(d_buffer_text(master)), compiler_hash = "", corpus_hash = "", function_scale_hash = "", file_scale_hash = "", changes = "", prior_schema = "", schema = ""};
        valid = sh39_release_intent_v1(d_buffer_text(intent), d_buffer_text(state), context, errors);
    }
    d_buffer_destroy(version); d_buffer_destroy(state); d_buffer_destroy(repository); d_buffer_destroy(master); d_buffer_destroy(head); sh28_platform_release_text(version_path); sh28_platform_release_text(state_path);
    return sh39_release_issue(valid, "legacy release requires actual canonical VERSION, SH25 acceptance, bootstrap continuity and owner intent", errors);
}

unsafe bool sh39_release_legacy_assembly_unchanged(text bindings) {
    DBuffer array = d_buffer_create(text.byte_length(bindings) + 3); d_put_byte(array, 91); d_put(array, bindings); d_put_byte(array, 93);
    bool valid = array.ok && sh39_release_assembly_unchanged(d_buffer_text(array)); d_buffer_destroy(array); return valid;
}

unsafe bool sh39_release_legacy_reports(text directory, text intent, ref DBuffer errors) {
    text release_path = sh39_library_join(directory, "native-release-result.json"); text final_path = sh39_library_join(directory, "relocated-finalization-audit.json");
    text conformance_path = sh39_library_join(directory, "relocated-conformance.json"); text contract_path = sh39_library_join(directory, "relocated-contract-audit.json");
    DBuffer release = sh39_library_read(release_path, 4194304); DBuffer finalization = sh39_library_read(final_path, 4194304); DBuffer conformance = sh39_library_read(conformance_path, 4194304); DBuffer contract = sh39_library_read(contract_path, 4194304);
    bool valid = release.ok && finalization.ok && conformance.ok && contract.ok && sh39_library_field(d_buffer_text(release), "status") == "PASS" &&
        sh39_release_controller_checks(sh39_library_raw(d_buffer_text(release), "checks"), 8) &&
        sh39_library_field(sh39_library_raw(d_buffer_text(release), "hashes"), "compiler") == sh39_library_field(intent, "expected_compiler_sha256") &&
        sh39_library_field(d_buffer_text(finalization), "status") == "PASS" && sh39_json_integer(d_buffer_text(conformance), "passed") == 278 && sh39_json_integer(d_buffer_text(conformance), "total") == 278 && sh39_library_raw(d_buffer_text(conformance), "failed") == "0" && sh39_library_field(d_buffer_text(contract), "status") == "PASS";
    d_buffer_destroy(release); d_buffer_destroy(finalization); d_buffer_destroy(conformance); d_buffer_destroy(contract);
    sh28_platform_release_text(release_path); sh28_platform_release_text(final_path); sh28_platform_release_text(conformance_path); sh28_platform_release_text(contract_path);
    return sh39_release_issue(valid, "legacy package requires authorized native release, finalization, 278/278 conformance and contract reports", errors);
}

unsafe bool sh39_release_legacy_package(text root, text native_directory, text output, text intent, text commit, ref DBuffer snapshot, ref DBuffer timestamp, ref DBuffer errors) {
    bool valid = sh39_release_legacy_reports(native_directory, intent, errors) && sh39_release_native_twins(native_directory, "1.0.0");
    valid = valid && sh39_release_legacy_clock(timestamp);
    text first = sh39_library_join(output, "candidate-a"); text second = sh39_library_join(output, "candidate-b"); text published_first = sh39_library_join(output, "a"); text published_second = sh39_library_join(output, "b");
    DBuffer bindings = d_buffer_create(1048576); DBuffer right = d_buffer_create(131072);
    valid = valid && sh39_release_assemble(root, native_directory, "", first, intent, commit, bindings, errors) && sh39_release_assemble(root, native_directory, "", second, intent, commit, bindings, errors) &&
        sh39_release_publish_prepare_at(first, published_first, intent, commit, d_buffer_text(timestamp), snapshot, errors) && sh39_release_publish_prepare_at(second, published_second, intent, commit, d_buffer_text(timestamp), right, errors) && sh39_library_same(snapshot, right);
    text destination = sh39_library_join(output, "release-assets"); valid = valid && sh39_library_mkdir(destination); usize index = 0;
    while valid && index < 15 {
        text name = sh39_release_asset_name(index, "1.0.0"); text source = sh39_library_join(published_first, name); text target = sh39_library_join(destination, name);
        usize bytes; text hash; status copied = sh39_release_file_copy_new(source, target, 536870912, out bytes, out hash); valid = copied.ok; if copied.ok { sh28_platform_release_text(hash); }
        sh28_platform_release_text(source); sh28_platform_release_text(target); index = index + 1;
    }
    right.length = 0; valid = valid && sh39_release_verify_set(destination, intent, commit, true, right, errors) && sh39_library_same(snapshot, right) && sh39_release_legacy_assembly_unchanged(d_buffer_text(bindings));
    d_buffer_destroy(bindings); d_buffer_destroy(right); sh28_platform_release_text(first); sh28_platform_release_text(second); sh28_platform_release_text(published_first); sh28_platform_release_text(published_second); sh28_platform_release_text(destination); return valid;
}

unsafe bool sh39_release_legacy_clock(ref DBuffer timestamp) {
    DBuffer stamp = d_buffer_create(64); DBuffer host = d_buffer_create(4096);
    bool valid = sh39_benchmark_revision_clock(timestamp, stamp, host) && timestamp.length == 25 && sh39_audit_suffix(d_buffer_text(timestamp), "+00:00");
    if valid { timestamp.length = 19; d_put_byte(timestamp, 90); valid = timestamp.ok && sh39_release_utc(d_buffer_text(timestamp)); }
    d_buffer_destroy(stamp); d_buffer_destroy(host); return valid;
}

unsafe bool sh39_release_legacy_shape(text request) {
    text operation = sh39_library_field(request, "operation"); usize fields = 4;
    if operation == "legacy-package" { fields = 6; }
    else if operation == "validate-legacy-intent" { if sh39_library_raw(request, "release_commit") != "" { fields = 5; } }
    else if operation != "legacy-build" { return false; }
    bool valid = sh39_release_object(request, "\nschema\noperation\nintent\nintent_sha256\nnative_release\nrelease_commit\n", fields) && sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" &&
        sh39_release_relative(sh39_library_field(request, "intent")) && sh39_digest_valid(sh39_library_field(request, "intent_sha256"));
    if operation == "legacy-build" { valid = valid && sh39_library_raw(request, "native_release") == "" && sh39_library_raw(request, "release_commit") == ""; }
    if operation == "validate-legacy-intent" { valid = valid && sh39_library_raw(request, "native_release") == ""; }
    if fields >= 5 { valid = valid && sh39_release_hex(sh39_library_field(request, "release_commit"), 40); }
    if operation == "legacy-package" { valid = valid && sh39_library_field(request, "native_release") != ""; }
    return valid;
}

unsafe bool sh39_release_legacy_request(text root, text request, text output, ref DBuffer receipt) {
    if !sh39_release_legacy_shape(request) || sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return false; }
    text operation = sh39_library_field(request, "operation"); DBuffer intent = d_buffer_create(1048576); DBuffer bindings = d_buffer_create(1048576); DBuffer observations = d_buffer_create(16777216); DBuffer errors = d_buffer_create(65536);
    DBuffer generations = d_buffer_create(1024); DBuffer compiler = d_buffer_create(32768); DBuffer snapshot = d_buffer_create(131072); DBuffer timestamp = d_buffer_create(64); DBuffer executor = d_buffer_create(65);
    bool publication_context = operation == "validate-legacy-intent" && sh39_library_raw(request, "release_commit") != ""; text phase = "canonical-legacy-owner-intent";
    bool valid = sh39_release_legacy_intent(root, request, publication_context, intent, bindings, observations, errors) && cli_workflow_sha256(process.executable_path(), executor);
    if valid && operation == "legacy-build" {
        phase = "three-authorized-native-generations"; valid = sh39_release_controller_bootstrap(root, output, d_buffer_text(intent), generations, compiler, observations);
        if valid { phase = "full-native-workflow-nineteen"; valid = sh39_release_candidate_workflow(root, d_buffer_text(compiler), output, observations); }
        if valid { phase = "native-release-proof"; valid = sh39_release_native_at(root, d_buffer_text(compiler), output, sh39_library_field(d_buffer_text(intent), "expected_compiler_sha256"), 8, observations); }
    }
    if valid && operation == "legacy-package" {
        phase = "independent-published-fifteen-file-sets"; text native_directory = sh39_release_controller_path(root, sh39_library_field(request, "native_release"));
        if native_directory == "" { valid = false; } else { valid = sh39_release_legacy_package(root, native_directory, output, d_buffer_text(intent), sh39_library_field(request, "release_commit"), snapshot, timestamp, errors); sh28_platform_release_text(native_directory); }
    }
    valid = valid && sh39_platform_unchanged(bindings) && sh39_hash_matches(process.executable_path(), d_buffer_text(executor));
    if !valid { d_put(errors, "legacy operation stopped at "); d_put(errors, phase); d_put_byte(errors, 10); }
    text schema = "openc.sh39.legacy_intent_receipt.v1"; text report_name = "release-receipt.json";
    if operation == "legacy-build" { schema = "openc.sh26_clean_runner_bootstrap.v1"; report_name = "bootstrap-result.json"; }
    if operation == "legacy-package" { schema = "openc.sh26_publication_set_verification.v1"; report_name = "publication-set-verification.json"; }
    d_put(receipt, "{\"schema\":"); cli_json_text(receipt, schema); d_put(receipt, ",\"implementation_language\":\"OpenC\",\"operation\":"); cli_json_text(receipt, operation); d_put(receipt, ",\"phase\":"); cli_json_text(receipt, phase);
    d_put(receipt, ",\"executing_tool_sha256\":"); cli_json_text(receipt, d_buffer_text(executor)); d_put(receipt, ",\"generations_sha256\":["); d_put(receipt, d_buffer_text(generations)); d_put(receipt, "],\"release_commit\":"); cli_json_text(receipt, sh39_library_field(request, "release_commit"));
    d_put(receipt, ",\"authorized_utc\":"); cli_json_text(receipt, sh39_library_field(d_buffer_text(intent), "authorized_utc")); d_put(receipt, ",\"publication_started_utc\":"); cli_json_text(receipt, d_buffer_text(timestamp));
    d_put(receipt, ",\"independent_asset_sets_byte_equal\":"); native_put_bool(receipt, valid && operation == "legacy-package"); d_put(receipt, ",\"assets\":"); if snapshot.length != 0 { d_put(receipt, d_buffer_text(snapshot)); } else { d_put(receipt, "null"); }
    if operation == "legacy-build" {
        d_put(receipt, ",\"bootstrap_seed_sha256\":"); cli_json_text(receipt, sh39_library_field(sh39_library_raw(d_buffer_text(intent), "bootstrap"), "sha256"));
        text[3] stage_keys = {"native_stage2_sha256", "native_stage3_sha256", "native_stage4_sha256"}; usize stage_index = 0;
        while stage_index < 3 { d_put_byte(receipt, 44); cli_json_text(receipt, stage_keys[stage_index]); d_put_byte(receipt, 58); if valid { cli_json_text(receipt, sh39_library_field(d_buffer_text(intent), "expected_compiler_sha256")); } else { d_put(receipt, "null"); } stage_index = stage_index + 1; }
        d_put(receipt, ",\"native_fixed_point\":"); native_put_bool(receipt, valid); d_put(receipt, ",\"full_workflow_tasks_passed\":"); usize passed_tasks = 0; if valid { passed_tasks = 19; } d_put_usize(receipt, passed_tasks);
        d_put(receipt, ",\"native_release_status\":"); sh39_put_status(receipt, valid);
        d_put(receipt, ",\"toolchain_boundary\":{\"implementation_language\":\"OpenC\",\"python_role\":\"not_used\",\"bootstrap_role\":\"pinned_previous_openc_compiler_only\",\"d_invoked\":false,\"tinycc_invoked\":false,\"generated_c_used\":false,\"python_invoked_by_current_native_workflow\":false}");
    }
    d_put(receipt, ",\"inputs\":"); sh39_library_bindings_json(receipt, bindings);
    d_put(receipt, ",\"foreign_runtime_invoked\":false,\"publication_attempted\":false,\"qualification_claimed\":false,\"commands\":["); d_put(receipt, d_buffer_text(observations)); d_put(receipt, "],\"diagnostics\":"); cli_json_text(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, valid); d_put(receipt, "}\n");
    text report_path = sh39_library_join(output, report_name); bool written = receipt.ok && sh39_write_new(report_path, d_buffer_text(receipt)); sh28_platform_release_text(report_path);
    d_buffer_destroy(intent); d_buffer_destroy(bindings); d_buffer_destroy(observations); d_buffer_destroy(errors); d_buffer_destroy(generations); d_buffer_destroy(compiler); d_buffer_destroy(snapshot); d_buffer_destroy(timestamp); d_buffer_destroy(executor); return valid && written;
}
