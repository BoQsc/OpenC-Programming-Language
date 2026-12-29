import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_release_approved_metadata(text approved, text metadata, text attempt) {
    usize identifier = sh39_release_positive(approved, "id"); usize run = sh39_release_positive(approved, "run_id"); usize number = sh39_release_positive(approved, "attempt");
    text commit = sh39_library_field(approved, "release_commit"); DBuffer name = d_buffer_create(128);
    d_put(name, "OpenC-1.0.1-release-candidate-"); d_put_usize(name, run); d_put_byte(name, 45); d_put_usize(name, number);
    bool valid = identifier != 0 && run != 0 && number != 0 && sh39_release_hex(commit, 40) && sh39_release_hex(sh39_library_field(approved, "sha256"), 64) &&
        sh39_release_object(metadata, "", 0) && sh39_release_object(attempt, "", 0) && sh39_release_positive(metadata, "id") == identifier &&
        sh39_library_raw(metadata, "expired") == "false" && sh39_release_positive(metadata, "size_in_bytes") != 0 && sh39_release_positive(metadata, "size_in_bytes") <= 536870912 &&
        sh39_library_field(metadata, "digest") == text.concat("sha256:", sh39_library_field(approved, "sha256")) &&
        sh39_library_field(metadata, "name") == d_buffer_text(name) && sh39_release_positive(sh39_library_raw(metadata, "workflow_run"), "id") == run &&
        sh39_library_field(sh39_library_raw(metadata, "workflow_run"), "head_sha") == commit && sh39_release_positive(attempt, "id") == run &&
        sh39_release_positive(attempt, "run_attempt") == number && sh39_library_field(attempt, "head_sha") == commit &&
        sh39_library_field(attempt, "status") == "completed" && sh39_library_field(attempt, "conclusion") == "success";
    d_buffer_destroy(name); return valid;
}

unsafe bool sh39_release_approved_member(text name, bool directory) {
    if directory { return name == "release-assets"; }
    if name == "publication-set-verification.json" { return true; }
    if !cli_has_prefix(name, "release-assets/") { return false; }
    return sh39_release_asset_name_valid(cli_remove_prefix(name, "release-assets/"), "1.0.1");
}

unsafe bool sh39_release_approved_extract(text archive, text output, ref DBuffer errors) {
    if sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return sh39_release_issue(false, "approved extraction output must be fresh", errors); }
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open_limits(archive, zip, 536870912, 64);
    Sh39ReleaseIndex seen = sh39_release_index_create(); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope sh39_release_index_destroy(seen_owner);
    DBuffer names = d_buffer_create(524288); DBuffer key = d_buffer_create(65); DBuffer folded = d_buffer_create(589816);
    Sh39ReleaseCaseFold table = sh39_release_casefold_create(); scope memory.free(table.rows);
    usize total = 0; usize files = 0; bool valid = opened.ok && seen.data != null && table.ok;
    while valid && zip.ordinal < zip.entries {
        Sh39ReleaseZipEntry entry; names.length = 0; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { valid = false; break; }
        folded.length = 0;
        valid = sh39_release_approved_member(entry.name, entry.directory) && sh39_release_casefold(entry.name, table, folded) &&
            sh39_release_name_hash(d_buffer_text(folded), key) && sh39_release_index_add(seen, d_buffer_text(key), entry.bytes, "") && entry.bytes <= 536870912 - total;
        if !valid { break; }
        total = total + entry.bytes;
        text target = sh39_library_join(output, entry.name);
        if entry.directory { valid = entry.bytes == 0 && cli_release_ensure_directory(target); }
        else {
            text parent = path.directory(target); valid = cli_release_ensure_directory(parent);
            if valid {
                text digest; status unpacked = sh39_release_unpack_slice_bounded(archive, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, target, 536870912, out digest);
                valid = unpacked.ok; if unpacked.ok { sh28_platform_release_text(digest); }
            }
            if valid { files = files + 1; }
        }
        sh28_platform_release_text(target);
    }
    valid = valid && zip.ok && zip.ordinal == zip.entries && files == 17 && names.ok && key.ok && folded.ok;
    d_buffer_destroy(names); d_buffer_destroy(key); d_buffer_destroy(folded);
    return sh39_release_issue(valid, "approved candidate ZIP path, member, CRC, uniqueness or expanded-byte coverage differs", errors);
}

unsafe bool sh39_release_approved_receipt(text directory, text intent, ref DBuffer snapshot, ref DBuffer errors) {
    text approved = sh39_library_raw(intent, "candidate_artifact"); text commit = sh39_library_field(approved, "release_commit");
    text filename = sh39_library_join(directory, "publication-set-verification.json"); DBuffer receipt = sh39_library_read(filename, 4194304); sh28_platform_release_text(filename);
    bool valid = receipt.ok && sh39_release_object(d_buffer_text(receipt), "", 0) && sh39_library_field(d_buffer_text(receipt), "schema") == "openc.sh27.publication_set.v1" &&
        sh39_library_field(d_buffer_text(receipt), "status") == "PASS" && sh39_library_field(d_buffer_text(receipt), "compiler_sha256") == sh39_library_field(intent, "expected_compiler_sha256") &&
        sh39_library_field(d_buffer_text(receipt), "release_commit") == commit && sh39_library_raw(d_buffer_text(receipt), "independent_asset_sets_byte_equal") == "true";
    text assets = sh39_library_join(directory, "release-assets");
    valid = valid && sh39_release_verify_set(assets, intent, commit, false, snapshot, errors); sh28_platform_release_text(assets);
    DBuffer payload = d_buffer_create(131072); DBuffer hash = d_buffer_create(65);
    valid = valid && sh39_release_controller_payload(d_buffer_text(snapshot), payload) && sh39_release_name_hash(d_buffer_text(payload), hash) &&
        d_buffer_text(hash) == sh39_library_field(approved, "payload_manifest_sha256");
    d_buffer_destroy(receipt); d_buffer_destroy(payload); d_buffer_destroy(hash);
    return sh39_release_issue(valid, "approved candidate receipt, compiler, asset bytes or owner payload-manifest pin differs", errors);
}

unsafe bool sh39_release_approved_source(text root, text intent, ref DBuffer commit, ref DBuffer observations, ref DBuffer errors) {
    DBuffer master = d_buffer_create(128); DBuffer changes = d_buffer_create(1048576); DBuffer command = d_buffer_create(4096);
    text approved = sh39_library_raw(intent, "candidate_artifact"); text base = sh39_library_field(approved, "release_commit");
    bool valid = sh39_release_hex(base, 40) && sh39_release_intent_git(root, "rev-parse --verify HEAD", commit, observations) &&
        sh39_release_intent_git(root, "rev-parse --verify origin/master", master, observations) && sh39_library_same(commit, master);
    d_put(command, "diff --no-ext-diff --no-textconv --name-only "); d_put(command, base); d_put_byte(command, 32); d_put(command, sh39_retained_trim(d_buffer_text(commit))); d_put(command, " --");
    valid = valid && command.ok && sh39_release_intent_git(root, d_buffer_text(command), changes, observations);
    NativeCursor cursor = NativeCursor{value = 0};
    while valid && cursor.value < changes.length {
        TextSpan span = native_next_line(d_buffer_text(changes), cursor); text changed = sh39_retained_trim(project_slice(d_buffer_text(changes), span.start, span.length));
        valid = changed == "" || changed == ".github/release-intent-1.0.1.json";
    }
    d_buffer_destroy(master); d_buffer_destroy(changes); d_buffer_destroy(command);
    return sh39_release_issue(valid, "approved candidate must be on canonical master with only the owner intent changed", errors);
}

unsafe bool sh39_release_approved_request(text root, text request, text output, ref DBuffer receipt) {
    bool cache_present = sh39_library_raw(request, "cache_directory") != ""; usize fields = 6; if cache_present { fields = 7; }
    bool shape = sh39_release_object(request, "\nschema\noperation\nintent\nintent_sha256\nqualification_sha256\nauthenticated\ncache_directory\n", fields) &&
        sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" && sh39_library_field(request, "operation") == "acquire-candidate" &&
        sh39_release_relative(sh39_library_field(request, "intent")) && sh39_digest_valid(sh39_library_field(request, "intent_sha256")) &&
        sh39_digest_valid(sh39_library_field(request, "qualification_sha256")) &&
        (sh39_library_raw(request, "authenticated") == "true" || sh39_library_raw(request, "authenticated") == "false");
    if !shape || sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return false; }
    text cache = text.from_utf8(null, 0); if cache_present { cache = sh39_release_controller_path(root, sh39_library_field(request, "cache_directory")); }
    scope sh28_platform_release_text(cache);
    DBuffer errors = d_buffer_create(65536); DBuffer observations = d_buffer_create(1048576); DBuffer transfers = d_buffer_create(65536); DBuffer snapshot = d_buffer_create(131072);
    DBuffer validation = d_buffer_create(1048576); DBuffer validated = d_buffer_create(1048576); DBuffer commit = d_buffer_create(128); DBuffer image = d_buffer_create(65);
    text intent_path = sh39_release_input(root, sh39_library_field(request, "intent")); scope sh28_platform_release_text(intent_path); DBuffer intent = sh39_library_read(intent_path, 1048576);
    d_put(validation, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"validate-intent\",\"for_publication\":true,\"intent\":"); d_put(validation, sh39_library_raw(request, "intent"));
    d_put(validation, ",\"intent_sha256\":"); d_put(validation, sh39_library_raw(request, "intent_sha256")); d_put(validation, ",\"qualification_sha256\":"); d_put(validation, sh39_library_raw(request, "qualification_sha256")); d_put_byte(validation, 125);
    text check_directory = sh39_library_join(output, "intent-before");
    bool valid = (!cache_present || cache != "") && intent.ok && sh39_library_hash(intent_path, sh39_library_field(request, "intent_sha256")) && cli_workflow_sha256(process.executable_path(), image) && validation.ok &&
        sh39_release_intent_request(root, d_buffer_text(validation), check_directory, validated) && sh39_release_approved_source(root, d_buffer_text(intent), commit, observations, errors);
    sh28_platform_release_text(check_directory); text phase = "owner-intent-and-source";
    DBuffer token = d_buffer_create(4097); ptr byte token_owner = reinterpret(ptr byte, &token); scope sh39_release_secret_destroy(token_owner);
    if valid && sh39_library_raw(request, "authenticated") == "true" { valid = sh39_release_hosted_token(token); if !valid { sh39_release_issue(false, "authenticated acquisition requires GH_TOKEN; anonymous downgrade refused", errors); } }
    text archive = sh39_library_join(output, "candidate.zip"); scope sh28_platform_release_text(archive);
    if valid {
        phase = "live-candidate-provenance"; text approved = sh39_library_raw(d_buffer_text(intent), "candidate_artifact");
        DBuffer query = d_buffer_create(1024); DBuffer metadata = d_buffer_create(4194304); DBuffer attempt = d_buffer_create(4194304);
        d_put(query, "/repos/BoQsc/OpenC-Programming-Language/actions/artifacts/"); d_put_usize(query, sh39_release_positive(approved, "id"));
        text metadata_path = sh39_library_join(output, "candidate-metadata.json");
        valid = query.ok && sh39_release_hosted_json(d_buffer_text(query), d_buffer_text(token), metadata_path, metadata, transfers); sh28_platform_release_text(metadata_path);
        query.length = 0; d_put(query, "/repos/BoQsc/OpenC-Programming-Language/actions/runs/"); d_put_usize(query, sh39_release_positive(approved, "run_id")); d_put(query, "/attempts/"); d_put_usize(query, sh39_release_positive(approved, "attempt"));
        text attempt_path = sh39_library_join(output, "candidate-attempt.json");
        valid = valid && query.ok && sh39_release_hosted_json(d_buffer_text(query), d_buffer_text(token), attempt_path, attempt, transfers) && sh39_release_approved_metadata(approved, d_buffer_text(metadata), d_buffer_text(attempt)); sh28_platform_release_text(attempt_path);
        query.length = 0; d_put(query, "/repos/BoQsc/OpenC-Programming-Language/actions/artifacts/"); d_put_usize(query, sh39_release_positive(approved, "id")); d_put(query, "/zip");
        DBuffer proof = d_buffer_create(1024); d_put(proof, "{\"artifact_id\":"); d_put_usize(proof, sh39_release_positive(approved, "id")); d_put(proof, ",\"artifact_sha256\":"); d_put(proof, sh39_library_raw(approved, "sha256")); d_put_byte(proof, 125);
        valid = valid && proof.ok && query.ok && sh39_release_hosted_archive_transfer(cache, d_buffer_text(query), d_buffer_text(token), archive, d_buffer_text(proof), d_buffer_text(metadata), transfers);
        d_buffer_destroy(query); d_buffer_destroy(metadata); d_buffer_destroy(attempt); d_buffer_destroy(proof);
    }
    if valid {
        phase = "approved-payload-bytes"; text extracted = sh39_library_join(output, "approved");
        valid = sh39_release_approved_extract(archive, extracted, errors) && sh39_release_approved_receipt(extracted, d_buffer_text(intent), snapshot, errors); sh28_platform_release_text(extracted);
    }
    if valid {
        phase = "revalidate-owner-intent-and-source"; DBuffer after = d_buffer_create(1048576); DBuffer current = d_buffer_create(128); text after_directory = sh39_library_join(output, "intent-after");
        valid = sh39_release_intent_request(root, d_buffer_text(validation), after_directory, after) && sh39_release_approved_source(root, d_buffer_text(intent), current, observations, errors) &&
            sh39_library_same(commit, current) && sh39_library_hash(intent_path, sh39_library_field(request, "intent_sha256")) && sh39_hash_matches(process.executable_path(), d_buffer_text(image));
        sh28_platform_release_text(after_directory); d_buffer_destroy(after); d_buffer_destroy(current);
    }
    d_put(receipt, "{\"schema\":\"openc.sh39.approved_candidate_acquisition.v1\",\"implementation_language\":\"OpenC\",\"operation\":\"acquire-candidate\",\"phase\":"); cli_json_text(receipt, phase);
    d_put(receipt, ",\"executing_tool_sha256\":"); cli_json_text(receipt, d_buffer_text(image)); d_put(receipt, ",\"release_commit\":"); cli_json_text(receipt, sh39_retained_trim(d_buffer_text(commit)));
    d_put(receipt, ",\"assets\":"); if snapshot.length != 0 { d_put(receipt, d_buffer_text(snapshot)); } else { d_put(receipt, "null"); }
    d_put(receipt, ",\"http_observations\":["); d_put(receipt, d_buffer_text(transfers)); d_put(receipt, "],\"git_commands\":["); d_put(receipt, d_buffer_text(observations));
    d_put(receipt, "],\"foreign_runtime_invoked\":false,\"publication_attempted\":false,\"remote_mutation_attempted\":false,\"qualification_claimed\":false,\"diagnostics\":"); cli_json_text(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, valid); d_put(receipt, "}\n");
    text target = sh39_library_join(output, "release-receipt.json"); bool written = receipt.ok && sh39_write_new(target, d_buffer_text(receipt)); sh28_platform_release_text(target);
    d_buffer_destroy(errors); d_buffer_destroy(observations); d_buffer_destroy(transfers); d_buffer_destroy(snapshot); d_buffer_destroy(validation); d_buffer_destroy(validated); d_buffer_destroy(commit); d_buffer_destroy(image); d_buffer_destroy(intent);
    return valid && written;
}
