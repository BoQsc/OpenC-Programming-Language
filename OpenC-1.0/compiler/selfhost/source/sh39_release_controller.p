import system.memory;
import system.process;
import system.text;

bool sh39_release_bootstrap_no_cache(bool legacy, usize generation) { return !legacy && generation > 1; }

unsafe bool sh39_release_controller_run(text root, ref DBuffer command, text filename, bool transition, ref DBuffer observations) {
    usize private_limit = 268435456; usize working_set = 67108864;
    if transition { private_limit = 536870912; working_set = 268435456; }
    Sh39Capture captured = sh39_capture_create(4194304); ptr byte owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(owner);
    bool ran = sh39_core_run(command, root, 900000, private_limit, working_set, 4194304, captured, observations) && captured.exit_code == 0;
    DBuffer record = d_buffer_create(16777216); ptr byte record_owner = reinterpret(ptr byte, &record); scope d_buffer_destroy_owner(record_owner);
    d_put(record, "{\"schema\":\"openc.sh39.release_native_command.v1\",\"implementation_language\":\"OpenC\",\"command\":"); cli_json_text(record, d_buffer_text(command));
    d_put(record, ",\"measurement\":"); sh39_capture_report(record, captured); d_put(record, ",\"status\":"); sh39_put_status(record, ran); d_put(record, "}\n");
    bool written = record.ok && sh39_write_new(filename, d_buffer_text(record)); return ran && written;
}

unsafe bool sh39_release_controller_bootstrap(text root, text output, text intent, ref DBuffer generations, ref DBuffer final_compiler, ref DBuffer observations) {
    text bootstrap = sh39_library_raw(intent, "bootstrap"); text relative = sh39_decoded_field(bootstrap, "path"); scope sh28_platform_release_text(relative);
    text expected = sh39_library_field(intent, "expected_compiler_sha256"); text seed_hash = sh39_library_field(bootstrap, "sha256");
    if !sh39_release_relative(relative) || !sh39_digest_valid(expected) || !sh39_digest_valid(seed_hash) { return false; }
    text repository = sh39_library_join(root, ".."); scope sh28_platform_release_text(repository);
    text compiler = sh39_library_join(repository, relative); bool valid = sh39_library_hash(compiler, seed_hash);
    text project = sh39_library_join(root, "compiler/selfhost/openc.project.json"); scope sh28_platform_release_text(project);
    usize generation = 1; bool legacy = sh39_library_field(intent, "version") == "1.0.0";
    while valid && generation <= 3 {
        usize number = generation; if legacy { number = generation + 1; }
        DBuffer name = d_buffer_create(64); d_put(name, "stage"); d_put_usize(name, number); text stem = d_buffer_text(name);
        text binary = sh39_library_join(output, text.concat(stem, ".exe")); text measurement = sh39_library_join(output, text.concat(stem, ".json")); text timings = sh39_library_join(output, text.concat(stem, "-timings.json"));
        DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " build"); sh39_content_gate_named(command, "--project=", project);
        sh39_content_gate_named(command, "--output=", binary); sh39_content_gate_named(command, "--timings=", timings); if sh39_release_bootstrap_no_cache(legacy, generation) { d_put(command, " --no-cache"); }
        valid = sh39_release_controller_run(root, command, measurement, !legacy && generation == 1, observations); d_buffer_destroy(command);
        DBuffer digest = d_buffer_create(65); usize bytes = 0;
        usize file_bytes; status measured = sh39_file_size(binary, out file_bytes);
        valid = valid && measured.ok && file_bytes <= 33554432 && sh39_executable_identity(binary, digest, bytes) && (generation == 1 && !legacy || d_buffer_text(digest) == expected);
        if valid { if generations.length != 0 { d_put_byte(generations, 44); } cli_json_text(generations, d_buffer_text(digest)); }
        d_buffer_destroy(digest); sh28_platform_release_text(measurement); sh28_platform_release_text(timings); d_buffer_destroy(name);
        sh28_platform_release_text(compiler); compiler = binary; generation = generation + 1;
    }
    if valid && generation == 4 { d_put(final_compiler, compiler); } sh28_platform_release_text(compiler);
    return valid && generation == 4 && generations.ok && final_compiler.ok;
}

unsafe bool sh39_release_controller_collect(text root, text qualification, text directory, text cache, bool authenticated, ref DBuffer receipt) {
    if !sh39_release_hosted_shape(qualification) || !sh39_library_mkdir(directory) { return false; }
    text downloads = sh39_library_join(directory, "downloads"); scope sh28_platform_release_text(downloads); if !sh39_library_mkdir(downloads) { return false; }
    DBuffer token = d_buffer_create(4097); ptr byte token_owner = reinterpret(ptr byte, &token); scope sh39_release_secret_destroy(token_owner);
    bool credential = !authenticated || sh39_release_hosted_token(token);
    DBuffer proofs = d_buffer_create(16777216); DBuffer observations = d_buffer_create(16777216); DBuffer transfers = d_buffer_create(65536); DBuffer errors = d_buffer_create(65536);
    if !credential { sh39_release_issue(false, "authenticated collection requires GH_TOKEN; anonymous downgrade refused", errors); }
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(qualification, "proofs"); usize count = 0; bool valid = credential;
    while valid && count < 5 {
        text proof = sh39_library_next(rows, state); valid = !state.failed && proof != "" && sh39_release_hosted_proof(root, qualification, proof, directory, cache, d_buffer_text(token), true, proofs, observations, transfers, errors);
        if valid { count = count + 1; }
    }
    DBuffer local = d_buffer_create(262144); text local_directory = sh39_library_join(directory, "local-verification"); scope sh28_platform_release_text(local_directory);
    valid = valid && count == 5 && sh39_release_local_verification(root, qualification, local_directory, local);
    text qualification_path = sh39_library_join(directory, "qualification.json"); scope sh28_platform_release_text(qualification_path);
    valid = valid && sh39_write_new(qualification_path, qualification);
    d_put(receipt, "{\"schema\":\"openc.sh39.release_candidate_evidence.v1\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"publication_attempted\":false,\"proofs_verified\":"); d_put_usize(receipt, count);
    d_put(receipt, ",\"credential_environment_read\":"); native_put_bool(receipt, authenticated); d_put(receipt, ",\"proofs\":["); d_put(receipt, d_buffer_text(proofs));
    d_put(receipt, "],\"git_commands\":["); d_put(receipt, d_buffer_text(observations)); d_put(receipt, "],\"transfers\":["); d_put(receipt, d_buffer_text(transfers));
    d_put(receipt, "],\"local_verification\":"); if local.length != 0 { d_put(receipt, d_buffer_text(local)); } else { d_put(receipt, "null"); }
    d_put(receipt, ",\"diagnostics\":"); cli_json_text(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, valid); d_put(receipt, "}\n");
    text target = sh39_library_join(directory, "collection-receipt.json"); bool written = receipt.ok && sh39_write_new(target, d_buffer_text(receipt)); sh28_platform_release_text(target);
    d_buffer_destroy(local); d_buffer_destroy(proofs); d_buffer_destroy(observations); d_buffer_destroy(transfers); d_buffer_destroy(errors); return valid && written;
}

unsafe bool sh39_release_controller_all_checks(text checks) {
    return sh39_release_controller_checks(checks, 9);
}

unsafe bool sh39_release_controller_checks(text checks, usize required) {
    if (required != 8 && required != 9) || !sh39_release_object(checks, "", required) { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(checks, state, 123) { return false; } usize count = 0;
    while !state.failed {
        project_json_skip_space(checks, state); if byte_at_or_zero(checks, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(checks, state); if !project_json_take(checks, state, 58) { return false; } project_json_skip_space(checks, state);
        if !starts_with_ascii(checks, state.cursor, "true") { return false; } state.cursor = state.cursor + 4; count = count + 1;
        project_json_skip_space(checks, state); if byte_at_or_zero(checks, state.cursor) == 125 { break; } if !project_json_take(checks, state, 44) { return false; }
    }
    return count == required && project_json_take(checks, state, 125) && !state.failed;
}

unsafe bool sh39_release_controller_twins(text directory, text first, text second) {
    text left = sh39_library_join(directory, first); text right = sh39_library_join(directory, second); scope sh28_platform_release_text(left); scope sh28_platform_release_text(right);
    usize first_size; text first_hash; status read_first = sh39_release_file_hash(left, 536870912, out first_size, out first_hash); if !read_first.ok { return false; }
    usize second_size; text second_hash; status read_second = sh39_release_file_hash(right, 536870912, out second_size, out second_hash);
    bool same = false; if read_second.ok { same = first_size == second_size && first_hash == second_hash; sh28_platform_release_text(second_hash); }
    sh28_platform_release_text(first_hash); return same;
}

unsafe bool sh39_release_controller_payload(text snapshot, ref DBuffer payload) {
    if !sh39_release_object(snapshot, "", 0) { return false; } JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(snapshot, state, 123) { return false; }
    d_put_byte(payload, 123); usize count = 0;
    while !state.failed {
        project_json_skip_space(snapshot, state); if byte_at_or_zero(snapshot, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(snapshot, state); text name = sh39_library_slice(snapshot, key.start, key.length); if !project_json_take(snapshot, state, 58) { return false; }
        project_json_skip_space(snapshot, state); usize start = state.cursor; if !sh39_json_value(snapshot, state, 1) { return false; }
        if name != "OpenC-Core-1.0-release-record.json" { if count != 0 { d_put_byte(payload, 44); } cli_json_text(payload, name); d_put_byte(payload, 58); d_put(payload, sh39_library_slice(snapshot, start, state.cursor - start)); count = count + 1; }
        project_json_skip_space(snapshot, state); if byte_at_or_zero(snapshot, state.cursor) == 125 { break; } if !project_json_take(snapshot, state, 44) { return false; }
    }
    d_put_byte(payload, 125); bool valid = (count == 14 || count == 15) && project_json_take(snapshot, state, 125) && !state.failed && payload.ok;
    if !valid { return false; } Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(payload)); DBuffer canonical = d_buffer_create(payload.length * 2 + 16);
    if document.ok { sh39_jemit(document, 0, canonical, false, true, 0); } valid = document.ok && canonical.ok;
    if valid { payload.length = 0; d_put(payload, d_buffer_text(canonical)); } sh39_jdestroy(document); d_buffer_destroy(canonical); return valid && payload.ok;
}

unsafe text sh39_release_controller_path(text root, text value) {
    text empty = text.from_utf8(null, 0);
    if value == "." { text absolute_root = sh39_workflow_absolute(root); if absolute_root == "" { return empty; } return absolute_root; }
    if sh39_release_relative(value) { return sh39_release_input(root, value); }
    if text.byte_length(value) < 3 || byte_at_or_zero(value, 1) != 58 || (byte_at_or_zero(value, 2) != 47 && byte_at_or_zero(value, 2) != 92) { return empty; }
    usize cursor = 0; while cursor < text.byte_length(value) { if byte_at_or_zero(value, cursor) < 32 || byte_at_or_zero(value, cursor) == 34 { return empty; } cursor = cursor + 1; }
    text absolute = sh39_workflow_absolute(value); if absolute == "" { return empty; } return absolute;
}

unsafe bool sh39_release_candidate_shape(text request) {
    usize fields = sh39_release_member_count(request); bool cache = sh39_library_raw(request, "cache_directory") != "";
    usize expected_fields = 7; if cache { expected_fields = 8; }
    return sh39_release_object(request, "\nschema\noperation\nintent\nintent_sha256\nqualification_sha256\nverification_root\nauthenticated\ncache_directory\n", 0) &&
        fields == expected_fields && sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" && sh39_library_field(request, "operation") == "candidate" &&
        sh39_release_relative(sh39_library_field(request, "intent")) && sh39_digest_valid(sh39_library_field(request, "intent_sha256")) && sh39_digest_valid(sh39_library_field(request, "qualification_sha256")) &&
        sh39_library_field(request, "verification_root") != "" && (sh39_library_raw(request, "authenticated") == "true" || sh39_library_raw(request, "authenticated") == "false") &&
        (!cache || sh39_library_field(request, "cache_directory") != "");
}

unsafe bool sh39_release_candidate_intent(text root, text request, text directory, ref DBuffer receipt) {
    DBuffer validation = d_buffer_create(1048576); ptr byte owner = reinterpret(ptr byte, &validation); scope d_buffer_destroy_owner(owner);
    d_put(validation, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"validate-intent\",\"for_publication\":false,\"intent\":"); d_put(validation, sh39_library_raw(request, "intent"));
    d_put(validation, ",\"intent_sha256\":"); d_put(validation, sh39_library_raw(request, "intent_sha256")); d_put(validation, ",\"qualification_sha256\":"); d_put(validation, sh39_library_raw(request, "qualification_sha256")); d_put_byte(validation, 125);
    return validation.ok && sh39_release_intent_request(root, d_buffer_text(validation), directory, receipt);
}

unsafe bool sh39_release_candidate_workflow(text root, text compiler, text output, ref DBuffer observations) {
    text filename = sh39_library_join(output, "full-workflow.json"); text measurement = sh39_library_join(output, "full-workflow-guard.json");
    scope sh28_platform_release_text(filename); scope sh28_platform_release_text(measurement);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " workflow --mode=full");
    sh39_content_gate_named(command, "--root=", root); sh39_content_gate_named(command, "--output=", filename);
    bool ran = sh39_release_controller_run(root, command, measurement, true, observations); d_buffer_destroy(command);
    DBuffer report = sh39_library_read(filename, 4194304); bool valid = ran && report.ok && sh39_library_field(d_buffer_text(report), "status") == "PASS" &&
        sh39_json_integer(sh39_library_raw(d_buffer_text(report), "summary"), "passed") == 19; d_buffer_destroy(report); return valid;
}

unsafe bool sh39_release_candidate_native(text root, text compiler, text output, text expected, ref DBuffer observations) {
    return sh39_release_native_at(root, compiler, output, expected, 9, observations);
}

unsafe bool sh39_release_native_at(text root, text compiler, text output, text expected, usize checks, ref DBuffer observations) {
    text directory = sh39_library_join(output, "native-release"); text measurement = sh39_library_join(output, "native-release-guard.json");
    scope sh28_platform_release_text(directory); scope sh28_platform_release_text(measurement);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " release"); sh39_content_gate_named(command, "--root=", root); sh39_content_gate_named(command, "--output=", directory);
    bool ran = sh39_release_controller_run(root, command, measurement, true, observations); d_buffer_destroy(command);
    text filename = sh39_library_join(directory, "native-release-result.json"); DBuffer report = sh39_library_read(filename, 4194304); sh28_platform_release_text(filename);
    bool valid = ran && report.ok && sh39_library_field(d_buffer_text(report), "status") == "PASS" && sh39_release_controller_checks(sh39_library_raw(d_buffer_text(report), "checks"), checks) &&
        sh39_library_field(sh39_library_raw(d_buffer_text(report), "hashes"), "compiler") == expected;
    d_buffer_destroy(report); return valid;
}

unsafe bool sh39_release_candidate_packages(text root, text output, text version) {
    text directory = sh39_library_join(output, "native-release"); text audit = sh39_library_join(output, "independent-archives");
    scope sh28_platform_release_text(directory); scope sh28_platform_release_text(audit);
    return sh39_release_packages_at(root, directory, audit, version);
}

unsafe bool sh39_release_packages_at(text root, text directory, text audit, text version) {
    bool twins = sh39_release_native_twins(directory, version);
    DBuffer report = d_buffer_create(1048576); bool verified = twins && sh39_release_archive_pairs(root, directory, audit, report); d_buffer_destroy(report); return verified;
}

unsafe bool sh39_release_native_twins(text directory, text version) {
    bool twins = sh39_release_controller_twins(directory, "source-a.zip", "source-b.zip") && sh39_release_controller_twins(directory, "standalone-a.zip", "standalone-b.zip");
    text prefix = text.concat("relocated-OpenC-vscode-", version); text first = text.concat(prefix, "-a.vsix"); text second = text.concat(prefix, "-b.vsix");
    scope sh28_platform_release_text(prefix); scope sh28_platform_release_text(first); scope sh28_platform_release_text(second);
    twins = twins && sh39_release_controller_twins(directory, first, second);
    return twins;
}

unsafe bool sh39_release_candidate_seal(text evidence, text expected, usize files) {
    DBuffer digest = d_buffer_create(65); usize count = 0; bool same = sh39_release_tree_digest(evidence, digest, count) && count == files && d_buffer_text(digest) == expected;
    d_buffer_destroy(digest); return same;
}

unsafe bool sh39_release_candidate_assets(text root, text output, text evidence, text intent, text commit, ref DBuffer payload, ref DBuffer errors) {
    text native_directory = sh39_library_join(output, "native-release"); text first = sh39_library_join(output, "a"); text second = sh39_library_join(output, "b"); text destination = sh39_library_join(output, "release-assets");
    scope sh28_platform_release_text(native_directory); scope sh28_platform_release_text(first); scope sh28_platform_release_text(second); scope sh28_platform_release_text(destination);
    DBuffer bindings = d_buffer_create(1048576); DBuffer left = d_buffer_create(131072); DBuffer right = d_buffer_create(131072);
    bool built = sh39_release_assemble(root, native_directory, evidence, first, intent, commit, bindings, errors) && sh39_release_assemble(root, native_directory, evidence, second, intent, commit, bindings, errors);
    bool valid = built && sh39_release_verify_set(first, intent, commit, false, left, errors) && sh39_release_verify_set(second, intent, commit, false, right, errors) && sh39_library_same(left, right) && sh39_library_mkdir(destination);
    usize index = 0; text version = sh39_library_field(intent, "version"); usize count = 15; if version == "1.0.1" { count = 16; }
    while valid && index < count {
        text name = sh39_release_asset_name(index, version); text source = sh39_library_join(first, name); text target = sh39_library_join(destination, name);
        usize bytes; text digest; status copied = sh39_release_file_copy_new(source, target, 4294967294, out bytes, out digest);
        valid = copied.ok; if copied.ok { sh28_platform_release_text(digest); } sh28_platform_release_text(source); sh28_platform_release_text(target); index = index + 1;
    }
    right.length = 0; valid = valid && sh39_release_verify_set(destination, intent, commit, false, right, errors) && sh39_library_same(left, right);
    if valid { d_put(payload, d_buffer_text(left)); valid = payload.ok; }
    DBuffer array = d_buffer_create(bindings.length + 3); d_put_byte(array, 91); d_put(array, d_buffer_text(bindings)); d_put_byte(array, 93);
    valid = valid && array.ok && sh39_release_assembly_unchanged(d_buffer_text(array));
    d_buffer_destroy(array); d_buffer_destroy(bindings); d_buffer_destroy(left); d_buffer_destroy(right); return valid;
}

unsafe bool sh39_release_candidate_request(text root, text request, text output, ref DBuffer receipt) {
    if !sh39_release_candidate_shape(request) || sh39_library_attributes(output) != 4294967295 { return false; }
    text relative = sh39_decoded_field(request, "intent"); text verification_value = sh39_decoded_field(request, "verification_root"); text cache_value = sh39_decoded_field(request, "cache_directory");
    scope sh28_platform_release_text(relative); scope sh28_platform_release_text(verification_value); scope sh28_platform_release_text(cache_value);
    text intent_path = sh39_release_input(root, relative); text qualification_path = sh39_release_input(root, "@repository/.github/release-evidence/v1.0.1/qualification.json");
    text verification_root = sh39_release_controller_path(root, verification_value); text cache = text.from_utf8(null, 0); if cache_value != "" { cache = sh39_release_controller_path(root, cache_value); }
    scope sh28_platform_release_text(intent_path); scope sh28_platform_release_text(qualification_path); scope sh28_platform_release_text(verification_root); scope sh28_platform_release_text(cache);
    DBuffer intent = sh39_library_read(intent_path, 1048576); DBuffer qualification = sh39_library_read(qualification_path, 4194304);
    DBuffer initial = d_buffer_create(1048576); DBuffer final_validation = d_buffer_create(1048576); DBuffer errors = d_buffer_create(65536);
    DBuffer observations = d_buffer_create(16777216); DBuffer generations = d_buffer_create(1024); DBuffer compiler = d_buffer_create(32768); DBuffer payload = d_buffer_create(131072);
    DBuffer seal = d_buffer_create(65); DBuffer payload_hash = d_buffer_create(65); DBuffer executor = d_buffer_create(65); usize sealed_files = 0;
    text phase = "input-pins"; bool fresh = sh39_library_mkdir(output);
    bool valid = fresh && intent.ok && qualification.ok && verification_root != "" && (cache_value == "" || cache != "") &&
        sh39_library_hash(intent_path, sh39_library_field(request, "intent_sha256")) && sh39_library_hash(qualification_path, sh39_library_field(request, "qualification_sha256")) &&
        cli_workflow_sha256(process.executable_path(), executor);
    text evidence = sh39_library_join(output, "evidence"); text source_project = sh39_library_join(root, "compiler/selfhost/openc.project.json");
    scope sh28_platform_release_text(evidence); scope sh28_platform_release_text(source_project);
    if valid {
        phase = "intent-and-source-policy"; text validation_directory = sh39_library_join(output, "intent-before");
        valid = sh39_release_candidate_intent(root, request, validation_directory, initial); sh28_platform_release_text(validation_directory);
    }
    text commit = sh39_library_field(d_buffer_text(initial), "checkout_commit");
    if valid {
        phase = "five-hosted-proofs-and-fourteen-retained-local-checks"; DBuffer collected = d_buffer_create(16777216);
        valid = sh39_release_controller_collect(root, d_buffer_text(qualification), evidence, cache, sh39_library_raw(request, "authenticated") == "true", collected);
        d_buffer_destroy(collected); valid = valid && sh39_release_tree_digest(evidence, seal, sealed_files);
    }
    if valid { phase = "three-native-generations-and-certified-fixed-point"; valid = sh39_release_controller_bootstrap(root, output, d_buffer_text(intent), generations, compiler, observations); }
    if valid { phase = "full-native-workflow-nineteen"; valid = sh39_release_candidate_workflow(root, d_buffer_text(compiler), output, observations) && sh39_release_candidate_seal(evidence, d_buffer_text(seal), sealed_files); }
    if valid {
        phase = "original-integer-and-fallback-thirty-two-cases"; DBuffer integer = d_buffer_create(33554432); text directory = sh39_library_join(output, "integer-boundaries");
        valid = sh39_release_integer_proof(d_buffer_text(compiler), verification_root, source_project, directory, integer);
        text integer_path = sh39_library_join(evidence, "release-integer-boundaries.json");
        valid = valid && sh39_write_new(integer_path, d_buffer_text(integer)); d_buffer_destroy(integer); sh28_platform_release_text(integer_path); sh28_platform_release_text(directory);
        seal.length = 0; valid = valid && sh39_release_tree_digest(evidence, seal, sealed_files);
    }
    if valid { phase = "native-release-nine"; valid = sh39_release_candidate_native(root, d_buffer_text(compiler), output, sh39_library_field(d_buffer_text(intent), "expected_compiler_sha256"), observations); }
    if valid { phase = "independent-source-standalone-and-VSIX-twins-and-manifests"; valid = sh39_release_candidate_packages(root, output, sh39_library_field(d_buffer_text(intent), "version")); }
    if valid {
        phase = "immutable-public-v1.0.0-continuity"; text directory = sh39_library_join(output, "legacy-audit"); DBuffer legacy = d_buffer_create(1048576);
        valid = sh39_library_mkdir(directory) && sh39_release_public_verify(directory, legacy) && sh39_release_candidate_seal(evidence, d_buffer_text(seal), sealed_files);
        text legacy_path = sh39_library_join(evidence, "legacy-v1.0.0.json"); text retained = sh39_library_join(directory, "report.json");
        valid = valid && sh39_write_new(legacy_path, d_buffer_text(legacy)) && sh39_write_new(retained, d_buffer_text(legacy));
        sh28_platform_release_text(legacy_path); sh28_platform_release_text(retained); sh28_platform_release_text(directory); d_buffer_destroy(legacy);
        seal.length = 0; valid = valid && sh39_release_tree_digest(evidence, seal, sealed_files);
    }
    bool sets_verified = false;
    if valid {
        phase = "independent-sixteen-asset-sets-and-exclusive-reviewable-copy";
        valid = sh39_release_candidate_assets(root, output, evidence, d_buffer_text(intent), commit, payload, errors) && sh39_release_candidate_seal(evidence, d_buffer_text(seal), sealed_files);
        sets_verified = valid;
    }
    if valid {
        phase = "final-input-and-source-revalidation"; text directory = sh39_library_join(output, "intent-after");
        valid = sh39_release_candidate_intent(root, request, directory, final_validation) && sh39_library_field(d_buffer_text(final_validation), "checkout_commit") == commit &&
            sh39_library_hash(intent_path, sh39_library_field(request, "intent_sha256")) && sh39_library_hash(qualification_path, sh39_library_field(request, "qualification_sha256")) &&
            sh39_hash_matches(process.executable_path(), d_buffer_text(executor)); sh28_platform_release_text(directory);
    }
    if valid {
        DBuffer manifest_payload = d_buffer_create(131072); valid = sh39_release_controller_payload(d_buffer_text(payload), manifest_payload);
        if valid { winmd_sha256_hex(manifest_payload.data, manifest_payload.length, payload_hash); valid = payload_hash.ok && payload_hash.length == 64; } d_buffer_destroy(manifest_payload);
    }
    bool complete = valid && fresh && sets_verified && generations.ok && payload.ok && observations.ok && errors.ok;
    if !complete { d_put(errors, "candidate stopped at "); d_put(errors, phase); d_put_byte(errors, 10); }
    d_put(receipt, "{\"schema\":\"openc.sh27.publication_set.v1\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"external_dependency\":\"Git revision/diff reader\",\"publication_attempted\":false,\"release_authorized\":false,\"qualification_claimed\":false,\"phase\":"); cli_json_text(receipt, phase);
    d_put(receipt, ",\"release_commit\":"); cli_json_text(receipt, commit); d_put(receipt, ",\"compiler_sha256\":"); cli_json_text(receipt, sh39_library_field(d_buffer_text(intent), "expected_compiler_sha256"));
    d_put(receipt, ",\"executing_tool_sha256\":"); cli_json_text(receipt, d_buffer_text(executor)); d_put(receipt, ",\"generations_sha256\":["); d_put(receipt, d_buffer_text(generations)); d_put(receipt, "],\"independent_asset_sets_byte_equal\":"); native_put_bool(receipt, sets_verified);
    d_put(receipt, ",\"assets\":"); if payload.length != 0 { d_put(receipt, d_buffer_text(payload)); } else { d_put(receipt, "null"); }
    d_put(receipt, ",\"payload_manifest_sha256\":"); if complete { cli_json_text(receipt, d_buffer_text(payload_hash)); } else { d_put(receipt, "null"); }
    d_put(receipt, ",\"commands\":["); d_put(receipt, d_buffer_text(observations)); d_put(receipt, "],\"diagnostics\":"); cli_json_text(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, complete); d_put(receipt, "}\n");
    text publication_path = sh39_library_join(output, "publication-set-verification.json"); text receipt_path = sh39_library_join(output, "release-receipt.json");
    bool written = fresh && receipt.ok && sh39_write_new(publication_path, d_buffer_text(receipt)) && sh39_write_new(receipt_path, d_buffer_text(receipt));
    sh28_platform_release_text(publication_path); sh28_platform_release_text(receipt_path);
    d_buffer_destroy(intent); d_buffer_destroy(qualification); d_buffer_destroy(initial); d_buffer_destroy(final_validation); d_buffer_destroy(errors); d_buffer_destroy(observations);
    d_buffer_destroy(generations); d_buffer_destroy(compiler); d_buffer_destroy(payload); d_buffer_destroy(seal); d_buffer_destroy(payload_hash); d_buffer_destroy(executor); return complete && written;
}
