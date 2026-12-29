import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_release_send_test_case(text source, text target, usize write, usize index) {
    usize input; usize length; status opened = sh39_release_stream_open(source, out input, out length); if !opened.ok { return false; } scope sh39_release_handle_close(input);
    usize output; status created = sh39_release_stream_create(target, out output); if !created.ok { return false; }
    text expected = "198fe22858bf90dd34cba065bf3e3d4680918f930e94ce51807b9b3055f2eb1e";
    if index == 1 { expected = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"; }
    Sh39ReleaseWriter writer = Sh39ReleaseWriter{procedure = write, target = output, arity = 5, timeouts = 0, piece = 4093};
    usize started = process.monotonic_milliseconds(); usize timeout = 30000; usize bytes = length;
    if index == 2 { started = 0; timeout = 1; }
    if index == 3 { timeout = 1; writer.piece = 1; }
    if index == 4 { writer.target = 0; }
    if index == 5 { bytes = length + 1; }
    if index == 6 { writer.arity = 3; }
    if index == 7 { bytes = 536870913; }
    if index == 8 { expected = "0000000000000000000000000000000000000000000000000000000000000000"; }
    bool sent = sh39_release_send_file(input, bytes, expected, writer, started, timeout); sh39_release_handle_close(output);
    usize written; status measured = sh39_file_size(target, out written); if !measured.ok { return false; }
    bool valid = sent == (index <= 1);
    if index <= 1 { valid = valid && written == length && sh39_release_file_matches(target, length, expected); }
    if index == 2 || index == 4 || index == 6 || index == 7 { valid = valid && written == 0; }
    if index == 3 || index == 5 { valid = valid && written < bytes; }
    if index == 8 { valid = valid && written == length && sh39_release_file_matches(target, length, "198fe22858bf90dd34cba065bf3e3d4680918f930e94ce51807b9b3055f2eb1e"); }
    return valid;
}

unsafe void sh39_release_upload_cases(ref Sh39ReferenceGate gate) {
    usize library; status loaded = sh28_platform_library_open("kernel32.dll", out library); if !loaded.ok { sh39_gate_assert(gate, "upload-writer-library-loaded", false); return; }
    scope sh28_platform_library_close(library); usize write; status resolved = sh28_platform_symbol(library, "WriteFile", out write);
    if !resolved.ok { sh39_gate_assert(gate, "upload-writer-procedure-resolved", false); return; }
    usize length = 1048593; ptr byte data = memory.alloc(length); if data == null { sh39_gate_assert(gate, "upload-pattern-buffer-owned", false); return; } scope memory.free(data);
    usize index = 0; while index < length { *(data + index) = cast_unchecked(byte, cast(u8, index % 256)); index = index + 1; }
    text source = sh39_library_join(gate.output, "upload-source.bin"); text empty = sh39_library_join(gate.output, "upload-empty.bin");
    scope sh28_platform_release_text(source); scope sh28_platform_release_text(empty);
    status seeded = sh39_release_file_write_new(source, data, length); status zero = sh39_release_file_write_new(empty, data, 0);
    bool ready = seeded.ok && zero.ok; index = 0;
    while index < 9 {
        DBuffer name = d_buffer_create(64); d_put(name, "bounded-upload-stream-"); d_put_usize(name, index);
        text target = sh39_library_join(gate.output, d_buffer_text(name)); text input = source; if index == 1 { input = empty; }
        sh39_gate_case(gate, d_buffer_text(name), ready && sh39_release_send_test_case(input, target, write, index));
        sh28_platform_release_text(target); d_buffer_destroy(name); index = index + 1;
    }
    sh39_gate_case(gate, "upload-partial-zero-oversized-and-failed-progress-contract", sh39_release_send_progress(17, 7, 1) &&
        sh39_release_send_progress(17, 17, 1) && !sh39_release_send_progress(17, 0, 1) && !sh39_release_send_progress(17, 18, 1) && !sh39_release_send_progress(17, 7, 0));
    Sh39ReleaseHttpOptions options = sh39_release_api_options("/repos/BoQsc/OpenC-Programming-Language/releases/1/assets?name=OpenC-test.zip");
    options.host = "uploads.github.com"; options.method = "POST"; options.token = "fixture-not-sent"; options.expected_status = 201;
    options.content_type = "application/octet-stream"; options.body_file = source; options.body_bytes = length;
    options.body_sha256 = "198fe22858bf90dd34cba065bf3e3d4680918f930e94ce51807b9b3055f2eb1e"; index = 0;
    while index < 3 {
        if index == 1 { options.body_bytes = length + 1; }
        if index == 2 { options.body_bytes = length; options.body_sha256 = "0000000000000000000000000000000000000000000000000000000000000000"; }
        usize handle; status preflight = sh39_release_upload_open(options, out handle); bool valid = ready && preflight.ok == (index == 0);
        if preflight.ok { sh39_release_handle_close(handle); } else { valid = valid && preflight.code == 2; }
        DBuffer name = d_buffer_create(64); d_put(name, "upload-preflight-byte-and-digest-binding-"); d_put_usize(name, index);
        sh39_gate_case(gate, d_buffer_text(name), valid); d_buffer_destroy(name); index = index + 1;
    }
    options.body_sha256 = "198fe22858bf90dd34cba065bf3e3d4680918f930e94ce51807b9b3055f2eb1e"; options.body_bytes = 536870912;
    bool policy = sh39_release_exchange_policy(options, "owned-response"); options.body_bytes = 536870913;
    policy = policy && !sh39_release_exchange_policy(options, "owned-response"); options.body_bytes = length; options.host = "api.github.com";
    policy = policy && !sh39_release_exchange_policy(options, "owned-response"); options.host = "uploads.github.com"; options.redirects = true;
    policy = policy && !sh39_release_exchange_policy(options, "owned-response"); options.redirects = false; options.token = "";
    policy = policy && !sh39_release_exchange_policy(options, "owned-response"); options.token = "fixture-not-sent"; options.body_file = ""; options.body_sha256 = "";
    options.body = data; options.body_bytes = 4194305; policy = policy && !sh39_release_exchange_policy(options, "owned-response");
    policy = policy && sh39_release_upload_path("/repos/BoQsc/OpenC-Programming-Language/releases/1/assets?name=OpenC-test.zip") &&
        !sh39_release_upload_path("/repos/BoQsc/OpenC-Programming-Language/releases/0/assets?name=test.zip") &&
        !sh39_release_upload_path("/repos/BoQsc/OpenC-Programming-Language/releases/1/assets?name=../test.zip") &&
        !sh39_release_upload_path("/repos/BoQsc/OpenC-Programming-Language/releases/1/assets?name=test.zip&other=1");
    sh39_gate_case(gate, "upload-fixed-host-path-token-body-and-original-json-bounds", policy);
}

unsafe void sh39_release_hosted_fixture(ref DBuffer qualification) {
    text digest = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb";
    d_put(qualification, "{\"schema\":\"openc.sh27.release_qualification.v1\",\"compiler_source_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"compiler_sha256\":");
    cli_json_text(qualification, digest); d_put(qualification, ",\"corpus_sha256\":"); cli_json_text(qualification, digest);
    d_put(qualification, ",\"function_scale_sha256\":"); cli_json_text(qualification, digest); d_put(qualification, ",\"file_scale_sha256\":"); cli_json_text(qualification, digest);
    d_put(qualification, ",\"proofs\":["); usize index = 0;
    while index < 5 {
        if index != 0 { d_put_byte(qualification, 44); }
        text kind = "production"; if index >= 2 { kind = "modules"; } if index == 4 { kind = "representative"; }
        d_put(qualification, "{\"kind\":"); cli_json_text(qualification, kind);
        d_put(qualification, ",\"run_id\":22,\"attempt\":"); d_put_usize(qualification, index + 1);
        d_put(qualification, ",\"artifact_id\":"); d_put_usize(qualification, 100 + index);
        d_put(qualification, ",\"artifact_sha256\":"); cli_json_text(qualification, digest); d_put_byte(qualification, 125); index = index + 1;
    }
    d_put(qualification, "]}");
}

unsafe bool sh39_release_hosted_test_archive(text output, ref Sh39ReferenceGate gate) {
    text source = sh39_library_join(output, "archive-source"); text archive = sh39_library_join(output, "archive-a.zip");
    text extracted = sh39_library_join(output, "extracted-a"); text duplicate = sh39_library_join(output, "extracted-duplicate");
    text invalid_source = sh39_library_join(output, "invalid-source"); text invalid_output = sh39_library_join(output, "extracted-invalid");
    text collision = sh39_library_join(output, "extracted-collision");
    text document = "{\"status\":\"PASS\",\"compiler\":{\"sha256\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\"}}";
    bool seeded = sh39_library_mkdir(source) && sh39_library_mkdir(extracted) && sh39_library_mkdir(duplicate) && sh39_library_mkdir(invalid_source) &&
        sh39_library_mkdir(invalid_output) && sh39_library_mkdir(collision) &&
        sh39_release_assembly_test_write(source, "nested/representative-medium.json", document) &&
        sh39_release_assembly_test_write(source, "trace.LoG", "raw\0世界\n") && sh39_release_assembly_test_write(source, "skip.exe", "not evidence");
    sh39_gate_case(gate, "fresh-raw-proof-fixtures", seeded);
    DBuffer bindings = d_buffer_create(65536); DBuffer documents = d_buffer_create(1048576); DBuffer errors = d_buffer_create(16384);
    DBuffer qualification = d_buffer_create(16384); sh39_release_hosted_fixture(qualification);
    bool positive = seeded && sh39_release_evidence_archive(source, archive, bindings) && sh39_release_hosted_archive(archive, extracted, "representative", documents, errors) &&
        sh39_release_hosted_documents(d_buffer_text(qualification), "representative", d_buffer_text(documents), errors) &&
        sh39_library_attributes(sh39_library_join(extracted, "trace.LoG")) != 4294967295 && sh39_library_attributes(sh39_library_join(extracted, "skip.exe")) == 4294967295;
    sh39_gate_case(gate, "real-zip-crc-raw-mixed-case-filter-and-proof-validation", positive);
    bool added = sh39_release_assembly_test_write(source, "other/representative-medium.json", document);
    text duplicate_archive = sh39_library_join(output, "archive-duplicate.zip"); documents.length = 0; errors.length = 0; bindings.length = 0;
    bool ambiguous = added && sh39_release_evidence_archive(source, duplicate_archive, bindings) &&
        !sh39_release_hosted_archive(duplicate_archive, duplicate, "representative", documents, errors) && native_contains(d_buffer_text(errors), "ambiguous");
    sh39_gate_case(gate, "two-valid-proof-basename-matches-rejected", ambiguous);
    text invalid_archive = sh39_library_join(output, "archive-invalid.zip"); documents.length = 0; errors.length = 0; bindings.length = 0;
    bool malformed = sh39_release_assembly_test_write(invalid_source, "representative-medium.json", "not JSON\n") &&
        sh39_release_evidence_archive(invalid_source, invalid_archive, bindings) && !sh39_release_hosted_archive(invalid_archive, invalid_output, "representative", documents, errors) &&
        sh39_library_attributes(sh39_library_join(invalid_output, "representative-medium.json")) != 4294967295;
    sh39_gate_case(gate, "malformed-proof-remains-raw-evidence-but-cannot-qualify", malformed);
    text sentinel = sh39_library_join(collision, "nested/representative-medium.json"); DBuffer before = d_buffer_create(65);
    documents.length = 0; errors.length = 0;
    bool preserved = sh39_release_assembly_test_write(collision, "nested/representative-medium.json", "owned sentinel\n") && cli_workflow_sha256(sentinel, before) &&
        !sh39_release_hosted_archive(archive, collision, "representative", documents, errors) && sh39_hash_matches(sentinel, d_buffer_text(before));
    sh39_gate_case(gate, "existing-extraction-file-never-overwritten", preserved);
    d_buffer_destroy(before); d_buffer_destroy(bindings); d_buffer_destroy(documents); d_buffer_destroy(errors); d_buffer_destroy(qualification);
    sh28_platform_release_text(source); sh28_platform_release_text(archive); sh28_platform_release_text(extracted); sh28_platform_release_text(duplicate);
    sh28_platform_release_text(invalid_source); sh28_platform_release_text(invalid_output); sh28_platform_release_text(collision);
    sh28_platform_release_text(duplicate_archive); sh28_platform_release_text(invalid_archive); sh28_platform_release_text(sentinel);
    return seeded && positive && ambiguous && malformed && preserved;
}

unsafe void sh39_release_hosted_cache_cases(ref Sh39ReferenceGate gate) {
    text cache = sh39_library_join(gate.output, "read-only-cache"); text source = sh39_library_join(cache, "100.zip");
    bool ready = sh39_library_mkdir(cache) && sh39_write_new(source, "native cached binary\0世界\n");
    DBuffer hash = d_buffer_create(65); ready = ready && cli_workflow_sha256(source, hash);
    usize measured_bytes; status measured = sh39_file_size(source, out measured_bytes);
    usize bytes = 0; if measured.ok { bytes = measured_bytes; } ready = ready && measured.ok;
    usize software_bytes; text software_hash;
    status software = sh39_release_file_hash_mode(source, 536870912, false, out software_bytes, out software_hash);
    bool software_equal = false;
    if software.ok { software_equal = software_bytes == bytes && software_hash == d_buffer_text(hash); sh28_platform_release_text(software_hash); }
    sh39_gate_assert(gate, "bounded-software-hash-remains-equal-to-platform-provider", ready && software_equal);
    usize index = 0;
    while index < 4 {
        DBuffer proof = d_buffer_create(256); d_put(proof, "{\"artifact_id\":100,\"artifact_sha256\":");
        text expected_hash = d_buffer_text(hash); if index == 1 { expected_hash = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; }
        cli_json_text(proof, expected_hash); d_put_byte(proof, 125);
        DBuffer metadata = d_buffer_create(64); d_put(metadata, "{\"size_in_bytes\":"); usize expected_bytes = bytes;
        if index == 2 { expected_bytes = bytes + 1; } d_put_usize(metadata, expected_bytes); d_put_byte(metadata, 125);
        DBuffer label = d_buffer_create(32); d_put(label, "cached-copy-"); d_put_usize(label, index); text target = sh39_library_join(gate.output, d_buffer_text(label)); d_buffer_destroy(label);
        DBuffer sentinel = d_buffer_create(65); bool existing = true;
        if index == 3 { existing = sh39_write_new(target, "owned existing destination\n") && cli_workflow_sha256(target, sentinel); }
        DBuffer transfers = d_buffer_create(4096);
        bool accepted = ready && existing && proof.ok && metadata.ok && sh39_release_hosted_archive_transfer(cache,
            "/repos/BoQsc/OpenC-Programming-Language/actions/artifacts/100/zip", "fixture-must-never-be-sent", target, d_buffer_text(proof), d_buffer_text(metadata), transfers);
        bool valid = ready && existing && accepted == (index == 0) && sh39_hash_matches(source, d_buffer_text(hash));
        if index == 0 { valid = valid && sh39_hash_matches(target, d_buffer_text(hash)) && native_contains(d_buffer_text(transfers), "cached-artifact"); }
        if index == 1 || index == 2 { valid = valid && sh39_library_attributes(target) == 4294967295 && native_contains(d_buffer_text(transfers), "cached-artifact"); }
        if index == 3 { valid = valid && transfers.length == 0 && sh39_hash_matches(target, d_buffer_text(sentinel)); }
        DBuffer case_id = d_buffer_create(64); d_put(case_id, "read-only-cached-artifact-case-"); d_put_usize(case_id, index);
        sh39_gate_case(gate, d_buffer_text(case_id), valid); d_buffer_destroy(case_id);
        if index < 3 {
            DBuffer unused_name = d_buffer_create(64); d_put(unused_name, "uncopied-cache-"); d_put_usize(unused_name, index); text unused_target = sh39_library_join(gate.output, d_buffer_text(unused_name));
            text selected; status acquired = sh39_release_hosted_archive_acquire(cache, "/repos/BoQsc/OpenC-Programming-Language/actions/artifacts/100/zip", "fixture-must-never-be-sent", unused_target, d_buffer_text(proof), d_buffer_text(metadata), transfers, out selected);
            bool reused = acquired.ok == (index == 0) && sh39_library_attributes(unused_target) == 4294967295 && sh39_hash_matches(source, d_buffer_text(hash));
            if acquired.ok { reused = reused && selected == source; sh28_platform_release_text(selected); }
            sh39_gate_case(gate, d_buffer_text(unused_name), reused); sh28_platform_release_text(unused_target); d_buffer_destroy(unused_name);
        }
        d_buffer_destroy(proof); d_buffer_destroy(metadata); d_buffer_destroy(sentinel); d_buffer_destroy(transfers); sh28_platform_release_text(target); index = index + 1;
    }
    d_buffer_destroy(hash); sh28_platform_release_text(cache); sh28_platform_release_text(source);
}

unsafe void sh39_release_hosted_lane_cases(text root, ref Sh39ReferenceGate gate) {
    text filename = sh39_library_join(root, "tests/sh39/release-automation/evidence-inventory.json"); scope sh28_platform_release_text(filename);
    DBuffer inventory = sh39_library_read(filename, 4194304); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    bool bound = inventory.ok && sh39_gate_bind(gate, "tests/sh39/release-automation/evidence-inventory.json") &&
        sh39_library_hash(filename, "1477aa9f7e418be32200d5bbbb60dcb64613661d384c868253305c90246ae47b");
    sh39_gate_assert(gate, "retained-parity-positive-fixtures-bound-without-rewriting-original-47-cases", bound);
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(d_buffer_text(inventory), "rows"); usize tested = 0;
    while bound && !state.failed && tested < 2 {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        text kind = sh39_library_field(row, "kind");
        if sh39_library_raw(row, "expected") != "true" || (kind != "production" && kind != "scaling") { continue; }
        text original = sh39_library_raw(row, "report"); text names = sh39_library_raw(row, "names");
        usize samples = 20; if kind == "scaling" { samples = 5; } usize mode = 0;
        while mode < 2 {
            DBuffer changed = d_buffer_create(text.byte_length(original) + 8192); DBuffer errors = d_buffer_create(4096);
            text[7] fields = {"schema", "status", "tools", "corpus", "missing_tools", "checks", "ratios"};
            d_put_byte(changed, 123); usize field = 0;
            while field < 7 {
                if field != 0 { d_put_byte(changed, 44); }
                cli_json_text(changed, fields[field]); d_put_byte(changed, 58); d_put(changed, sh39_library_raw(original, fields[field])); field = field + 1;
            }
            d_put(changed, ",\"lanes\":{\"one_source_edit\":{},\"parallel_projects\":{},\"openc_complete_self_build\":{}");
            JsonState lane_state = JsonState{cursor = 0, failed = false}; usize lane_index = 0;
            while !lane_state.failed {
                text value = sh39_library_next(names, lane_state); if value == "" { break; }
                text name = sh39_library_decode(value);
                if mode == 0 || lane_index != 0 {
                    d_put_byte(changed, 44); cli_json_text(changed, name); d_put_byte(changed, 58); d_put(changed, sh39_library_raw(sh39_library_raw(original, "lanes"), name));
                }
                lane_index = lane_index + 1;
            }
            d_put(changed, "}}");
            bool accepted = changed.ok && !lane_state.failed && sh39_release_comparators(d_buffer_text(changed), sh39_library_field(row, "compiler_sha256"), sh39_library_field(row, "corpus_sha256"), names, samples, errors);
            text label = "-diagnostic-lanes-accepted"; if mode == 1 { label = "-diagnostic-lanes-cannot-hide-missing-required-lane"; }
            sh39_gate_case(gate, text.concat(kind, label), changed.ok && !lane_state.failed && accepted == (mode == 0));
            d_buffer_destroy(changed); d_buffer_destroy(errors); mode = mode + 1;
        }
        tested = tested + 1;
    }
    sh39_gate_assert(gate, "both-production-and-five-sample-regressions-executed", !state.failed && tested == 2);
}

unsafe bool sh39_release_hosted_tests(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-release-hosted", false);
    sh39_gate_assert(gate, "embedded-hosted-acquisition-and-regression-implementations-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_hosted.p") &&
        sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_hosted_tests.p"));
    DBuffer qualification = d_buffer_create(16384); sh39_release_hosted_fixture(qualification);
    text spec = d_buffer_text(qualification); JsonState state = JsonState{cursor = 0, failed = false}; text proof = sh39_library_next(sh39_library_raw(spec, "proofs"), state);
    text source = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    text attempt = "{\"id\":22,\"head_sha\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"run_attempt\":1,\"status\":\"completed\",\"conclusion\":\"success\"}";
    text metadata = "{\"id\":100,\"workflow_run\":{\"id\":22,\"head_sha\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"},\"size_in_bytes\":4096,\"expired\":false,\"name\":\"fixture-22-1\",\"digest\":\"sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\"}";
    sh39_gate_case(gate, "five-distinct-artifacts-two-independent-production-module-attempts", qualification.ok && sh39_release_hosted_shape(spec));
    sh39_gate_case(gate, "workflow-attempt-and-artifact-positive-binding", sh39_release_hosted_metadata(proof, source, attempt, metadata));
    text[14] shape_from = {"openc.sh27.release_qualification.v1", "\"compiler_source_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"", "\"compiler_sha256\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\"",
        "\"run_id\":22", "\"attempt\":1", "\"artifact_id\":100", "\"artifact_id\":101", "\"attempt\":2", "\"kind\":\"representative\"", "\"proofs\":[",
        "\"artifact_id\":102", "\"attempt\":3", "\"run_id\":22", "\"artifact_sha256\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\""};
    text[14] shape_to = {"wrong", "\"compiler_source_commit\":\"short\"", "\"compiler_sha256\":\"short\"", "\"run_id\":0", "\"attempt\":0", "\"artifact_id\":0", "\"artifact_id\":100", "\"attempt\":1", "\"kind\":\"modules\"", "\"proofs\":[],\"unused\":[", "\"artifact_id\":102.0", "\"attempt\":\"3\"", "\"run_id\":-22", "\"artifact_sha256\":\"short\""};
    usize index = 0;
    while index < 14 {
        DBuffer changed = d_buffer_create(32768); sh39_library_replace(changed, spec, shape_from[index], shape_to[index]);
        sh39_gate_case(gate, text.concat("qualification-shape-reject-", shape_to[index]), changed.ok && d_buffer_text(changed) != spec && !sh39_release_hosted_shape(d_buffer_text(changed)));
        d_buffer_destroy(changed); index = index + 1;
    }
    text[15] metadata_from = {"\"id\":100", "\"id\":22", "\"size_in_bytes\":4096", "\"size_in_bytes\":4096", "\"expired\":false", "\"expired\":false", "fixture-22-1", "sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
        "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "\"id\":100", "\"id\":100", "\"size_in_bytes\":4096", "\"expired\":false", "fixture-22-1", "\"workflow_run\":"};
    text[15] metadata_to = {"\"id\":101", "\"id\":23", "\"size_in_bytes\":0", "\"size_in_bytes\":536870913", "\"expired\":true", "\"expired\":null", "fixture-22-2", "sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
        "cccccccccccccccccccccccccccccccccccccccc", "\"id\":100.0", "\"id\":\"100\"", "\"size_in_bytes\":-1", "\"expired\":\"false\"", "fixture-122-1", "\"unbound_workflow\":"};
    index = 0;
    while index < 15 {
        DBuffer changed = d_buffer_create(32768); sh39_library_replace(changed, metadata, metadata_from[index], metadata_to[index]);
        sh39_gate_case(gate, text.concat("artifact-metadata-reject-", metadata_to[index]), changed.ok && d_buffer_text(changed) != metadata && !sh39_release_hosted_metadata(proof, source, attempt, d_buffer_text(changed)));
        d_buffer_destroy(changed); index = index + 1;
    }
    text[6] attempt_from = {"\"id\":22", "\"run_attempt\":1", "completed", "success", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "\"run_attempt\":1"};
    text[6] attempt_to = {"\"id\":23", "\"run_attempt\":2", "queued", "failure", "cccccccccccccccccccccccccccccccccccccccc", "\"run_attempt\":\"1\""};
    index = 0;
    while index < 6 {
        DBuffer changed = d_buffer_create(32768); sh39_library_replace(changed, attempt, attempt_from[index], attempt_to[index]);
        sh39_gate_case(gate, text.concat("workflow-attempt-reject-", attempt_to[index]), changed.ok && d_buffer_text(changed) != attempt && !sh39_release_hosted_metadata(proof, source, d_buffer_text(changed), metadata));
        d_buffer_destroy(changed); index = index + 1;
    }
    text[8] extensions = {"raw.JsOn", "raw.LoG", "raw.TxT", "raw.json.exe", "json", "x.json", "x.log", "x.txt"};
    index = 0;
    while index < 8 {
        bool expected = index != 3 && index != 4;
        sh39_gate_case(gate, text.concat("retained-extension-", extensions[index]), sh39_release_hosted_extension(extensions[index]) == expected); index = index + 1;
    }
    sh39_release_hosted_test_archive(gate.output, gate); sh39_release_hosted_lane_cases(root, gate); sh39_release_hosted_cache_cases(gate); sh39_release_upload_cases(gate); d_buffer_destroy(qualification);
    bool passed = sh39_gate_finish(gate, 75, report); sh39_gate_destroy(gate); return passed;
}

unsafe i32 sh39_release_hosted_check_command() {
    if process.argument_count() != 4 { io.error("usage: openc tool release-hosted-check ROOT FRESH_OUTPUT\n"); return 64; }
    DBuffer report = d_buffer_create(1048576);
    bool passed = sh39_release_hosted_tests(process.executable_path(), process.argument(2), process.argument(3), report);
    io.print(d_buffer_text(report)); d_buffer_destroy(report); if passed { return 0; } return 1;
}
