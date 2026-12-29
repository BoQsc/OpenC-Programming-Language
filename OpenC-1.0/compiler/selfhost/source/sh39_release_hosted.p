import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe usize sh39_release_positive(text document, text name) {
    usize value; status parsed = sh39_release_uint(sh39_library_raw(document, name), out value);
    if parsed.ok { return value; } return 0;
}

unsafe bool sh39_release_hosted_shape(text qualification) {
    if !sh39_release_object(qualification, "", 0) || sh39_library_field(qualification, "schema") != "openc.sh27.release_qualification.v1" ||
        !sh39_release_hex(sh39_library_field(qualification, "compiler_source_commit"), 40) ||
        !sh39_release_hex(sh39_library_field(qualification, "compiler_sha256"), 64) ||
        !sh39_release_hex(sh39_library_field(qualification, "corpus_sha256"), 64) ||
        !sh39_release_hex(sh39_library_field(qualification, "function_scale_sha256"), 64) ||
        !sh39_release_hex(sh39_library_field(qualification, "file_scale_sha256"), 64) { return false; }
    text rows = sh39_library_raw(qualification, "proofs"); if sh39_release_array_count(rows) != 5 { return false; }
    usize[5] identifiers = {0, 0, 0, 0, 0}; usize[5] runs = {0, 0, 0, 0, 0}; usize[5] attempts = {0, 0, 0, 0, 0};
    text[5] kinds = {"", "", "", "", ""}; usize production = 0; usize modules = 0; usize representative = 0; usize count = 0;
    JsonState state = JsonState{cursor = 0, failed = false};
    while count < 5 {
        text proof = sh39_library_next(rows, state); if !sh39_release_object(proof, "", 0) { return false; }
        text kind = sh39_library_field(proof, "kind"); usize identifier = sh39_release_positive(proof, "artifact_id");
        usize run = sh39_release_positive(proof, "run_id"); usize attempt = sh39_release_positive(proof, "attempt");
        text source = sh39_library_field(proof, "source_commit");
        if identifier == 0 || run == 0 || attempt == 0 || !sh39_release_hex(sh39_library_field(proof, "artifact_sha256"), 64) ||
            (source != "" && !sh39_release_hex(source, 40)) { return false; }
        if kind == "production" { production = production + 1; }
        else if kind == "modules" { modules = modules + 1; }
        else if kind == "representative" { representative = representative + 1; }
        else { return false; }
        usize prior = 0;
        while prior < count {
            if identifiers[prior] == identifier || (kinds[prior] == kind && runs[prior] == run && attempts[prior] == attempt) { return false; }
            prior = prior + 1;
        }
        identifiers[count] = identifier; runs[count] = run; attempts[count] = attempt; kinds[count] = kind; count = count + 1;
    }
    return !state.failed && production == 2 && modules == 2 && representative == 1;
}

unsafe bool sh39_release_hosted_metadata(text proof, text source, text attempt, text metadata) {
    usize run = sh39_release_positive(proof, "run_id"); usize number = sh39_release_positive(proof, "attempt");
    text workflow = sh39_library_raw(metadata, "workflow_run"); usize bytes = sh39_release_positive(metadata, "size_in_bytes");
    DBuffer suffix = d_buffer_create(64); ptr byte suffix_owner = reinterpret(ptr byte, &suffix); scope d_buffer_destroy_owner(suffix_owner);
    d_put_byte(suffix, 45); d_put_usize(suffix, run);
    bool representative = sh39_library_field(proof, "kind") == "representative" && sh39_audit_suffix(sh39_library_field(metadata, "name"), d_buffer_text(suffix));
    d_put_byte(suffix, 45); d_put_usize(suffix, number);
    return suffix.ok && sh39_release_hex(source, 40) && run != 0 && number != 0 && sh39_release_object(attempt, "", 0) && sh39_release_object(metadata, "", 0) &&
        sh39_release_positive(attempt, "id") == run && sh39_release_positive(attempt, "run_attempt") == number &&
        sh39_library_field(attempt, "head_sha") == source && sh39_library_field(attempt, "status") == "completed" && sh39_library_field(attempt, "conclusion") == "success" &&
        sh39_library_field(workflow, "head_sha") == source && sh39_release_positive(workflow, "id") == run &&
        sh39_release_positive(metadata, "id") == sh39_release_positive(proof, "artifact_id") && sh39_release_positive(metadata, "id") != 0 &&
        sh39_library_raw(metadata, "expired") == "false" && bytes != 0 && bytes <= 536870912 &&
        sh39_release_hex(sh39_library_field(proof, "artifact_sha256"), 64) &&
        sh39_library_field(metadata, "digest") == text.concat("sha256:", sh39_library_field(proof, "artifact_sha256")) &&
        (representative || sh39_audit_suffix(sh39_library_field(metadata, "name"), d_buffer_text(suffix)));
}

unsafe bool sh39_release_hosted_token(ref DBuffer token) {
    ptr byte data = memory.alloc(8194); if data == null { return false; }
    usize capacity = 8194; scope sh39_release_wipe_free(data, capacity);
    ptr byte name = sh28_platform_utf16("GH_TOKEN"); if name == null { return false; } scope memory.free(name);
    usize returned = 0; usize[3] arguments = {sh28_address(name), sh28_address(data), 4097};
    status queried = sh39_host_call("GetEnvironmentVariableW", reinterpret(ptr byte, &arguments), 3, returned);
    if !queried.ok || returned == 0 || returned > 4096 { return false; }
    usize cursor = 0;
    while cursor < returned {
        usize value = sh39_host_number(data, cursor * 2, 2); if value <= 32 || value >= 127 { return false; }
        d_put_byte(token, cast(u8, value)); cursor = cursor + 1;
    }
    return token.ok && token.length == returned;
}

unsafe void sh39_release_hosted_http_observation(ref DBuffer transfers, text phase, text request_path, usize response, usize bytes, bool complete) {
    if transfers.length != 0 { d_put_byte(transfers, 44); }
    d_put(transfers, "{\"phase\":"); cli_json_text(transfers, phase); d_put(transfers, ",\"api_path\":"); cli_json_text(transfers, request_path);
    d_put(transfers, ",\"http_status\":"); d_put_usize(transfers, response); d_put(transfers, ",\"received_bytes\":"); d_put_usize(transfers, bytes);
    d_put(transfers, ",\"complete\":"); native_put_bool(transfers, complete); d_put_byte(transfers, 125);
}

unsafe bool sh39_release_hosted_json(text request_path, text token, text filename, ref DBuffer document, ref DBuffer transfers) {
    Sh39ReleaseHttpOptions options = sh39_release_api_options(request_path); options.token = token;
    DBuffer digest = d_buffer_create(65); DBuffer location = d_buffer_create(1); usize response = 0; usize bytes = 0;
    bool received = sh39_release_http_exchange(options, filename, response, bytes, digest, location);
    if received {
        DBuffer loaded = sh39_library_read(filename, 4194304);
        received = loaded.ok && sh39_release_object(d_buffer_text(loaded), "", 0);
        if received { d_put(document, d_buffer_text(loaded)); } d_buffer_destroy(loaded);
    }
    sh39_release_hosted_http_observation(transfers, "metadata", request_path, response, bytes, received && document.ok);
    d_buffer_destroy(digest); d_buffer_destroy(location); return received && document.ok && transfers.ok;
}

unsafe bool sh39_release_hosted_download(text request_path, text token, text filename, usize expected, text expected_hash, ref DBuffer transfers) {
    Sh39ReleaseHttpOptions options = sh39_release_api_options(request_path); options.token = token; options.expected_status = 302;
    DBuffer digest = d_buffer_create(65); DBuffer location = d_buffer_create(16385);
    ptr byte location_owner = reinterpret(ptr byte, &location); scope sh39_release_secret_destroy(location_owner);
    ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    usize response = 0; usize bytes = 0;
    if expected == 0 || expected > 536870912 || !sh39_release_hex(expected_hash, 64) { return false; }
    bool redirected = sh39_release_http_exchange(options, "", response, bytes, digest, location);
    sh39_release_hosted_http_observation(transfers, "artifact-redirect", request_path, response, bytes, redirected);
    if !redirected || !transfers.ok { return false; }
    text address = d_buffer_text(location); usize separator = 8;
    while separator < text.byte_length(address) && byte_at_or_zero(address, separator) != 47 { separator = separator + 1; }
    if separator == text.byte_length(address) { return false; }
    options.host = sh39_library_slice(address, 8, separator - 8); options.request_path = sh39_library_slice(address, separator, text.byte_length(address) - separator);
    options.token = ""; options.expected_status = 200; options.limit = expected; options.timeout = 300000;
    DBuffer unused = d_buffer_create(1);
    bool received = sh39_release_http_exchange(options, filename, response, bytes, digest, unused);
    d_buffer_destroy(unused);
    bool exact = received && bytes == expected && d_buffer_text(digest) == expected_hash;
    sh39_release_hosted_http_observation(transfers, "artifact-bytes", request_path, response, bytes, exact);
    if received && !exact { sh39_release_public_remove(filename, false); }
    return exact && transfers.ok;
}

unsafe bool sh39_release_hosted_archive_transfer(text cache_directory, text request_path, text token, text filename, text proof, text metadata, ref DBuffer transfers) {
    usize expected = sh39_release_positive(metadata, "size_in_bytes"); text expected_hash = sh39_library_field(proof, "artifact_sha256");
    if sh39_library_attributes(filename) != 4294967295 { return false; }
    if cache_directory != "" {
        DBuffer name = d_buffer_create(64); d_put_usize(name, sh39_release_positive(proof, "artifact_id")); d_put(name, ".zip");
        text source = sh39_library_join(cache_directory, d_buffer_text(name)); d_buffer_destroy(name); scope sh28_platform_release_text(source);
        if sh39_library_attributes(source) != 4294967295 {
            usize copied_bytes; text copied_hash; status copied = sh39_release_file_copy_new(source, filename, 536870912, out copied_bytes, out copied_hash);
            bool exact = false;
            if copied.ok {
                exact = copied_bytes == expected && copied_hash == expected_hash && sh39_release_file_matches(source, expected, expected_hash);
                sh28_platform_release_text(copied_hash);
                sh39_release_hosted_http_observation(transfers, "cached-artifact", request_path, 0, copied_bytes, exact);
                if !exact { sh39_release_public_remove(filename, false); }
            } else { sh39_release_hosted_http_observation(transfers, "cached-artifact", request_path, 0, 0, false); }
            return exact && transfers.ok;
        }
    }
    return sh39_release_hosted_download(request_path, token, filename, expected, expected_hash, transfers);
}

unsafe status sh39_release_hosted_archive_acquire(text cache_directory, text request_path, text token, text filename, text proof, text metadata, ref DBuffer transfers, out text actual) {
    if sh39_library_attributes(filename) != 4294967295 { return status{code = 2}; }
    if cache_directory != "" {
        DBuffer name = d_buffer_create(64); d_put_usize(name, sh39_release_positive(proof, "artifact_id")); d_put(name, ".zip");
        text source = sh39_library_join(cache_directory, d_buffer_text(name)); d_buffer_destroy(name);
        if sh39_library_attributes(source) != 4294967295 {
            usize expected = sh39_release_positive(metadata, "size_in_bytes"); text hash = sh39_library_field(proof, "artifact_sha256");
            bool exact = expected != 0 && expected <= 536870912 && sh39_digest_valid(hash) && sh39_release_file_matches(source, expected, hash);
            sh39_release_hosted_http_observation(transfers, "read-only-cached-artifact", request_path, 0, expected, exact);
            if exact && transfers.ok { actual = source; return status{code = 0}; }
            sh28_platform_release_text(source); return status{code = 2};
        }
        sh28_platform_release_text(source);
    }
    if !sh39_release_hosted_archive_transfer("", request_path, token, filename, proof, metadata, transfers) { return status{code = 2}; }
    actual = text.concat(filename, ""); return status{code = 0};
}

text sh39_release_hosted_wanted(text kind, usize index) {
    if kind == "modules" { return sh39_release_module_report(index); }
    if kind == "representative" && index == 0 { return "representative-medium.json"; }
    if kind == "production" {
        if index == 0 { return "sh27-production-comparators.json"; } if index == 1 { return "sh27-parity-enforcement.json"; }
        if index == 2 { return "sh27-function-scale.json"; } if index == 3 { return "sh27-file-scale.json"; }
    }
    return "";
}

unsafe bool sh39_release_hosted_documents(text qualification, text kind, text documents, ref DBuffer errors) {
    text compiler_hash = sh39_library_field(qualification, "compiler_sha256");
    if kind == "modules" { return sh39_release_modules(documents, compiler_hash, errors); }
    if kind == "representative" {
        text report = sh39_library_raw(documents, "representative-medium.json");
        return sh39_release_issue(sh39_release_object(documents, "\nrepresentative-medium.json\n", 1) &&
            sh39_library_field(report, "status") == "PASS" && sh39_library_field(sh39_library_raw(report, "compiler"), "sha256") == compiler_hash,
            "representative application proof identity or status differs", errors);
    }
    if kind != "production" { return false; }
    return sh39_release_object(documents, "\nsh27-production-comparators.json\nsh27-parity-enforcement.json\nsh27-function-scale.json\nsh27-file-scale.json\n", 4) &&
        sh39_release_comparators(sh39_library_raw(documents, "sh27-production-comparators.json"), compiler_hash, sh39_library_field(qualification, "corpus_sha256"), sh39_release_production_names(), 20, errors) &&
        sh39_library_field(sh39_library_raw(documents, "sh27-parity-enforcement.json"), "status") == "PASS" &&
        sh39_release_comparators(sh39_library_raw(documents, "sh27-function-scale.json"), compiler_hash, sh39_library_field(qualification, "function_scale_sha256"), sh39_release_function_names(), 5, errors) &&
        sh39_release_comparators(sh39_library_raw(documents, "sh27-file-scale.json"), compiler_hash, sh39_library_field(qualification, "file_scale_sha256"), sh39_release_file_names(), 5, errors);
}

bool sh39_release_hosted_extension(text name) {
    usize length = text.byte_length(name); if length < 5 { return false; }
    usize first = cast(usize, byte_at_or_zero(name, length - 3)) | 32;
    usize second = cast(usize, byte_at_or_zero(name, length - 2)) | 32;
    usize third = cast(usize, byte_at_or_zero(name, length - 1)) | 32;
    if byte_at_or_zero(name, length - 4) == 46 && first == 108 && second == 111 && third == 103 { return true; }
    if byte_at_or_zero(name, length - 4) == 46 && first == 116 && second == 120 && third == 116 { return true; }
    return length >= 6 && byte_at_or_zero(name, length - 5) == 46 &&
        (cast(usize, byte_at_or_zero(name, length - 4)) | 32) == 106 && first == 115 && second == 111 && third == 110;
}

unsafe bool sh39_release_hosted_archive(text filename, text directory, text kind, ref DBuffer documents, ref DBuffer errors) {
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open(filename, zip); if !opened.ok { return sh39_release_issue(false, "hosted ZIP preflight failed", errors); }
    DBuffer names = d_buffer_create(393212); ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    usize expanded = 0; usize index = 0; usize found = 0; usize required = 4;
    if kind == "modules" { required = 13; } if kind == "representative" { required = 1; }
    d_put_byte(documents, 123); usize member_count = 0;
    while index < zip.entries {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { return false; } index = index + 1;
        text name = entry.name; bool retained = sh39_release_hosted_extension(name);
        if entry.directory || !retained { continue; }
        if entry.bytes > 67108864 || entry.bytes > 268435456 - expanded { return sh39_release_issue(false, "hosted ZIP evidence byte budget exceeded", errors); }
        expanded = expanded + entry.bytes; text target = sh39_library_join(directory, name); scope sh28_platform_release_text(target);
        cli_release_ensure_directory(path.directory(target));
        text digest; status extracted = sh39_release_unpack_slice(filename, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, target, out digest);
        if !extracted.ok { return sh39_release_issue(false, "hosted ZIP extraction failed or destination collided", errors); } sh28_platform_release_text(digest);
        usize wanted = 0;
        while wanted < required {
            text expected = sh39_release_hosted_wanted(kind, wanted);
            if name == expected || sh39_audit_suffix(name, text.concat("/", expected)) {
                DBuffer document = sh39_library_read(target, 67108864);
                if document.ok && sh39_release_object(d_buffer_text(document), "", 0) {
                    usize flag = cast(usize, 1) << wanted;
                    if (found & flag) != 0 { d_buffer_destroy(document); return sh39_release_issue(false, "hosted ZIP has ambiguous proof documents", errors); }
                    if member_count != 0 { d_put_byte(documents, 44); }
                    cli_json_text(documents, expected); d_put_byte(documents, 58); d_put(documents, d_buffer_text(document));
                    member_count = member_count + 1; found = found | flag;
                }
                d_buffer_destroy(document);
            }
            wanted = wanted + 1;
        }
    }
    d_put_byte(documents, 125);
    return sh39_release_issue(documents.ok && member_count == required && found == (cast(usize, 1) << required) - 1, "hosted ZIP proof document coverage differs", errors);
}

unsafe bool sh39_release_hosted_source(text root, text base, text commit, ref DBuffer observations, ref DBuffer errors) {
    if !sh39_release_hex(base, 40) || !sh39_release_hex(commit, 40) { return false; } if base == commit { return true; }
    DBuffer command = d_buffer_create(4096); DBuffer changes = d_buffer_create(1048576);
    d_put(command, "diff --no-ext-diff --no-textconv --name-only "); d_put(command, base); d_put_byte(command, 32); d_put(command, commit); d_put(command, " --");
    bool compared = command.ok && sh39_release_intent_git(root, d_buffer_text(command), changes, observations) &&
        sh39_release_source_policy(base, commit, d_buffer_text(changes), false, "", "", true, errors);
    d_buffer_destroy(command); d_buffer_destroy(changes); return compared;
}

unsafe bool sh39_release_hosted_proof(text root, text qualification, text proof, text output, text cache_directory, text token, bool validate_contents, ref DBuffer receipts, ref DBuffer observations, ref DBuffer transfers, ref DBuffer errors) {
    text base = sh39_library_field(qualification, "compiler_source_commit"); text source = sh39_library_field(proof, "source_commit"); if source == "" { source = base; }
    if !sh39_release_hosted_source(root, base, source, observations, errors) { return false; }
    text kind = sh39_library_field(proof, "kind");
    DBuffer relative = d_buffer_create(128); d_put(relative, kind); d_put_byte(relative, 45); d_put_usize(relative, sh39_release_positive(proof, "run_id"));
    d_put_byte(relative, 45); d_put_usize(relative, sh39_release_positive(proof, "attempt"));
    text directory = sh39_library_join(output, d_buffer_text(relative)); d_buffer_destroy(relative); scope sh28_platform_release_text(directory);
    if !sh39_library_mkdir(directory) { return false; }
    DBuffer request = d_buffer_create(256); d_put(request, "/repos/BoQsc/OpenC-Programming-Language/actions/runs/");
    d_put_usize(request, sh39_release_positive(proof, "run_id")); d_put(request, "/attempts/"); d_put_usize(request, sh39_release_positive(proof, "attempt"));
    usize document_capacity = 1; if validate_contents { document_capacity = 67108864; }
    DBuffer attempt = d_buffer_create(4194304); DBuffer metadata = d_buffer_create(4194304); DBuffer documents = d_buffer_create(document_capacity);
    text attempt_path = sh39_library_join(directory, "workflow-attempt.json"); text metadata_path = sh39_library_join(directory, "artifact-metadata.json");
    bool valid = request.ok && sh39_release_hosted_json(d_buffer_text(request), token, attempt_path, attempt, transfers);
    request.length = 0; d_put(request, "/repos/BoQsc/OpenC-Programming-Language/actions/artifacts/"); d_put_usize(request, sh39_release_positive(proof, "artifact_id"));
    valid = valid && request.ok && sh39_release_hosted_json(d_buffer_text(request), token, metadata_path, metadata, transfers) &&
        sh39_release_hosted_metadata(proof, source, d_buffer_text(attempt), d_buffer_text(metadata));
    DBuffer archive_name = d_buffer_create(64); d_put(archive_name, "downloads/"); d_put_usize(archive_name, sh39_release_positive(proof, "artifact_id")); d_put(archive_name, ".zip");
    text archive = sh39_library_join(output, d_buffer_text(archive_name)); d_buffer_destroy(archive_name); scope sh28_platform_release_text(archive);
    d_put(request, "/zip");
    text actual = text.from_utf8(null, 0);
    if valid && request.ok && validate_contents {
        text selected; status acquired = sh39_release_hosted_archive_acquire(cache_directory, d_buffer_text(request), token, archive, proof, d_buffer_text(metadata), transfers, out selected);
        valid = acquired.ok;
        if acquired.ok {
            actual = selected;
            valid = sh39_release_hosted_archive(actual, directory, kind, documents, errors) && sh39_release_hosted_documents(qualification, kind, d_buffer_text(documents), errors) &&
                sh39_release_file_matches(actual, sh39_release_positive(d_buffer_text(metadata), "size_in_bytes"), sh39_library_field(proof, "artifact_sha256"));
        }
    } else { valid = valid && request.ok && sh39_release_hosted_archive_transfer(cache_directory, d_buffer_text(request), token, archive, proof, d_buffer_text(metadata), transfers); }
    if !valid && errors.length == 0 { sh39_release_issue(false, "hosted attempt, artifact metadata, transfer, archive or report verification failed", errors); }
    if valid {
        if receipts.length != 0 { d_put_byte(receipts, 44); }
        d_put(receipts, "{\"proof\":"); d_put(receipts, proof); d_put(receipts, ",\"status\":");
        text phase_status = "TRANSFERRED"; if validate_contents { phase_status = "PASS"; } cli_json_text(receipts, phase_status);
        d_put(receipts, ",\"report_content_verified\":"); native_put_bool(receipts, validate_contents); d_put(receipts, ",\"metadata\":"); d_put(receipts, d_buffer_text(metadata));
        d_put(receipts, ",\"workflow_attempt\":"); d_put(receipts, d_buffer_text(attempt)); d_put_byte(receipts, 125);
    }
    d_buffer_destroy(request); d_buffer_destroy(attempt); d_buffer_destroy(metadata); d_buffer_destroy(documents);
    sh28_platform_release_text(attempt_path); sh28_platform_release_text(metadata_path); sh28_platform_release_text(actual); return valid && receipts.ok;
}

unsafe bool sh39_release_hosted_request(text root, text request, text output, ref DBuffer receipt) {
    text relative = sh39_library_field(request, "qualification"); text expected = sh39_library_field(request, "qualification_sha256");
    text authentication = sh39_library_raw(request, "authenticated");
    text operation = sh39_library_field(request, "operation"); bool fetch_only = operation == "fetch-hosted";
    text cache = sh39_library_field(request, "cache_directory"); usize fields = sh39_release_member_count(request);
    bool cache_shape = (fields == 5 && sh39_library_raw(request, "cache_directory") == "") || (fields == 6 && sh39_release_relative(cache));
    bool parsed = sh39_release_object(request, "\nschema\noperation\nqualification\nqualification_sha256\nauthenticated\ncache_directory\n", 0) && cache_shape &&
        sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" && (operation == "collect-hosted" || fetch_only) &&
        sh39_release_relative(relative) && sh39_release_hex(expected, 64) && (authentication == "true" || authentication == "false");
    if !parsed || sh39_library_attributes(output) != 4294967295 { return false; }
    text filename = sh39_release_input(root, relative); scope sh28_platform_release_text(filename);
    text cache_path = sh39_release_input(root, cache); scope sh28_platform_release_text(cache_path);
    text cache_directory = ""; if cache != "" { cache_directory = cache_path; }
    DBuffer qualification = sh39_library_read(filename, 4194304); DBuffer token = d_buffer_create(4097); DBuffer errors = d_buffer_create(16384);
    ptr byte token_owner = reinterpret(ptr byte, &token); scope sh39_release_secret_destroy(token_owner);
    DBuffer receipts = d_buffer_create(16777216); DBuffer observations = d_buffer_create(16777216); DBuffer compiler = d_buffer_create(65);
    DBuffer transfers = d_buffer_create(65536);
    bool admitted = qualification.ok && sh39_library_hash(filename, expected) && sh39_release_hosted_shape(d_buffer_text(qualification)) &&
        cli_workflow_sha256(process.executable_path(), compiler);
    bool fresh = admitted && sh39_library_mkdir(output); bool credential = false;
    if fresh && authentication == "true" { credential = sh39_release_hosted_token(token); }
    text downloads = sh39_library_join(output, "downloads"); scope sh28_platform_release_text(downloads);
    bool authentication_ready = authentication == "false" || credential;
    bool valid = fresh && authentication_ready && sh39_library_mkdir(downloads); usize count = 0; JsonState state = JsonState{cursor = 0, failed = false};
    if !authentication_ready { sh39_release_issue(false, "authenticated collection requires a nonempty valid GH_TOKEN; anonymous fallback is disabled", errors); }
    text rows = sh39_library_raw(d_buffer_text(qualification), "proofs");
    while valid && count < 5 {
        text proof = sh39_library_next(rows, state); valid = !state.failed && proof != "" &&
            sh39_release_hosted_proof(root, d_buffer_text(qualification), proof, output, cache_directory, d_buffer_text(token), !fetch_only, receipts, observations, transfers, errors);
        if valid { count = count + 1; }
    }
    bool immutable = admitted && sh39_library_hash(filename, expected) && sh39_hash_matches(process.executable_path(), d_buffer_text(compiler));
    bool complete = valid && count == 5 && immutable && errors.ok && receipts.ok && observations.ok && transfers.ok;
    d_put(receipt, "{\"schema\":"); text schema = "openc.sh39.hosted_release_evidence.v1"; if fetch_only { schema = "openc.sh39.hosted_release_fetch.v1"; }
    cli_json_text(receipt, schema); d_put(receipt, ",\"implementation_language\":\"OpenC\",\"operation\":"); cli_json_text(receipt, operation);
    d_put(receipt, ",\"report_content_verified\":"); native_put_bool(receipt, !fetch_only && complete); d_put(receipt, ",\"qualification_sha256\":"); cli_json_text(receipt, expected);
    d_put(receipt, ",\"executing_tool_sha256\":"); cli_json_text(receipt, d_buffer_text(compiler)); d_put(receipt, ",\"admitted\":"); native_put_bool(receipt, admitted);
    d_put(receipt, ",\"authentication_requested\":"); native_put_bool(receipt, authentication == "true"); d_put(receipt, ",\"credential_available\":"); native_put_bool(receipt, credential);
    d_put(receipt, ",\"credential_environment_read\":"); native_put_bool(receipt, fresh && authentication == "true");
    d_put(receipt, ",\"authentication_satisfied\":"); native_put_bool(receipt, authentication_ready);
    if fetch_only { d_put(receipt, ",\"artifacts_fetched\":"); } else { d_put(receipt, ",\"proofs_verified\":"); }
    d_put_usize(receipt, count); d_put(receipt, ",\"verified_proofs\":["); d_put(receipt, d_buffer_text(receipts));
    d_put(receipt, "],\"source_observations\":["); d_put(receipt, d_buffer_text(observations)); d_put(receipt, "],\"http_observations\":["); d_put(receipt, d_buffer_text(transfers));
    d_put(receipt, "],\"input_and_compiler_unchanged\":"); native_put_bool(receipt, immutable);
    d_put(receipt, ",\"foreign_runtime_invoked\":false,\"publication_attempted\":false,\"release_authorized\":false,\"qualification_claimed\":false,\"diagnostics\":"); cli_json_text(receipt, d_buffer_text(errors));
    d_put(receipt, ",\"status\":"); if fetch_only && complete { cli_json_text(receipt, "FETCHED"); } else { sh39_put_status(receipt, complete); } d_put(receipt, "}\n");
    bool written = fresh && receipt.ok && sh39_write_new(sh39_library_join(output, "release-receipt.json"), d_buffer_text(receipt));
    d_buffer_destroy(qualification); d_buffer_destroy(errors); d_buffer_destroy(receipts); d_buffer_destroy(observations); d_buffer_destroy(compiler); d_buffer_destroy(transfers);
    return complete && written;
}
