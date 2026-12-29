import system.memory;
import system.process;
import system.text;

unsafe bool sh39_release_publish_json(text request_path, text token, text method, text body, text target, ref DBuffer document, ref usize response, ref DBuffer transfers) {
    Sh39ReleaseHttpOptions options = sh39_release_api_options(request_path); options.token = token; options.method = method;
    DBuffer encoded = d_buffer_create(text.byte_length(body) + 1); d_put(encoded, body);
    if method != "GET" { options.body = encoded.data; options.body_bytes = encoded.length; options.content_type = "application/json"; options.expected_status = 200; if method == "POST" { options.expected_status = 201; } }
    DBuffer digest = d_buffer_create(65); DBuffer location = d_buffer_create(1); usize bytes = 0;
    bool received = encoded.ok && sh39_release_http_exchange(options, target, response, bytes, digest, location);
    if received {
        DBuffer loaded = sh39_library_read(target, 4194304); received = loaded.ok && sh39_json_valid(d_buffer_text(loaded)); if received { d_put(document, d_buffer_text(loaded)); } d_buffer_destroy(loaded);
    }
    sh39_release_hosted_http_observation(transfers, method, request_path, response, bytes, received);
    d_buffer_destroy(encoded); d_buffer_destroy(digest); d_buffer_destroy(location); return received && document.ok && transfers.ok;
}

unsafe bool sh39_release_publish_find(text directory, text token, text prefix, ref DBuffer selected, ref DBuffer transfers) {
    text base = "/repos/BoQsc/OpenC-Programming-Language/releases"; text lookup_path = sh39_library_join(directory, text.concat(prefix, "-tag.json"));
    DBuffer lookup = d_buffer_create(4194304); DBuffer listing = d_buffer_create(4194304); usize response = 0;
    bool received = sh39_release_publish_json(text.concat(base, "/tags/v1.0.1"), token, "GET", "", lookup_path, lookup, response, transfers); sh28_platform_release_text(lookup_path);
    bool valid = received;
    if !received && response == 404 {
        text list_path = sh39_library_join(directory, text.concat(prefix, "-drafts.json"));
        valid = sh39_release_publish_json(text.concat(base, "?per_page=100"), token, "GET", "", list_path, listing, response, transfers); sh28_platform_release_text(list_path);
    }
    if valid {
        text release; status found = sh39_release_select(d_buffer_text(lookup), d_buffer_text(listing), "v1.0.1", out release);
        valid = found.ok; if found.ok { d_put(selected, release); }
    }
    d_buffer_destroy(lookup); d_buffer_destroy(listing); return valid && selected.ok;
}

unsafe bool sh39_release_publish_asset(text asset, text expected, text target, text token, ref DBuffer transfers) {
    usize identifier = sh39_release_positive(asset, "id"); usize wanted; status sized = sh39_release_uint(sh39_library_raw(expected, "bytes"), out wanted); if !sized.ok { return false; } text hash = sh39_library_field(expected, "sha256");
    usize declared; status measured = sh39_release_uint(sh39_library_raw(asset, "size"), out declared); if !measured.ok { return false; }
    if identifier == 0 || wanted > 536870912 || declared != wanted || !sh39_digest_valid(hash) || sh39_library_field(asset, "state") != "uploaded" { return false; }
    text advertised = sh39_library_field(asset, "digest"); if advertised != "" && advertised != text.concat("sha256:", hash) { return false; }
    DBuffer query = d_buffer_create(1024); d_put(query, "/repos/BoQsc/OpenC-Programming-Language/releases/assets/"); d_put_usize(query, identifier);
    Sh39ReleaseHttpOptions options = sh39_release_api_options(d_buffer_text(query)); options.token = token; options.limit = wanted; if wanted == 0 { options.limit = 1; } options.asset_download = true; options.expected_status = 0;
    DBuffer digest = d_buffer_create(65); DBuffer location = d_buffer_create(16385); ptr byte location_owner = reinterpret(ptr byte, &location); scope sh39_release_secret_destroy(location_owner);
    usize response = 0; usize bytes = 0; bool received = sh39_release_http_exchange(options, target, response, bytes, digest, location);
    sh39_release_hosted_http_observation(transfers, "release-asset", d_buffer_text(query), response, bytes, received);
    if received && response == 302 {
        text address = d_buffer_text(location); usize separator = 8; while separator < text.byte_length(address) && byte_at_or_zero(address, separator) != 47 { separator = separator + 1; }
        received = separator < text.byte_length(address);
        if received {
            options.host = sh39_library_slice(address, 8, separator - 8); options.request_path = sh39_library_slice(address, separator, text.byte_length(address) - separator); options.token = ""; options.asset_download = false; options.expected_status = 200; options.timeout = 300000;
            DBuffer unused = d_buffer_create(1); received = sh39_release_http_exchange(options, target, response, bytes, digest, unused); d_buffer_destroy(unused);
        }
        sh39_release_hosted_http_observation(transfers, "release-asset-redirect-bytes", d_buffer_text(query), response, bytes, received);
    }
    bool exact = received && response == 200 && bytes == wanted && d_buffer_text(digest) == hash;
    if received && !exact { sh39_release_public_remove(target, false); } d_buffer_destroy(query); d_buffer_destroy(digest); return exact && transfers.ok;
}

unsafe bool sh39_release_publish_remote_shape(text release, text expected, bool complete, ref usize mask) {
    mask = 0; if !sh39_release_object(release, "", 0) || !sh39_release_object(expected, "", 16) || sh39_release_positive(release, "id") == 0 || sh39_library_field(release, "tag_name") != "v1.0.1" ||
        (sh39_library_raw(release, "draft") != "true" && sh39_library_raw(release, "draft") != "false") { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; text assets = sh39_library_raw(release, "assets"); if sh39_release_array_count(assets) > 16 { return false; }
    DBuffer identifiers = d_buffer_create(1024); d_put_byte(identifiers, 10); bool valid = true;
    while valid && !state.failed {
        text asset = sh39_library_next(assets, state); if asset == "" { break; }
        text name = sh39_library_field(asset, "name"); usize index = 0; while index < 16 && sh39_release_asset_name(index, "1.0.1") != name { index = index + 1; }
        usize identifier = sh39_release_positive(asset, "id"); DBuffer key = d_buffer_create(32); d_put_byte(key, 10); d_put_usize(key, identifier); d_put_byte(key, 10);
        valid = index < 16 && identifier != 0 && key.ok && !native_contains(d_buffer_text(identifiers), d_buffer_text(key)) && sh39_library_raw(expected, name) != "";
        if valid { usize bit = cast(usize, 1) << index; valid = (mask & bit) == 0; mask = mask | bit; }
        d_put(identifiers, d_buffer_text(key)); d_buffer_destroy(key);
    }
    valid = valid && !state.failed && identifiers.ok && (!complete || mask == 65535); d_buffer_destroy(identifiers); return valid;
}

unsafe bool sh39_release_publish_remote(text release, text expected, text directory, text token, bool complete, ref usize mask, ref DBuffer transfers) {
    if !sh39_release_publish_remote_shape(release, expected, complete, mask) || !sh39_library_mkdir(directory) { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; text assets = sh39_library_raw(release, "assets"); bool valid = true;
    while valid && !state.failed {
        text asset = sh39_library_next(assets, state); if asset == "" { break; } text name = sh39_library_field(asset, "name"); text target = sh39_library_join(directory, name);
        valid = sh39_release_publish_asset(asset, sh39_library_raw(expected, name), target, token, transfers); sh28_platform_release_text(target);
    }
    return valid && !state.failed;
}

unsafe bool sh39_release_publish_record(text original, text intent, text commit, ref DBuffer result) {
    return sh39_release_publish_record_at(original, intent, commit, sh39_library_field(intent, "authorized_utc"), result);
}

unsafe bool sh39_release_publish_record_at(text original, text intent, text commit, text published, ref DBuffer result) {
    if !sh39_release_object(original, "", 0) || !sh39_release_hex(commit, 40) || sh39_library_field(intent, "status") != "AUTHORIZED" || sh39_library_field(intent, "authorized_by") != "OpenC project owner" || !sh39_release_utc(sh39_library_field(intent, "authorized_utc")) { return false; }
    if !sh39_release_utc(published) { return false; }
    DBuffer updated = d_buffer_create(8388608); d_put_byte(updated, 123); JsonState state = JsonState{cursor = 0, failed = false}; project_json_take(original, state, 123); usize kept = 0;
    while !state.failed {
        project_json_skip_space(original, state); if byte_at_or_zero(original, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(original, state); text name = project_slice(original, key.start, key.length); if !project_json_take(original, state, 58) { break; } project_json_skip_space(original, state); usize start = state.cursor; if !sh39_json_value(original, state, 1) { break; }
        if name != "release_commit" && name != "authorization" && name != "published_utc" && name != "released" {
            if kept != 0 { d_put_byte(updated, 44); } cli_json_text(updated, name); d_put_byte(updated, 58); d_put(updated, project_slice(original, start, state.cursor - start)); kept = kept + 1;
        }
        project_json_skip_space(original, state); if byte_at_or_zero(original, state.cursor) == 125 { break; } if !project_json_take(original, state, 44) { break; }
    }
    bool valid = !state.failed && project_json_take(original, state, 125) && kept != 0; d_put(updated, ",\"release_commit\":"); cli_json_text(updated, commit);
    d_put(updated, ",\"authorization\":{\"status\":\"AUTHORIZED\",\"authorized_by\":\"OpenC project owner\",\"authorized_utc\":"); d_put(updated, sh39_library_raw(intent, "authorized_utc"));
    d_put(updated, "},\"published_utc\":"); cli_json_text(updated, published); d_put(updated, ",\"released\":true}");
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(updated)); if valid && updated.ok && document.ok { sh39_jemit(document, 0, result, true, true, 0); d_put_byte(result, 10); } else { valid = false; }
    sh39_jdestroy(document); d_buffer_destroy(updated); return valid && result.ok;
}

unsafe bool sh39_release_publish_prepare(text approved, text output, text intent, text commit, ref DBuffer expected, ref DBuffer errors) {
    return sh39_release_publish_prepare_at(approved, output, intent, commit, sh39_library_field(intent, "authorized_utc"), expected, errors);
}

unsafe bool sh39_release_publish_prepare_at(text approved, text output, text intent, text commit, text published, ref DBuffer expected, ref DBuffer errors) {
    text version = sh39_library_field(intent, "version"); usize count = 16; if version == "1.0.0" { count = 15; } else if version != "1.0.1" { return false; }
    if !sh39_library_mkdir(output) { return false; } usize index = 0; bool valid = true;
    while valid && index < count {
        text name = sh39_release_asset_name(index, version); text source = sh39_library_join(approved, name); text target = sh39_library_join(output, name);
        if index == count - 1 {
            DBuffer original = sh39_library_read(source, 4194304); DBuffer record = d_buffer_create(8388608);
            valid = original.ok && sh39_release_publish_record_at(d_buffer_text(original), intent, commit, published, record) && sh39_write_new(target, d_buffer_text(record)); d_buffer_destroy(original); d_buffer_destroy(record);
        } else {
            usize copied_bytes; text copied_hash; status copied = sh39_release_file_copy_new(source, target, 536870912, out copied_bytes, out copied_hash); valid = copied.ok; if copied.ok { sh28_platform_release_text(copied_hash); }
        }
        sh28_platform_release_text(source); sh28_platform_release_text(target); index = index + 1;
    }
    return valid && sh39_release_verify_set(output, intent, commit, true, expected, errors);
}

unsafe bool sh39_release_publish_upload(text directory, text name, text expected, usize identifier, text token, text response_path, ref DBuffer transfers) {
    DBuffer query = d_buffer_create(1024); d_put(query, "/repos/BoQsc/OpenC-Programming-Language/releases/"); d_put_usize(query, identifier); d_put(query, "/assets?name="); d_put(query, name);
    text source = sh39_library_join(directory, name); Sh39ReleaseHttpOptions options = sh39_release_api_options(d_buffer_text(query));
    options.host = "uploads.github.com"; options.method = "POST"; options.token = token; options.content_type = "application/octet-stream"; options.expected_status = 201;
    options.body_file = source; options.body_bytes = sh39_release_positive(expected, "bytes"); options.body_sha256 = sh39_library_field(expected, "sha256"); options.timeout = 300000;
    DBuffer digest = d_buffer_create(65); DBuffer location = d_buffer_create(1); usize response = 0; usize bytes = 0;
    bool valid = query.ok && sh39_release_http_exchange(options, response_path, response, bytes, digest, location);
    DBuffer body = sh39_library_read(response_path, 4194304);
    valid = valid && body.ok && sh39_library_field(d_buffer_text(body), "name") == name && sh39_release_positive(d_buffer_text(body), "id") != 0 && sh39_release_positive(d_buffer_text(body), "size") == options.body_bytes;
    sh39_release_hosted_http_observation(transfers, "upload-missing-immutable-asset", d_buffer_text(query), response, bytes, valid);
    d_buffer_destroy(query); d_buffer_destroy(digest); d_buffer_destroy(location); d_buffer_destroy(body); sh28_platform_release_text(source); return valid && transfers.ok;
}

unsafe bool sh39_release_publish_shape(text request) {
    usize fields = 8; if sh39_library_raw(request, "cache_directory") != "" { fields = 9; }
    return sh39_release_object(request, "\nschema\noperation\nintent\nintent_sha256\nqualification_sha256\nauthenticated\nnotes\nnotes_sha256\ncache_directory\n", fields) &&
        sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" && sh39_library_field(request, "operation") == "publish" &&
        sh39_release_relative(sh39_library_field(request, "intent")) && sh39_release_relative(sh39_library_field(request, "notes")) &&
        sh39_digest_valid(sh39_library_field(request, "intent_sha256")) && sh39_digest_valid(sh39_library_field(request, "qualification_sha256")) &&
        sh39_digest_valid(sh39_library_field(request, "notes_sha256")) && sh39_library_raw(request, "authenticated") == "true";
}

unsafe bool sh39_release_publish_request(text root, text request, text output, ref DBuffer receipt) {
    if !sh39_release_publish_shape(request) || sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return false; }
    DBuffer errors = d_buffer_create(65536); DBuffer observations = d_buffer_create(4194304); DBuffer transfers = d_buffer_create(1048576); DBuffer acquisition = d_buffer_create(1048576); DBuffer acquired = d_buffer_create(1048576);
    DBuffer expected = d_buffer_create(131072); DBuffer release = d_buffer_create(4194304); DBuffer commit = d_buffer_create(128); DBuffer image = d_buffer_create(65); DBuffer token = d_buffer_create(4097);
    ptr byte token_owner = reinterpret(ptr byte, &token); scope sh39_release_secret_destroy(token_owner);
    text intent_path = sh39_release_input(root, sh39_library_field(request, "intent")); text notes_path = sh39_release_input(root, sh39_library_field(request, "notes"));
    DBuffer intent = sh39_library_read(intent_path, 1048576); DBuffer notes = sh39_library_read(notes_path, 4194304); text phase = "explicit-owner-intent-and-pinned-notes"; bool mutation = false;
    bool valid = intent.ok && notes.ok && sh39_library_hash(intent_path, sh39_library_field(request, "intent_sha256")) && sh39_library_hash(notes_path, sh39_library_field(request, "notes_sha256")) && cli_workflow_sha256(process.executable_path(), image);
    d_put(acquisition, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"acquire-candidate\",\"authenticated\":true");
    text[4] keys = {"intent", "intent_sha256", "qualification_sha256", "cache_directory"}; usize index = 0;
    while index < 4 { text raw = sh39_library_raw(request, keys[index]); if raw != "" { d_put_byte(acquisition, 44); cli_json_text(acquisition, keys[index]); d_put_byte(acquisition, 58); d_put(acquisition, raw); } index = index + 1; } d_put_byte(acquisition, 125);
    text directory = sh39_library_join(output, "acquisition"); text assets = sh39_library_join(output, "release-assets");
    if valid { phase = "owner-approved-artifact-and-canonical-master"; valid = acquisition.ok && sh39_release_approved_request(root, d_buffer_text(acquisition), directory, acquired) && sh39_release_hosted_token(token); }
    if valid {
        d_put(commit, sh39_library_field(d_buffer_text(acquired), "release_commit")); text approved = sh39_library_join(directory, "approved/release-assets"); phase = "published-record-and-exact-local-assets";
        valid = sh39_release_publish_prepare(approved, assets, d_buffer_text(intent), d_buffer_text(commit), expected, errors); sh28_platform_release_text(approved);
    }
    if valid {
        phase = "immutable-v1.0.0-before"; text legacy = sh39_library_join(output, "legacy-before"); DBuffer report = d_buffer_create(1048576);
        valid = sh39_library_mkdir(legacy) && sh39_release_public_verify(legacy, report) && sh39_write_new(sh39_library_join(output, "legacy-before.json"), d_buffer_text(report)); sh28_platform_release_text(legacy); d_buffer_destroy(report);
    }
    if valid {
        phase = "immutable-tag"; DBuffer tag = d_buffer_create(128); DBuffer fetched = d_buffer_create(65536); DBuffer current = d_buffer_create(128);
        valid = sh39_release_intent_git(root, "fetch --tags origin", fetched, observations) && sh39_release_approved_source(root, d_buffer_text(intent), current, observations, errors) &&
            sh39_retained_trim(d_buffer_text(current)) == d_buffer_text(commit) && sh39_library_hash(intent_path, sh39_library_field(request, "intent_sha256"));
        d_buffer_destroy(fetched); d_buffer_destroy(current);
        if valid {
            bool exists = sh39_release_intent_git(root, "rev-list -n 1 refs/tags/v1.0.1", tag, observations);
            if exists { valid = sh39_retained_trim(d_buffer_text(tag)) == d_buffer_text(commit); }
            else {
                DBuffer command = d_buffer_create(1024); d_put(command, "-c user.name=OpenC-release-automation -c user.email=actions@users.noreply.github.com tag -a v1.0.1 "); d_put(command, d_buffer_text(commit)); d_put(command, " -m \"OpenC 1.0.1\"");
                DBuffer ignored = d_buffer_create(65536); mutation = true; valid = command.ok && sh39_release_intent_git(root, d_buffer_text(command), ignored, observations) && sh39_release_intent_git(root, "push origin refs/tags/v1.0.1", ignored, observations); d_buffer_destroy(command); d_buffer_destroy(ignored);
            }
        }
        d_buffer_destroy(tag);
    }
    if valid { phase = "find-published-or-authenticated-draft"; valid = sh39_release_publish_find(output, d_buffer_text(token), "before", release, transfers); }
    usize response = 0;
    if valid && release.length == 0 {
        phase = "create-authorized-draft"; DBuffer body = d_buffer_create(8388608); d_put(body, "{\"tag_name\":\"v1.0.1\",\"name\":\"OpenC 1.0.1\",\"draft\":true,\"body\":"); cli_json_text(body, d_buffer_text(notes)); d_put_byte(body, 125);
        text target = sh39_library_join(output, "create-draft.json"); mutation = true; valid = body.ok && sh39_release_publish_json("/repos/BoQsc/OpenC-Programming-Language/releases", d_buffer_text(token), "POST", d_buffer_text(body), target, release, response, transfers);
        sh28_platform_release_text(target); d_buffer_destroy(body);
    }
    usize mask = 0; usize identifier = sh39_release_positive(d_buffer_text(release), "id");
    if valid {
        phase = "verify-existing-immutable-assets"; text before = sh39_library_join(output, "remote-before");
        valid = sh39_release_publish_remote(d_buffer_text(release), d_buffer_text(expected), before, d_buffer_text(token), false, mask, transfers); sh28_platform_release_text(before);
    }
    index = 0;
    while valid && index < 16 {
        if (mask & (cast(usize, 1) << index)) == 0 {
            phase = "upload-missing-assets-only"; text name = sh39_release_asset_name(index, "1.0.1"); DBuffer response_name = d_buffer_create(64); d_put(response_name, "upload-"); d_put_usize(response_name, index); d_put(response_name, ".json");
            text target = sh39_library_join(output, d_buffer_text(response_name)); mutation = true; valid = sh39_release_publish_upload(assets, name, sh39_library_raw(d_buffer_text(expected), name), identifier, d_buffer_text(token), target, transfers); sh28_platform_release_text(target); d_buffer_destroy(response_name);
        } index = index + 1;
    }
    if valid {
        phase = "refetch-and-download-all-sixteen-assets"; release.length = 0; valid = sh39_release_publish_find(output, d_buffer_text(token), "uploaded", release, transfers) && sh39_release_positive(d_buffer_text(release), "id") == identifier;
        text bytes = sh39_library_join(output, "remote-bytes"); valid = valid && sh39_release_publish_remote(d_buffer_text(release), d_buffer_text(expected), bytes, d_buffer_text(token), true, mask, transfers); sh28_platform_release_text(bytes);
    }
    if valid && sh39_library_raw(d_buffer_text(release), "draft") == "true" {
        phase = "publish-verified-draft"; DBuffer query = d_buffer_create(512); d_put(query, "/repos/BoQsc/OpenC-Programming-Language/releases/"); d_put_usize(query, identifier); DBuffer published = d_buffer_create(4194304);
        text target = sh39_library_join(output, "publish-draft.json"); mutation = true; valid = sh39_release_publish_json(d_buffer_text(query), d_buffer_text(token), "PATCH", "{\"draft\":false,\"make_latest\":\"true\"}", target, published, response, transfers);
        sh28_platform_release_text(target); d_buffer_destroy(query); d_buffer_destroy(published);
    }
    if valid {
        phase = "published-release-and-immutable-v1.0.0-after"; release.length = 0; valid = sh39_release_publish_find(output, d_buffer_text(token), "published", release, transfers) && sh39_release_positive(d_buffer_text(release), "id") == identifier &&
            sh39_library_raw(d_buffer_text(release), "draft") == "false" && sh39_library_field(d_buffer_text(release), "published_at") != "" && sh39_release_publish_remote_shape(d_buffer_text(release), d_buffer_text(expected), true, mask);
        text legacy = sh39_library_join(output, "legacy-after"); DBuffer report = d_buffer_create(1048576); valid = valid && sh39_library_mkdir(legacy) && sh39_release_public_verify(legacy, report) && sh39_write_new(sh39_library_join(output, "legacy-after.json"), d_buffer_text(report)); sh28_platform_release_text(legacy); d_buffer_destroy(report);
        valid = valid && sh39_library_hash(intent_path, sh39_library_field(request, "intent_sha256")) && sh39_library_hash(notes_path, sh39_library_field(request, "notes_sha256")) && sh39_hash_matches(process.executable_path(), d_buffer_text(image));
    }
    if !valid { d_put(errors, "publication stopped at "); d_put(errors, phase); d_put_byte(errors, 10); }
    d_put(receipt, "{\"schema\":\"openc.sh27.github_publication.v1\",\"implementation_language\":\"OpenC\",\"tag\":\"v1.0.1\",\"phase\":"); cli_json_text(receipt, phase); d_put(receipt, ",\"release_commit\":"); cli_json_text(receipt, d_buffer_text(commit));
    d_put(receipt, ",\"release_url\":"); cli_json_text(receipt, sh39_library_field(d_buffer_text(release), "html_url")); d_put(receipt, ",\"remote_mutation_attempted\":"); native_put_bool(receipt, mutation);
    d_put(receipt, ",\"assets_verified\":"); usize verified = 0; if valid { verified = 16; } d_put_usize(receipt, verified); d_put(receipt, ",\"assets\":"); if expected.length != 0 { d_put(receipt, d_buffer_text(expected)); } else { d_put(receipt, "null"); }
    d_put(receipt, ",\"immutable_mismatch_overwrites\":0,\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"http_observations\":["); d_put(receipt, d_buffer_text(transfers)); d_put(receipt, "],\"git_commands\":["); d_put(receipt, d_buffer_text(observations));
    d_put(receipt, "],\"diagnostics\":"); cli_json_text(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, valid); d_put(receipt, "}\n");
    text receipt_path = sh39_library_join(output, "publication-result.json"); bool written = receipt.ok && sh39_write_new(receipt_path, d_buffer_text(receipt)); sh28_platform_release_text(receipt_path);
    sh28_platform_release_text(intent_path); sh28_platform_release_text(notes_path); sh28_platform_release_text(directory); sh28_platform_release_text(assets);
    d_buffer_destroy(errors); d_buffer_destroy(observations); d_buffer_destroy(transfers); d_buffer_destroy(acquisition); d_buffer_destroy(acquired); d_buffer_destroy(expected); d_buffer_destroy(release); d_buffer_destroy(commit); d_buffer_destroy(image); d_buffer_destroy(intent); d_buffer_destroy(notes);
    return valid && written;
}
