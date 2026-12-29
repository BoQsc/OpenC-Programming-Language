import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_release_public_commit() { return "d0f77f6268154ac06f4206c01cd349b226b53c1b"; }
text sh39_release_public_record_hash() { return "0b7cdd6620bb9155651da8ab0e07f2eeae510295f7e7a40eed8f4a4f835a6467"; }
text sh39_release_public_api() { return "/repos/BoQsc/OpenC-Programming-Language/"; }
text sh39_release_public_prefix() { return "https://github.com/BoQsc/OpenC-Programming-Language/releases/download/v1.0.0/"; }

unsafe bool sh39_release_public_header(text release) {
    return sh39_release_object(release, "", 0) && sh39_library_field(release, "tag_name") == "v1.0.0" &&
        sh39_library_raw(release, "draft") == "false" && sh39_library_raw(release, "prerelease") == "false";
}

unsafe bool sh39_release_public_record(text record) {
    return sh39_release_object(record, "", 0) && sh39_library_field(record, "schema") == "openc.release_record.v2" &&
        sh39_library_field(record, "version") == "1.0.0" && sh39_library_field(record, "release_commit") == sh39_release_public_commit() &&
        sh39_library_field(record, "release_scope") == "windows_x86_64_hosted" && sh39_library_raw(record, "released") == "true" &&
        sh39_library_field(sh39_library_raw(record, "authorization"), "status") == "AUTHORIZED" &&
        sh39_release_array_count(sh39_library_raw(record, "artifacts")) == 14;
}

unsafe text sh39_release_public_find(text rows, text key, text name) {
    JsonState state = JsonState{cursor = 0, failed = false}; text selected = ""; usize found = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        if !sh39_release_object(row, "", 0) { return ""; }
        if sh39_library_field(row, key) == name { selected = row; found = found + 1; }
    }
    if state.failed || found != 1 { return ""; } return selected;
}

unsafe bool sh39_release_public_names(text rows, text key, usize expected, bool include_record) {
    if sh39_release_array_count(rows) != expected { return false; }
    usize index = 0;
    while index < 15 {
        text name = sh39_release_asset_name(index, "1.0.0");
        if include_record || name != "OpenC-Core-1.0-release-record.json" {
            if sh39_release_public_find(rows, key, name) == "" { return false; }
        }
        index = index + 1;
    }
    return true;
}

unsafe bool sh39_release_public_asset(text asset, text name, usize bytes, text digest) {
    usize declared; status sized = sh39_release_uint(sh39_library_raw(asset, "size"), out declared);
    text api_digest = sh39_library_field(asset, "digest");
    return asset != "" && sized.ok && declared == bytes && sh39_release_hex(digest, 64) &&
        (api_digest == "" || api_digest == text.concat("sha256:", digest)) &&
        sh39_library_field(asset, "browser_download_url") == text.concat(sh39_release_public_prefix(), name);
}

unsafe bool sh39_release_public_sums(text sums, text artifacts) {
    DBuffer seen = d_buffer_create(65536); d_put_byte(seen, 10); usize cursor = 0; usize count = 0; bool valid = true;
    while cursor < text.byte_length(sums) && valid {
        text line = sh39_audit_line(sums, cursor); usize length = text.byte_length(line);
        if length > 0 && byte_at_or_zero(line, length - 1) == 13 { line = project_slice(line, 0, length - 1); length = length - 1; }
        if length <= 66 || byte_at_or_zero(line, 64) != 32 || byte_at_or_zero(line, 65) != 32 { valid = false; break; }
        text digest = project_slice(line, 0, 64); text name = project_slice(line, 66, length - 66);
        DBuffer needle = d_buffer_create(text.byte_length(name) + 3); d_put_byte(needle, 10); d_put(needle, name); d_put_byte(needle, 10);
        text artifact = sh39_release_public_find(artifacts, "path", name);
        valid = sh39_release_hex(digest, 64) && artifact != "" && name != "OpenC-Core-1.0-SHA256SUMS.txt" &&
            name != "OpenC-Core-1.0-release-record.json" && sh39_library_field(artifact, "sha256") == digest &&
            needle.ok && !native_contains(d_buffer_text(seen), d_buffer_text(needle));
        d_put(seen, name); d_put_byte(seen, 10); d_buffer_destroy(needle); count = count + 1;
    }
    valid = valid && seen.ok && count == 13; d_buffer_destroy(seen); return valid;
}

unsafe bool sh39_release_public_fetch(text directory, text relative, text name, usize bound, ref DBuffer body, ref DBuffer observations) {
    text filename = sh39_resources_join(directory, name); DBuffer digest = d_buffer_create(65); usize response = 0; usize bytes = 0;
    bool downloaded = sh39_release_http_download("api.github.com", text.concat(sh39_release_public_api(), relative), filename, bound, 120000, response, bytes, digest);
    bool transferred = downloaded;
    if downloaded { DBuffer source = sh39_library_read(filename, bound); downloaded = source.ok && sh39_release_object(d_buffer_text(source), "", 0); if downloaded { d_put(body, d_buffer_text(source)); } d_buffer_destroy(source); }
    if transferred { downloaded = sh39_release_public_remove(filename, downloaded); }
    if observations.length != 0 { d_put_byte(observations, 44); }
    d_put(observations, "{\"api_path\":"); cli_json_text(observations, relative); d_put(observations, ",\"http_status\":"); d_put_usize(observations, response);
    d_put(observations, ",\"bytes\":"); d_put_usize(observations, bytes); d_put(observations, ",\"sha256\":"); cli_json_text(observations, d_buffer_text(digest));
    d_put(observations, ",\"status\":"); sh39_put_status(observations, downloaded); d_put_byte(observations, 125);
    sh28_platform_release_text(filename); d_buffer_destroy(digest); return downloaded && body.ok && observations.ok;
}

unsafe bool sh39_release_public_verify(text directory, ref DBuffer report) {
    DBuffer release = d_buffer_create(4194304); DBuffer reference = d_buffer_create(65536); DBuffer annotated = d_buffer_create(65536);
    DBuffer record = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4096); DBuffer observations = d_buffer_create(65536);
    DBuffer verified = d_buffer_create(65536); DBuffer sums = d_buffer_create(65536);
    bool complete = sh39_release_public_fetch(directory, "releases/tags/v1.0.0", "release-api.json", 4194304, release, observations) && sh39_release_public_header(d_buffer_text(release));
    bool tag_exact = complete && sh39_release_public_fetch(directory, "git/ref/tags/v1.0.0", "tag-api.json", 65536, reference, observations);
    text target = sh39_library_raw(d_buffer_text(reference), "object"); text kind = sh39_library_field(target, "type"); text commit = sh39_library_field(target, "sha");
    if tag_exact && kind == "tag" {
        tag_exact = sh39_release_hex(commit, 40) && sh39_release_public_fetch(directory, text.concat("git/tags/", commit), "annotated-tag-api.json", 65536, annotated, observations);
        target = sh39_library_raw(d_buffer_text(annotated), "object"); kind = sh39_library_field(target, "type"); commit = sh39_library_field(target, "sha");
    }
    tag_exact = tag_exact && kind == "commit" && commit == sh39_release_public_commit(); complete = complete && tag_exact;
    text assets = sh39_library_raw(d_buffer_text(release), "assets"); complete = complete && sh39_release_public_names(assets, "name", 15, true);
    usize index = 14; usize count = 0; usize verified_count = 0; usize total = 0; usize record_size = 0; bool record_exact = false;
    while complete && count < 15 {
        text name = sh39_release_asset_name(index, "1.0.0"); text asset = sh39_release_public_find(assets, "name", name);
        usize expected_size = 0; text expected_hash = sh39_release_public_record_hash(); text artifacts = sh39_library_raw(d_buffer_text(record), "artifacts");
        bool first = count == 0;
        text size_value = sh39_library_raw(asset, "size");
        if !first {
            text expected = sh39_release_public_find(artifacts, "path", name);
            size_value = sh39_library_raw(expected, "bytes"); expected_hash = sh39_library_field(expected, "sha256");
        }
        usize maximum = 536870912; if first { maximum = 4194304; }
        usize declared; status sized = sh39_release_uint(size_value, out declared); bool metadata = false;
        if sized.ok { expected_size = declared; metadata = expected_size > 0 && expected_size <= maximum && sh39_release_public_asset(asset, name, expected_size, expected_hash); }
        text filename = sh39_resources_join(directory, name); DBuffer digest = d_buffer_create(65); usize response = 0; usize received = 0;
        bool downloaded = metadata && sh39_release_http_download("github.com", text.concat("/BoQsc/OpenC-Programming-Language/releases/download/v1.0.0/", name), filename, expected_size, 300000, response, received, digest);
        bool exact = downloaded && received == expected_size && d_buffer_text(digest) == expected_hash;
        if exact && first {
            DBuffer source = sh39_library_read(filename, 4194304); if source.ok { d_put(record, d_buffer_text(source)); }
            exact = source.ok && sh39_release_public_record(d_buffer_text(record)) && sh39_release_public_names(sh39_library_raw(d_buffer_text(record), "artifacts"), "path", 14, false);
            d_buffer_destroy(source); record_size = received; record_exact = exact;
        }
        if exact && name == "OpenC-Core-1.0-SHA256SUMS.txt" {
            DBuffer source = sh39_library_read(filename, 65536); if source.ok { d_put(sums, d_buffer_text(source)); } exact = source.ok && sums.ok; d_buffer_destroy(source);
        }
        if downloaded { exact = sh39_release_public_remove(filename, exact); }
        if verified.length != 0 { d_put_byte(verified, 44); } cli_json_text(verified, name);
        d_put(verified, ":{\"bytes\":"); d_put_usize(verified, received); d_put(verified, ",\"sha256\":"); cli_json_text(verified, d_buffer_text(digest));
        d_put(verified, ",\"http_status\":"); d_put_usize(verified, response); d_put(verified, ",\"api_metadata_exact\":"); native_put_bool(verified, metadata);
        d_put(verified, ",\"status\":"); sh39_put_status(verified, exact); d_put_byte(verified, 125);
        complete = complete && exact && verified.ok; if exact { total = total + received; verified_count = verified_count + 1; }
        sh28_platform_release_text(filename); d_buffer_destroy(digest); count = count + 1;
        if first { index = 0; } else { index = index + 1; }
    }
    bool sums_exact = complete && sh39_release_public_sums(d_buffer_text(sums), sh39_library_raw(d_buffer_text(record), "artifacts"));
    complete = complete && sums_exact && count == 15 && record_size > 0 && report.ok;
    if !complete { d_put(errors, "Public release metadata, pinned tag/record, exact API asset set, streaming bytes/digests or checksum coverage failed. Inspect retained observations; no publication was attempted.\n"); }
    d_put(report, "{\"schema\":\"openc.sh27_public_release_verification.v1\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"platform_dependency\":\"Windows WinHTTP with TLS 1.2 and normal certificate validation\",\"publication_attempted\":false,\"release\":{\"tag\":\"v1.0.0\",\"commit\":"); cli_json_text(report, commit);
    d_put(report, ",\"url\":"); cli_json_text(report, sh39_library_field(d_buffer_text(release), "html_url")); d_put(report, ",\"published_at\":"); cli_json_text(report, sh39_library_field(d_buffer_text(release), "published_at"));
    d_put(report, ",\"record_published_utc\":"); cli_json_text(report, sh39_library_field(d_buffer_text(record), "published_utc"));
    d_put(report, ",\"draft\":"); text draft = sh39_library_raw(d_buffer_text(release), "draft"); if draft != "true" && draft != "false" { draft = "null"; } d_put(report, draft);
    d_put(report, ",\"prerelease\":"); text prerelease = sh39_library_raw(d_buffer_text(release), "prerelease"); if prerelease != "true" && prerelease != "false" { prerelease = "null"; } d_put(report, prerelease);
    d_put(report, "},\"checks\":{\"annotated_tag_commit_exact\":"); native_put_bool(report, tag_exact); d_put(report, ",\"release_record_exact\":"); native_put_bool(report, record_exact);
    d_put(report, ",\"asset_names_exact\":"); native_put_bool(report, sh39_release_public_names(assets, "name", 15, true));
    d_put(report, ",\"api_sizes_and_digests_exact\":"); native_put_bool(report, complete); d_put(report, ",\"downloaded_sizes_and_sha256_exact\":"); native_put_bool(report, complete);
    d_put(report, ",\"sha256sums_matches_release_record\":"); native_put_bool(report, sums_exact);
    d_put(report, ",\"streaming_download_block_bytes\":1048576},\"assets_verified\":"); d_put_usize(report, verified_count);
    d_put(report, ",\"asset_attempts\":"); d_put_usize(report, count); d_put(report, ",\"total_asset_bytes\":"); d_put_usize(report, total); d_put(report, ",\"assets\":{"); d_put(report, d_buffer_text(verified));
    d_put(report, "},\"api_observations\":["); d_put(report, d_buffer_text(observations)); d_put(report, "],\"diagnostics\":"); cli_json_text(report, d_buffer_text(errors));
    d_put(report, ",\"independent_review_claimed\":false,\"linux_or_freestanding_claimed\":false,\"qualification_claimed\":false,\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    d_buffer_destroy(release); d_buffer_destroy(reference); d_buffer_destroy(annotated); d_buffer_destroy(record); d_buffer_destroy(errors);
    d_buffer_destroy(observations); d_buffer_destroy(verified); d_buffer_destroy(sums); return complete && report.ok;
}

unsafe i32 sh39_release_public_command() {
    if process.argument_count() != 3 || !cli_has_prefix(process.argument(2), "--output=") { return 64; }
    if !sh39_release_public_contracts() { io.error("public release validation contracts failed\n"); return 1; }
    text output = cli_remove_prefix(process.argument(2), "--output=");
    if output == "" || sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { io.error("public release audit requires a fresh output directory\n"); return 1; }
    DBuffer transport = d_buffer_create(16384); bool contracts = sh39_release_http_contract(output, transport);
    bool retained = transport.ok && sh39_write_new(sh39_resources_join(output, "transport.json"), d_buffer_text(transport)); d_buffer_destroy(transport);
    DBuffer report = d_buffer_create(1048576); bool complete = contracts && retained && sh39_release_public_verify(output, report);
    if report.length == 0 { d_put(report, "{\"schema\":\"openc.sh27_public_release_verification.v1\",\"status\":\"FAIL\",\"diagnostics\":\"Mandatory native transport contracts failed; inspect transport.json.\",\"qualification_claimed\":false}\n"); }
    bool written = report.ok && sh39_write_new(sh39_resources_join(output, "report.json"), d_buffer_text(report));
    io.print(d_buffer_text(report)); d_buffer_destroy(report); if complete && written { return 0; } return 1;
}

unsafe bool sh39_release_public_contracts() {
    bool valid = sh39_release_public_header("{\"tag_name\":\"v1.0.0\",\"draft\":false,\"prerelease\":false}") &&
        !sh39_release_public_header("{\"tag_name\":\"v1.0.0\",\"draft\":true,\"prerelease\":false}") &&
        !sh39_release_public_header("{\"tag_name\":\"v1.0.0\",\"draft\":false,\"prerelease\":true}") &&
        !sh39_release_public_header("{\"tag_name\":\"v1.0.1\",\"draft\":false,\"prerelease\":false}") &&
        !sh39_release_public_header("{\"tag_name\":\"v1.0.0\",\"draft\":\"false\",\"prerelease\":false}") &&
        !sh39_release_public_header("{\"tag_name\":\"v1.0.0\",\"draft\":false}") &&
        !sh39_release_public_header("{\"tag_name\":\"v1.0.0\",\"draft\":false,\"draft\":true,\"prerelease\":false}");
    DBuffer names = d_buffer_create(8192); d_put_byte(names, 91); usize index = 0;
    while index < 15 {
        if index != 0 { d_put_byte(names, 44); } d_put(names, "{\"name\":"); cli_json_text(names, sh39_release_asset_name(index, "1.0.0")); d_put_byte(names, 125); index = index + 1;
    }
    d_put_byte(names, 93);
    valid = valid && names.ok && sh39_release_public_names(d_buffer_text(names), "name", 15, true) &&
        !sh39_release_public_names(d_buffer_text(names), "name", 14, true) &&
        !sh39_release_public_names(d_buffer_text(names), "path", 15, true) &&
        sh39_release_public_find("[{\"name\":\"a\"},{\"name\":\"b\"}]", "name", "a") != "" &&
        sh39_release_public_find("[{\"name\":\"a\"},{\"name\":\"a\"}]", "name", "a") == "" &&
        sh39_release_public_find("[{\"name\":\"a\",\"name\":\"b\"}]", "name", "a") == "";
    d_buffer_destroy(names);
    text digest = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
    DBuffer asset = d_buffer_create(2048); d_put(asset, "{\"size\":12,\"digest\":\"sha256:"); d_put(asset, digest);
    d_put(asset, "\",\"browser_download_url\":\"https://github.com/BoQsc/OpenC-Programming-Language/releases/download/v1.0.0/example.zip\"}");
    valid = valid && asset.ok && sh39_release_public_asset(d_buffer_text(asset), "example.zip", 12, digest) &&
        !sh39_release_public_asset(d_buffer_text(asset), "example.zip", 11, digest) &&
        !sh39_release_public_asset(d_buffer_text(asset), "../example.zip", 12, digest) &&
        !sh39_release_public_asset(d_buffer_text(asset), "example.zip", 12, sh39_release_public_record_hash()) &&
        !sh39_release_public_asset("{}", "example.zip", 12, digest);
    d_buffer_destroy(asset);
    valid = valid && sh39_release_http_path("api.github.com", "/repos/BoQsc/OpenC-Programming-Language/releases/tags/v1.0.0") &&
        sh39_release_http_path("github.com", "/BoQsc/OpenC-Programming-Language/releases/download/v1.0.0/source.zip") &&
        !sh39_release_http_path("api.github.com.evil.example", "/repos/test") && !sh39_release_http_path("api.github.com", "//bad\r\nAuthorization: token") &&
        !sh39_release_http_path("github.com", "https://github.com/file") && !sh39_release_http_path("github.com", "/file#fragment") &&
        !sh39_release_http_path("github.com", "/file\\other") && !sh39_release_http_path("github.com", "");
    return valid && sh39_release_api_policy_contracts();
}
