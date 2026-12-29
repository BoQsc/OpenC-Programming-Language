import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void sh39_release_git_program(ref DBuffer command) {
    Sh39FilesHost host = sh39_files_host();
    DBuffer selected = d_buffer_create(65536); bool existed = false;
    bool valid = host.ok && sh39_files_environment_get(host, "OPENC_GIT_EXE", selected, existed);
    text program = "git"; bool decoded = false;
    if existed {
        valid = valid && selected.length >= 2 && selected.length % 2 == 0;
        if valid { program = sh39_cc_wide(selected.data, selected.length / 2 - 1); decoded = text.byte_length(program) != 0; valid = decoded; }
    }
    if valid { valid = sh39_host_quote(command, program); }
    if !valid { command.ok = false; }
    d_put(command, " -c core.longpaths=true");
    if decoded { sh28_platform_release_text(program); }
    d_buffer_destroy(selected); sh39_files_host_destroy(reinterpret(ptr byte, &host));
}

unsafe bool sh39_release_git_preflight(text root, ref DBuffer report) {
    DBuffer command = d_buffer_create(65536); sh39_release_git_program(command); d_put(command, " --version");
    Sh39Capture captured = sh39_capture_create(65536);
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), root, "", 10000, captured);
    bool valid = ran && sh39_gate_capture_ok(captured) && captured.exit_code == 0 && captured.errors.length == 0 &&
        starts_with_ascii(d_buffer_text(captured.output), 0, "git version ");
    d_put(report, "{\"schema\":\"openc.sh39.git_prerequisite.v1\",\"independent_dependency\":\"Git\",\"first_party_tool_payload\":false,\"command\":");
    cli_json_text(report, d_buffer_text(command)); d_put(report, ",\"measurement\":"); sh39_capture_report(report, captured);
    d_put(report, ",\"status\":"); sh39_put_status(report, valid); d_put(report, "}\n");
    sh39_capture_destroy_owner(reinterpret(ptr byte, &captured)); d_buffer_destroy(command); return valid && report.ok;
}

unsafe bool sh39_release_intent_git(text root, text arguments, ref DBuffer output, ref DBuffer observations) {
    text absolute = sh39_workflow_absolute(root); if absolute == "" { return false; } scope sh28_platform_release_text(absolute);
    DBuffer command = d_buffer_create(65536); sh39_release_git_program(command); d_put(command, " --no-pager -c core.quotepath=false "); d_put(command, arguments);
    Sh39Capture capture = sh39_capture_create(1048576);
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), path.directory(absolute), "", 30000, capture);
    bool passed = ran && sh39_gate_capture_ok(capture) && capture.exit_code == 0 && sh28_utf8_valid(d_buffer_text(capture.output));
    if passed { d_put(output, d_buffer_text(capture.output)); }
    if observations.length != 0 { d_put(observations, ","); }
    d_put(observations, "{\"command\":"); cli_json_text(observations, d_buffer_text(command)); d_put(observations, ",\"measurement\":"); sh39_capture_report(observations, capture); d_put(observations, "}");
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command); return passed && output.ok && observations.ok;
}

unsafe bool sh39_release_intent_product_root(text root, text repository) {
    text absolute = sh39_workflow_absolute(root); if absolute == "" { return false; } scope sh28_platform_release_text(absolute);
    text expected = sh39_resources_join(repository, "OpenC-1.0"); scope sh28_platform_release_text(expected);
    ptr byte first = sh28_platform_utf16(absolute); ptr byte second = sh28_platform_utf16(expected); scope memory.free(first); scope memory.free(second);
    if first == null || second == null { return false; }
    usize[5] arguments = {sh28_platform_word(first), 4294967295, sh28_platform_word(second), 4294967295, 1}; usize result = 0;
    status compared = sh39_host_call("CompareStringOrdinal", reinterpret(ptr byte, &arguments), 5, result); return compared.ok && result == 2;
}

unsafe bool sh39_release_intent_inputs(text root, text intent, text qualification, ref DBuffer bindings) {
    return sh39_library_hash_input(intent, 1048576, bindings) && sh39_library_hash_input(qualification, 4194304, bindings) &&
        sh39_library_hash_input(sh39_resources_join(root, "VERSION"), 4096, bindings) &&
        sh39_library_hash_input(sh39_resources_join(root, "benchmarks/sh27/CORPUS.json"), 4194304, bindings) &&
        sh39_library_hash_input(sh39_resources_join(root, "benchmarks/sh27/FUNCTION_SCALE.json"), 4194304, bindings) &&
        sh39_library_hash_input(sh39_resources_join(root, "benchmarks/sh27/FILE_SCALE.json"), 4194304, bindings) &&
        sh39_library_hash_input(sh39_resources_join(root, "schemas/RELEASE_RECORD.schema.json"), 1048576, bindings);
}

unsafe bool sh39_release_intent_request(text root, text request, text output, ref DBuffer receipt) {
    text relative = sh39_decoded_field(request, "intent"); text expected = sh39_decoded_field(request, "intent_sha256");
    text qualified_hash = sh39_decoded_field(request, "qualification_sha256"); text publication = sh39_json_field(request, "for_publication");
    scope sh28_platform_release_text(relative); scope sh28_platform_release_text(expected); scope sh28_platform_release_text(qualified_hash);
    bool parsed = sh39_release_object(request, "\nschema\noperation\nintent\nintent_sha256\nqualification_sha256\nfor_publication\n", 6) &&
        sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" && sh39_library_field(request, "operation") == "validate-intent" &&
        sh39_release_relative(relative) && sh39_digest_valid(expected) && sh39_digest_valid(qualified_hash) && (publication == "true" || publication == "false");
    if !parsed || sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return false; }
    text intent_path = sh39_release_input(root, relative); scope sh28_platform_release_text(intent_path);
    text qualification_path = sh39_release_input(root, "@repository/.github/release-evidence/v1.0.1/qualification.json"); scope sh28_platform_release_text(qualification_path);
    DBuffer intent = sh39_library_read(intent_path, 1048576); DBuffer qualification = sh39_library_read(qualification_path, 4194304);
    DBuffer before = d_buffer_create(131072); DBuffer after = d_buffer_create(131072); DBuffer errors = d_buffer_create(16384); DBuffer observations = d_buffer_create(16777216);
    DBuffer version = sh39_library_read(sh39_resources_join(root, "VERSION"), 4096); DBuffer schema = sh39_library_read(sh39_resources_join(root, "schemas/RELEASE_RECORD.schema.json"), 1048576);
    DBuffer repository = d_buffer_create(32768); DBuffer head = d_buffer_create(128); DBuffer changes = d_buffer_create(1048576); DBuffer previous_schema = d_buffer_create(1048576);
    DBuffer corpus = d_buffer_create(65); DBuffer functions = d_buffer_create(65); DBuffer files = d_buffer_create(65);
    bool valid = intent.ok && qualification.ok && version.ok && schema.ok && observations.ok &&
        sh39_library_hash(intent_path, expected) && sh39_library_hash(qualification_path, qualified_hash) &&
        sh39_release_object(d_buffer_text(intent), "", 0) && sh39_release_object(d_buffer_text(qualification), "", 0) &&
        sh39_release_intent_inputs(root, intent_path, qualification_path, before);
    text source_commit = sh39_decoded_field(d_buffer_text(qualification), "compiler_source_commit"); scope sh28_platform_release_text(source_commit);
    bool context_ready = false; bool unchanged = false;
    if valid && sh39_release_hex(source_commit, 40) {
        DBuffer diff_command = d_buffer_create(4096); d_put(diff_command, "diff --no-ext-diff --no-textconv --name-only "); d_put(diff_command, source_commit);
        d_put(diff_command, " -- OpenC-1.0/compiler OpenC-1.0/runtime OpenC-1.0/standard_library OpenC-1.0/conformance OpenC-1.0/benchmarks/sh27 OpenC-1.0/tests OpenC-1.0/standard/core OpenC-1.0/schemas OpenC-1.0/VERSION OpenC-1.0/SOURCE_COMPLETENESS_CONTRACT.json OpenC-1.0/release/SH21_NATIVE_RELEASE_PLAN.tsv");
        DBuffer schema_command = d_buffer_create(128); d_put(schema_command, "show "); d_put(schema_command, source_commit); d_put(schema_command, ":OpenC-1.0/schemas/RELEASE_RECORD.schema.json");
        context_ready = diff_command.ok && schema_command.ok && sh39_release_intent_git(root, "rev-parse --show-toplevel", repository, observations) &&
            sh39_release_intent_product_root(root, sh39_retained_trim(d_buffer_text(repository))) && sh39_release_intent_git(root, "rev-parse --verify HEAD", head, observations) &&
            sh39_release_hex(sh39_retained_trim(d_buffer_text(head)), 40) && sh39_release_intent_git(root, d_buffer_text(diff_command), changes, observations) &&
            sh39_release_intent_git(root, d_buffer_text(schema_command), previous_schema, observations) &&
            cli_workflow_sha256(sh39_resources_join(root, "benchmarks/sh27/CORPUS.json"), corpus) &&
            cli_workflow_sha256(sh39_resources_join(root, "benchmarks/sh27/FUNCTION_SCALE.json"), functions) &&
            cli_workflow_sha256(sh39_resources_join(root, "benchmarks/sh27/FILE_SCALE.json"), files);
        if context_ready {
            Sh39ReleaseContext context = Sh39ReleaseContext{version = sh39_retained_trim(d_buffer_text(version)), source_commit = source_commit,
                release_commit = sh39_retained_trim(d_buffer_text(head)), master_commit = "", compiler_hash = sh39_library_field(d_buffer_text(qualification), "compiler_sha256"),
                corpus_hash = d_buffer_text(corpus), function_scale_hash = d_buffer_text(functions), file_scale_hash = d_buffer_text(files), changes = d_buffer_text(changes),
                prior_schema = d_buffer_text(previous_schema), schema = d_buffer_text(schema)};
            valid = sh39_release_intent_v2(d_buffer_text(intent), d_buffer_text(qualification), context, publication == "true", errors);
            DBuffer current_head = d_buffer_create(128); DBuffer current_changes = d_buffer_create(1048576);
            unchanged = sh39_release_intent_git(root, "rev-parse --verify HEAD", current_head, observations) &&
                sh39_release_intent_git(root, d_buffer_text(diff_command), current_changes, observations) && sh39_library_same(head, current_head) &&
                sh39_library_same(changes, current_changes) && sh39_release_intent_inputs(root, intent_path, qualification_path, after) && sh39_library_same(before, after);
            d_buffer_destroy(current_head); d_buffer_destroy(current_changes);
        }
        d_buffer_destroy(diff_command); d_buffer_destroy(schema_command);
    }
    bool complete = valid && context_ready && unchanged && errors.ok && observations.ok;
    if !context_ready { d_put(errors, "authenticated intent/qualification or actual Git/source context unavailable\n"); }
    if context_ready && !unchanged { d_put(errors, "input bytes, HEAD or protected source changes differed during validation\n"); }
    d_put(receipt, "{\"schema\":\"openc.sh39.release_intent_receipt.v1\",\"implementation_language\":\"OpenC\",\"operation\":\"validate-intent\",\"scope\":\"local-intent-and-actual-git-source-policy-not-hosted-provenance-or-publication\",\"external_dependency\":\"Git revision/diff reader\",\"foreign_runtime_invoked\":false,\"network_accessed\":false,\"publication_attempted\":false,\"release_authorized\":false,\"qualification_claimed\":false,\"for_publication\":");
    d_put(receipt, publication); d_put(receipt, ",\"intent_sha256\":"); cli_json_text(receipt, expected); d_put(receipt, ",\"qualification_sha256\":"); cli_json_text(receipt, qualified_hash);
    d_put(receipt, ",\"source_commit\":"); cli_json_text(receipt, source_commit); d_put(receipt, ",\"checkout_commit\":"); cli_json_text(receipt, sh39_retained_trim(d_buffer_text(head)));
    d_put(receipt, ",\"inputs\":"); sh39_library_bindings_json(receipt, before); d_put(receipt, ",\"git_commands\":["); d_put(receipt, d_buffer_text(observations));
    d_put(receipt, "],\"source_and_inputs_unchanged\":"); native_put_bool(receipt, unchanged); d_put(receipt, ",\"diagnostics\":"); cli_json_text(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, complete); d_put(receipt, "}\n");
    d_buffer_destroy(intent); d_buffer_destroy(qualification); d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(errors); d_buffer_destroy(observations);
    d_buffer_destroy(version); d_buffer_destroy(schema); d_buffer_destroy(repository); d_buffer_destroy(head); d_buffer_destroy(changes); d_buffer_destroy(previous_schema); d_buffer_destroy(corpus); d_buffer_destroy(functions); d_buffer_destroy(files);
    text filename = sh39_resources_join(output, "release-receipt.json"); bool saved = receipt.ok && sh39_write_new(filename, d_buffer_text(receipt)); sh28_platform_release_text(filename);
    return complete && saved;
}
