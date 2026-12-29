import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_release_relative(text name) {
    return sh39_release_relative_limit(name, 1024);
}

unsafe bool sh39_release_relative_limit(text name, usize limit) {
    usize length = text.byte_length(name); if length == 0 || length > limit || byte_at_or_zero(name, 0) == 47 { return false; }
    usize cursor = 0; usize segment = 0;
    while cursor <= length {
        u8 value = byte_at_or_zero(name, cursor);
        if cursor == length || value == 47 {
            text part = sh39_library_slice(name, segment, cursor - segment); if part == "" || part == "." || part == ".." { return false; } segment = cursor + 1;
        } else if value == 0 || value == 92 || value == 58 || value < 32 { return false; }
        cursor = cursor + 1;
    } return true;
}

text sh39_release_production_names() { return "[\"small_single_file\",\"many_files\",\"large_functions\",\"control_flow\",\"startup_file_allocation\"]"; }
text sh39_release_function_names() { return "[\"function_64\",\"function_256\",\"function_1024\",\"startup_file_allocation\"]"; }
text sh39_release_file_names() { return "[\"files_1\",\"files_8\",\"files_24\",\"files_64\",\"startup_file_allocation\"]"; }

unsafe text sh39_release_input(text root, text relative) {
    if cli_has_prefix(relative, "@repository/") { return sh39_library_join(sh39_library_join(root, ".."), cli_remove_prefix(relative, "@repository/")); }
    return sh39_library_join(root, relative);
}

unsafe bool sh39_release_request(text root, text request, text output, ref DBuffer receipt) {
    if sh39_release_legacy_shape(request) { return sh39_release_legacy_request(root, request, output, receipt); }
    if sh39_release_publish_shape(request) { return sh39_release_publish_request(root, request, output, receipt); }
    if sh39_library_field(request, "operation") == "acquire-candidate" { return sh39_release_approved_request(root, request, output, receipt); }
    if sh39_release_candidate_shape(request) { return sh39_release_candidate_request(root, request, output, receipt); }
    if sh39_library_field(request, "operation") == "verify-archives" { return sh39_release_archive_request(root, request, output, receipt); }
    if sh39_library_field(request, "operation") == "collect-hosted" || sh39_library_field(request, "operation") == "fetch-hosted" { return sh39_release_hosted_request(root, request, output, receipt); }
    if sh39_library_field(request, "operation") == "validate-intent" { return sh39_release_intent_request(root, request, output, receipt); }
    if sh39_library_field(request, "operation") == "verify-set" { return sh39_release_set_request(root, request, output, receipt); }
    if sh39_library_field(request, "operation") == "verify-local" { return sh39_release_local_request(root, request, output, receipt); }
    DBuffer errors = d_buffer_create(4096); ptr byte error_owner = reinterpret(ptr byte, &errors); scope d_buffer_destroy_owner(error_owner);
    bool parsed = sh39_release_object(request, "\nschema\noperation\nkind\nreport\nexpected_sha256\ncompiler_sha256\ncorpus_sha256\n", 0) &&
        sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" && sh39_library_field(request, "operation") == "verify-evidence";
    text kind = sh39_library_field(request, "kind"); text relative = sh39_library_field(request, "report"); text expected = sh39_library_field(request, "expected_sha256");
    text compiler_hash = sh39_library_field(request, "compiler_sha256"); text corpus_hash = sh39_library_field(request, "corpus_sha256");
    bool supported = kind == "production" || kind == "function-scale" || kind == "file-scale" || kind == "modules";
    bool fresh = output != "" && sh39_library_attributes(output) == 4294967295 && sh39_library_mkdir(output);
    bool valid = sh39_release_issue(parsed && supported && sh39_release_relative(relative) && sh39_release_hex(expected, 64) && sh39_release_hex(compiler_hash, 64),
        "invalid request/schema/operation/path/hash; admitted operations: verify-evidence, verify-set, verify-local, validate-intent, collect-hosted, fetch-hosted", errors) && fresh;
    text filename = sh39_release_input(root, relative); DBuffer source = d_buffer_create(1); DBuffer digest = d_buffer_create(65); DBuffer corpus_digest = d_buffer_create(65);
    bool immutable = false; text corpus_path = "";
    if valid {
        d_buffer_destroy(source); source = sh39_library_read(filename, 67108864);
        if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
        valid = sh39_release_issue(source.ok && digest.ok && digest.length == 64 && d_buffer_text(digest) == expected, "evidence file bytes/digest differ", errors);
        if valid {
            if kind == "modules" { valid = sh39_release_modules(d_buffer_text(source), compiler_hash, errors); }
            else {
                text specification = "benchmarks/sh27/CORPUS.json"; text names = sh39_release_production_names(); usize samples = 20;
                if kind == "function-scale" { specification = "benchmarks/sh27/FUNCTION_SCALE.json"; names = sh39_release_function_names(); samples = 5; }
                if kind == "file-scale" { specification = "benchmarks/sh27/FILE_SCALE.json"; names = sh39_release_file_names(); samples = 5; }
                corpus_path = sh39_library_join(root, specification); DBuffer corpus = sh39_library_read(corpus_path, 4194304);
                if corpus.ok { winmd_sha256_hex(corpus.data, corpus.length, corpus_digest); }
                bool bound = corpus.ok && corpus_digest.ok && corpus_digest.length == 64 && sh39_release_hex(corpus_hash, 64) && d_buffer_text(corpus_digest) == corpus_hash;
                d_buffer_destroy(corpus); valid = sh39_release_issue(bound, "current frozen corpus specification differs", errors) &&
                    sh39_release_comparators(d_buffer_text(source), compiler_hash, corpus_hash, names, samples, errors);
            }
        }
        immutable = digest.length == 64 && sh39_library_hash(filename, d_buffer_text(digest));
        if corpus_path != "" { immutable = corpus_digest.length == 64 && sh39_library_hash(corpus_path, d_buffer_text(corpus_digest)) && immutable; }
    }
    bool complete = valid && immutable && errors.ok;
    d_put(receipt, "{\"schema\":\"openc.sh39.release_evidence_receipt.v1\",\"implementation_language\":\"OpenC\",\"operation\":\"verify-evidence\",\"scope\":\"local-content-and-digest-not-hosted-provenance-or-candidate-eligibility\",\"foreign_runtime_invoked\":false,\"network_accessed\":false,\"publication_attempted\":false,\"release_authorized\":false,\"kind\":");
    sh39_library_json(receipt, kind); d_put(receipt, ",\"report\":"); sh39_library_json(receipt, relative); d_put(receipt, ",\"report_bytes\":"); d_put_usize(receipt, source.length);
    d_put(receipt, ",\"report_sha256\":"); sh39_library_json(receipt, d_buffer_text(digest)); d_put(receipt, ",\"compiler_sha256\":"); sh39_library_json(receipt, compiler_hash);
    d_put(receipt, ",\"corpus_sha256\":"); sh39_library_json(receipt, d_buffer_text(corpus_digest)); d_put(receipt, ",\"input_unchanged\":"); native_put_bool(receipt, immutable);
    d_put(receipt, ",\"diagnostics\":"); sh39_library_json(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, complete); d_put(receipt, "}\n");
    bool written = fresh && sh39_library_write(sh39_library_join(output, "release-receipt.json"), receipt);
    d_buffer_destroy(source); d_buffer_destroy(digest); d_buffer_destroy(corpus_digest); return complete && receipt.ok && written;
}

unsafe i32 sh39_release_command() {
    text root = ""; text request_path = ""; text output = ""; usize index = 2;
    while index < process.argument_count() {
        text argument = process.argument(index);
        if cli_has_prefix(argument, "--root=") { if root != "" { return 64; } root = cli_remove_prefix(argument, "--root="); }
        else if cli_has_prefix(argument, "--request=") { if request_path != "" { return 64; } request_path = cli_remove_prefix(argument, "--request="); }
        else if cli_has_prefix(argument, "--output=") { if output != "" { return 64; } output = cli_remove_prefix(argument, "--output="); }
        else { return 64; } index = index + 1;
    }
    if root == "" || request_path == "" || output == "" { io.error("usage: openc tool release --root=ROOT --request=JSON --output=FRESH_DIRECTORY\n"); return 64; }
    text absolute_root = sh39_workflow_absolute(root); text absolute_request = sh39_workflow_absolute(request_path); text absolute_output = sh39_workflow_absolute(output);
    if absolute_root == "" || absolute_request == "" || absolute_output == "" { return 64; }
    scope sh28_platform_release_text(absolute_root); scope sh28_platform_release_text(absolute_request); scope sh28_platform_release_text(absolute_output);
    root = absolute_root; request_path = absolute_request; output = absolute_output;
    if sh39_library_attributes(output) != 4294967295 { io.error("release output must be fresh; existing evidence not modified\n"); return 1; }
    DBuffer request = sh39_library_read(request_path, 1048576); ptr byte request_owner = reinterpret(ptr byte, &request); scope d_buffer_destroy_owner(request_owner);
    if !request.ok { io.error("release request unreadable or over 1 MiB\n"); return 1; }
    DBuffer receipt = d_buffer_create(1048576); ptr byte receipt_owner = reinterpret(ptr byte, &receipt); scope d_buffer_destroy_owner(receipt_owner);
    bool complete = sh39_release_request(root, d_buffer_text(request), output, receipt); io.print(d_buffer_text(receipt)); if complete { return 0; } return 1;
}


unsafe bool sh39_release_local_request(text root, text request, text output, ref DBuffer receipt) {
    DBuffer errors = d_buffer_create(4096); DBuffer qualification = d_buffer_create(1); DBuffer digest = d_buffer_create(65);
    DBuffer local_receipt = d_buffer_create(131072); DBuffer executor = d_buffer_create(65);
    ptr byte errors_owner = reinterpret(ptr byte, &errors); scope d_buffer_destroy_owner(errors_owner);
    ptr byte qualification_owner = reinterpret(ptr byte, &qualification); scope d_buffer_destroy_owner(qualification_owner);
    ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    ptr byte local_owner = reinterpret(ptr byte, &local_receipt); scope d_buffer_destroy_owner(local_owner);
    ptr byte executor_owner = reinterpret(ptr byte, &executor); scope d_buffer_destroy_owner(executor_owner);
    text relative = sh39_library_field(request, "qualification"); text expected = sh39_library_field(request, "qualification_sha256");
    bool parsed = sh39_release_object(request, "\nschema\noperation\nqualification\nqualification_sha256\n", 4) &&
        sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" && sh39_library_field(request, "operation") == "verify-local" &&
        sh39_release_relative(relative) && sh39_release_hex(expected, 64);
    bool fresh = output != "" && sh39_library_attributes(output) == 4294967295 && sh39_library_mkdir(output);
    bool valid = sh39_release_issue(parsed, "invalid verify-local request/schema/path/hash", errors) && fresh;
    bool unchanged = false;
    if valid {
        text filename = sh39_release_input(root, relative); d_buffer_destroy(qualification); qualification = sh39_library_read(filename, 4194304);
        if qualification.ok { winmd_sha256_hex(qualification.data, qualification.length, digest); }
        valid = sh39_release_issue(qualification.ok && digest.ok && digest.length == 64 && d_buffer_text(digest) == expected &&
            sh39_release_object(d_buffer_text(qualification), "", 0), "qualification input bytes/digest/JSON differ", errors);
        valid = cli_workflow_sha256(process.executable_path(), executor) && executor.length == 64 && valid;
        if valid {
            valid = sh39_release_local_verification(root, d_buffer_text(qualification), sh39_library_join(output, "verified-local"), local_receipt);
            unchanged = sh39_library_hash(filename, expected);
            valid = sh39_release_issue(unchanged, "qualification input changed during local verification", errors) && valid;
        }
    }
    bool complete = valid && unchanged && errors.ok && local_receipt.ok && executor.ok;
    d_put(receipt, "{\"schema\":\"openc.sh39.release_local_request_receipt.v1\",\"implementation_language\":\"OpenC\",\"operation\":\"verify-local\",\"scope\":\"retained-local-archive-content-not-new-qualification-or-hosted-provenance\",\"foreign_runtime_invoked\":false,\"network_accessed\":false,\"publication_attempted\":false,\"release_authorized\":false,\"qualification_claimed\":false,\"qualification\":");
    sh39_library_json(receipt, relative); d_put(receipt, ",\"qualification_sha256\":"); sh39_library_json(receipt, d_buffer_text(digest));
    d_put(receipt, ",\"executing_tool_sha256\":"); sh39_library_json(receipt, d_buffer_text(executor));
    d_put(receipt, ",\"input_unchanged\":"); native_put_bool(receipt, unchanged); d_put(receipt, ",\"local_result\":");
    if local_receipt.length != 0 && sh39_json_valid(d_buffer_text(local_receipt)) { d_put(receipt, d_buffer_text(local_receipt)); } else { d_put(receipt, "null"); }
    d_put(receipt, ",\"diagnostics\":"); sh39_library_json(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, complete); d_put(receipt, "}\n");
    bool written = fresh && sh39_library_write(sh39_library_join(output, "release-receipt.json"), receipt);
    return complete && written && receipt.ok;
}
