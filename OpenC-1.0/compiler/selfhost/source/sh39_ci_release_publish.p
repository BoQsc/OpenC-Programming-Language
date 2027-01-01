import system.memory;
import system.text;

unsafe bool sh39_ci_release_env(text name, text expected) {
    text value = sh39_benchmark_revision_environment(name); bool valid = value == expected; sh39_ci_release_free(value); return valid;
}

unsafe bool sh39_ci_release_trigger(text event, text refname, text tag) {
    text tag_ref = text.concat("refs/tags/", tag); scope sh28_platform_release_text(tag_ref);
    return sh39_ci_release_tag(tag) && ((event == "push" && refname == tag_ref) || (event == "workflow_dispatch" && refname == "refs/heads/master"));
}

unsafe bool sh39_ci_release_context(text request) {
    text tag = sh39_library_field(request, "release_tag"); text refname = sh39_benchmark_revision_environment("GITHUB_REF"); scope sh39_ci_release_free(refname);
    text event = sh39_benchmark_revision_environment("GITHUB_EVENT_NAME"); scope sh39_ci_release_free(event);
    return sh39_ci_release_trigger(event, refname, tag) && sh39_ci_release_env("GITHUB_REPOSITORY", "BoQsc/OpenC-Programming-Language") &&
        sh39_ci_release_env("GITHUB_REPOSITORY_OWNER", "BoQsc") && sh39_ci_release_env("GITHUB_SERVER_URL", "https://github.com") &&
        sh39_ci_release_env("GITHUB_API_URL", "https://api.github.com") && sh39_ci_release_env("GITHUB_SHA", sh39_library_field(request, "source_commit")) &&
        sh39_ci_release_env("GITHUB_RUN_ID", sh39_library_raw(request, "run_id")) && sh39_ci_release_env("GITHUB_RUN_ATTEMPT", sh39_library_raw(request, "run_attempt"));
}

unsafe bool sh39_ci_release_metadata(text request, text run, text artifact) {
    DBuffer suffix = d_buffer_create(64); ptr byte suffix_owner = reinterpret(ptr byte, &suffix); scope d_buffer_destroy_owner(suffix_owner);
    d_put_byte(suffix, 45); d_put(suffix, sh39_library_raw(request, "run_id")); d_put_byte(suffix, 45); d_put(suffix, sh39_library_raw(request, "run_attempt"));
    text event = sh39_library_field(run, "event"); text branch = sh39_library_field(run, "head_branch"); text tag = sh39_library_field(request, "release_tag");
    text state = sh39_library_field(run, "status");
    return sh39_ci_release_fields(run, "{\"id\":\"@run_id\",\"run_attempt\":\"@run_attempt\",\"head_sha\":\"@source_commit\",\"repository\":{\"full_name\":\"BoQsc/OpenC-Programming-Language\"},\"head_repository\":{\"full_name\":\"BoQsc/OpenC-Programming-Language\"}}", request) &&
        sh39_ci_release_fields(artifact, "{\"id\":\"@artifact_id\",\"expired\":false,\"workflow_run\":{\"id\":\"@run_id\",\"head_sha\":\"@source_commit\"}}", request) &&
        (state == "in_progress" || (state == "completed" && sh39_library_field(run, "conclusion") == "success")) &&
        ((event == "push" && branch == tag) || (event == "workflow_dispatch" && branch == "master")) &&
        sh39_release_positive(artifact, "size_in_bytes") > 0 && sh39_release_positive(artifact, "size_in_bytes") <= 536870912 &&
        sh39_library_field(artifact, "digest") == text.concat("sha256:", sh39_library_field(request, "artifact_sha256")) &&
        suffix.ok && sh39_audit_suffix(sh39_library_field(artifact, "name"), d_buffer_text(suffix));
}

unsafe bool sh39_ci_release_get(text query, text token, text output, text name, ref DBuffer body, ref usize response, ref DBuffer transfers) {
    text filename = sh39_library_join(output, name); scope sh28_platform_release_text(filename);
    return sh39_release_publish_json(query, token, "GET", "", filename, body, response, transfers);
}

unsafe text sh39_ci_release_api(text route, text identifier, text suffix) {
    return text.concat("/repos/BoQsc/OpenC-Programming-Language", text.concat(route, text.concat(identifier, suffix)));
}

unsafe bool sh39_ci_release_peel(text object, text commit, text token, text output, text prefix, ref DBuffer transfers) {
    DBuffer document = d_buffer_create(1048576); ptr byte document_owner = reinterpret(ptr byte, &document); scope d_buffer_destroy_owner(document_owner);
    DBuffer name = d_buffer_create(128); ptr byte name_owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(name_owner);
    usize depth = 0;
    while depth < 5 {
        text digest = sh39_library_field(object, "sha"); text kind = sh39_library_field(object, "type");
        if !sh39_release_hex(digest, 40) { return false; } if kind == "commit" { return digest == commit; }
        if kind != "tag" || depth == 4 { return false; }
        text query = sh39_ci_release_api("/git/tags/", digest, "");
        name.length = 0; d_put(name, prefix); d_put_usize(name, depth); d_put(name, ".json");
        document.length = 0; usize response = 0;
        bool fetched = sh39_ci_release_get(query, token, output, d_buffer_text(name), document, response, transfers); sh28_platform_release_text(query); if !fetched { return false; }
        object = sh39_library_raw(d_buffer_text(document), "object"); depth = depth + 1;
    }
    return false;
}

unsafe bool sh39_ci_release_remote(text release, text expected, usize identifier, text tag, text directory, text token, ref DBuffer transfers) {
    if !sh39_release_object(release, "", 0) { return false; }
    if sh39_release_positive(release, "id") != identifier || sh39_library_field(release, "tag_name") != tag || sh39_library_raw(release, "prerelease") != "true" ||
        sh39_release_array_count(sh39_library_raw(release, "assets")) != 7 || !sh39_library_mkdir(directory) { return false; }
    JsonState sequence = JsonState{cursor = 0, failed = false}; usize mask = 0; usize index = 0;
    text names = "openc.exe\nworkflow.json\nbootstrap.json\nqualification.json\nsource-freeze.json\nopenc.exe.sha256\nverification.json\n";
    while index < 7 {
        text asset = sh39_library_next(sh39_library_raw(release, "assets"), sequence); text name = sh39_library_field(asset, "name"); usize position = 0;
        while position < 7 && sh39_ci_table_name(names, position) != name { position = position + 1; }
        if position == 7 { return false; } usize bit = cast(usize, 1) << position; if (mask & bit) != 0 { return false; } mask = mask | bit;
        text target = sh39_library_join(directory, name); bool valid = sh39_release_publish_asset(asset, sh39_library_raw(expected, name), target, token, transfers); sh28_platform_release_text(target);
        if !valid { return false; } index = index + 1;
    }
    return !sequence.failed && mask == 127;
}

unsafe bool sh39_ci_release_publish(text request, text artifact, text output, text manifest) {
    if !sh39_ci_release_context(request) { return false; }
    DBuffer token = d_buffer_create(4097); ptr byte token_owner = reinterpret(ptr byte, &token); scope sh39_release_secret_destroy(token_owner);
    if !sh39_release_hosted_token(token) { return false; }
    DBuffer transfers = d_buffer_create(65536); ptr byte transfers_owner = reinterpret(ptr byte, &transfers); scope d_buffer_destroy_owner(transfers_owner);
    DBuffer run = d_buffer_create(4194304); ptr byte run_owner = reinterpret(ptr byte, &run); scope d_buffer_destroy_owner(run_owner);
    DBuffer metadata = d_buffer_create(4194304); ptr byte metadata_owner = reinterpret(ptr byte, &metadata); scope d_buffer_destroy_owner(metadata_owner);
    text base = "/repos/BoQsc/OpenC-Programming-Language"; usize response = 0;
    text query = sh39_ci_release_api("/actions/runs/", sh39_library_raw(request, "run_id"), text.concat("/attempts/", sh39_library_raw(request, "run_attempt")));
    bool valid = sh39_ci_release_get(query, d_buffer_text(token), output, "run.json", run, response, transfers); sh28_platform_release_text(query);
    query = sh39_ci_release_api("/actions/artifacts/", sh39_library_raw(request, "artifact_id"), "");
    valid = valid && sh39_ci_release_get(query, d_buffer_text(token), output, "artifact.json", metadata, response, transfers) && sh39_ci_release_metadata(request, d_buffer_text(run), d_buffer_text(metadata)) && sh39_ci_release_env("GITHUB_EVENT_NAME", sh39_library_field(d_buffer_text(run), "event")); sh28_platform_release_text(query);
    DBuffer tag = d_buffer_create(4194304); ptr byte tag_owner = reinterpret(ptr byte, &tag); scope d_buffer_destroy_owner(tag_owner);
    query = sh39_ci_release_api("/git/ref/tags/", sh39_library_field(request, "release_tag"), "");
    bool tag_exists = false;
    if valid {
        tag_exists = sh39_ci_release_get(query, d_buffer_text(token), output, "tag.json", tag, response, transfers);
        valid = tag_exists || response == 404;
        if tag_exists { valid = sh39_ci_release_peel(sh39_library_raw(d_buffer_text(tag), "object"), sh39_library_field(request, "source_commit"), d_buffer_text(token), output, "before-peel-", transfers); }
        if !tag_exists && sh39_ci_release_env("GITHUB_EVENT_NAME", "push") { valid = false; }
    }
    sh28_platform_release_text(query);
    DBuffer release = d_buffer_create(4194304); ptr byte release_owner = reinterpret(ptr byte, &release); scope d_buffer_destroy_owner(release_owner);
    query = sh39_ci_release_api("/releases/tags/", sh39_library_field(request, "release_tag"), "");
    if valid { bool exists = sh39_ci_release_get(query, d_buffer_text(token), output, "existing-release.json", release, response, transfers); valid = !exists && response == 404; } sh28_platform_release_text(query);
    if valid {
        release.length = 0; valid = sh39_ci_release_get(text.concat(base, "/releases?per_page=100"), d_buffer_text(token), output, "existing-drafts.json", release, response, transfers);
        usize count = sh39_release_array_count(d_buffer_text(release)); valid = valid && count < 100; JsonState listing = JsonState{cursor = 0, failed = false}; usize listed = 0;
        while valid && listed < count { text candidate = sh39_library_next(d_buffer_text(release), listing); valid = sh39_library_field(candidate, "tag_name") != sh39_library_field(request, "release_tag"); listed = listed + 1; }
        valid = valid && !listing.failed;
    }
    if !valid { return false; }
    text assets = sh39_library_join(output, "assets"); scope sh28_platform_release_text(assets); if !sh39_library_mkdir(assets) { return false; }
    text names = "openc.exe\nworkflow.json\nbootstrap.json\nqualification.json\nsource-freeze.json\nopenc.exe.sha256\nverification.json\n";
    text paths = ".oc/w/bootstrap/stage20/openc.exe\n.oc/w/workflow.json\n.oc/w/bootstrap/bootstrap.json\n.oc/w/qualification/qualification.json\n.oc/f/source-freeze.json\n";
    text hashes = "compiler_sha256\nworkflow_sha256\nbootstrap_sha256\nqualification_sha256\nsource_freeze_sha256\n";
    DBuffer expected = d_buffer_create(4096); ptr byte expected_owner = reinterpret(ptr byte, &expected); scope d_buffer_destroy_owner(expected_owner); d_put_byte(expected, 123); usize index = 0;
    while valid && index < 7 {
        text asset_target = sh39_library_join(assets, sh39_ci_table_name(names, index));
        if index < 5 {
            text source = sh39_library_join(artifact, sh39_ci_table_name(paths, index)); usize length; text digest; usize limit = 33554432; if index == 0 { limit = 12582912; }
            status copied = sh39_release_file_copy_new(source, asset_target, limit, out length, out digest); valid = copied.ok;
            if copied.ok { valid = digest == sh39_library_field(manifest, sh39_ci_table_name(hashes, index)); sh28_platform_release_text(digest); } sh28_platform_release_text(source);
        } else if index == 5 {
            DBuffer checksum = d_buffer_create(100); d_put(checksum, sh39_library_field(manifest, "compiler_sha256")); d_put(checksum, "  openc.exe\n"); valid = checksum.ok && sh39_write_new(asset_target, d_buffer_text(checksum)); d_buffer_destroy(checksum);
        } else {
            DBuffer verification = d_buffer_create(12288); d_put(verification, "{\"schema\":\"openc.ci_release_verification.v1\",\"authenticated_provenance_verified\":true");
            sh39_ci_release_project(verification, request, "run_id\nrun_attempt\nartifact_id\nartifact_sha256\n"); sh39_ci_release_put(verification, "inspection", manifest); d_put(verification, "}\n");
            valid = verification.ok && sh39_write_new(asset_target, d_buffer_text(verification)); d_buffer_destroy(verification);
        }
        usize asset_length; text asset_digest; status hashed = sh39_release_file_hash(asset_target, 33554432, out asset_length, out asset_digest); valid = valid && hashed.ok;
        if hashed.ok { if index != 0 { d_put_byte(expected, 44); } cli_json_text(expected, sh39_ci_table_name(names, index)); d_put(expected, ":{\"bytes\":"); d_put_usize(expected, asset_length); d_put(expected, ",\"sha256\":"); cli_json_text(expected, asset_digest); d_put_byte(expected, 125); sh28_platform_release_text(asset_digest); }
        sh28_platform_release_text(asset_target); index = index + 1;
    }
    d_put_byte(expected, 125); if !valid || !expected.ok { return false; }
    DBuffer body = d_buffer_create(2048); ptr byte body_owner = reinterpret(ptr byte, &body); scope d_buffer_destroy_owner(body_owner);
    if !tag_exists {
        d_put(body, "{\"ref\":"); cli_json_text(body, text.concat("refs/tags/", sh39_library_field(request, "release_tag"))); d_put(body, ",\"sha\":"); cli_json_text(body, sh39_library_field(request, "source_commit")); d_put_byte(body, 125);
        text tag_target = sh39_library_join(output, "create-tag.json"); tag.length = 0;
        valid = body.ok && sh39_release_publish_json(text.concat(base, "/git/refs"), d_buffer_text(token), "POST", d_buffer_text(body), tag_target, tag, response, transfers); sh28_platform_release_text(tag_target);
        if !valid { return false; } body.length = 0;
    }
    text tag_identity = sh39_library_field(sh39_library_raw(d_buffer_text(tag), "object"), "sha");
    if !sh39_release_hex(tag_identity, 40) { return false; }
    d_put(body, "{\"draft\":true,\"prerelease\":true,\"make_latest\":\"false\""); sh39_ci_release_put(body, "tag_name", sh39_library_raw(request, "release_tag")); sh39_ci_release_put(body, "target_commitish", sh39_library_raw(request, "source_commit")); d_put_byte(body, 125);
    text target = sh39_library_join(output, "create-release.json"); release.length = 0;
    valid = body.ok && sh39_release_publish_json(text.concat(base, "/releases"), d_buffer_text(token), "POST", d_buffer_text(body), target, release, response, transfers); sh28_platform_release_text(target);
    usize identifier = sh39_release_positive(d_buffer_text(release), "id"); valid = valid && identifier != 0 && sh39_library_field(d_buffer_text(release), "tag_name") == sh39_library_field(request, "release_tag") && sh39_library_raw(d_buffer_text(release), "draft") == "true";
    index = 0;
    while valid && index < 7 {
        DBuffer name = d_buffer_create(64); d_put(name, "upload-"); d_put_usize(name, index); d_put(name, ".json"); target = sh39_library_join(output, d_buffer_text(name));
        valid = sh39_release_publish_upload(assets, sh39_ci_table_name(names, index), sh39_library_raw(d_buffer_text(expected), sh39_ci_table_name(names, index)), identifier, d_buffer_text(token), target, transfers); sh28_platform_release_text(target); d_buffer_destroy(name); index = index + 1;
    }
    query = sh39_ci_release_api("/releases/", sh39_library_raw(d_buffer_text(release), "id"), ""); scope sh28_platform_release_text(query); release.length = 0;
    valid = valid && sh39_ci_release_get(query, d_buffer_text(token), output, "uploaded-release.json", release, response, transfers);
    text remote = sh39_library_join(output, "verified-downloads"); scope sh28_platform_release_text(remote);
    valid = valid && sh39_library_raw(d_buffer_text(release), "draft") == "true" && sh39_ci_release_remote(d_buffer_text(release), d_buffer_text(expected), identifier, sh39_library_field(request, "release_tag"), remote, d_buffer_text(token), transfers);
    tag.length = 0; body.length = 0; d_put(body, sh39_ci_release_api("/git/ref/tags/", sh39_library_field(request, "release_tag"), ""));
    valid = valid && sh39_ci_release_get(d_buffer_text(body), d_buffer_text(token), output, "tag-after.json", tag, response, transfers) &&
        sh39_library_field(sh39_library_raw(d_buffer_text(tag), "object"), "sha") == tag_identity && sh39_ci_release_peel(sh39_library_raw(d_buffer_text(tag), "object"), sh39_library_field(request, "source_commit"), d_buffer_text(token), output, "after-peel-", transfers);
    if valid { target = sh39_library_join(output, "published-release.json"); release.length = 0; valid = sh39_release_publish_json(query, d_buffer_text(token), "PATCH", "{\"draft\":false,\"make_latest\":\"false\"}", target, release, response, transfers) && sh39_library_raw(d_buffer_text(release), "draft") == "false" && sh39_library_field(d_buffer_text(release), "published_at") != ""; sh28_platform_release_text(target); }
    text final_remote = sh39_library_join(output, "published-downloads"); scope sh28_platform_release_text(final_remote);
    valid = valid && sh39_ci_release_remote(d_buffer_text(release), d_buffer_text(expected), identifier, sh39_library_field(request, "release_tag"), final_remote, d_buffer_text(token), transfers);
    return valid;
}
