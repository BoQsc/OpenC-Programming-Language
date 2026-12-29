import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_release_fixture_asset(ref DBuffer records, ref DBuffer checksums, ref DBuffer sums, text directory, text name, ref DBuffer bytes, bool first) {
    status written = sh39_release_file_write_new(sh39_library_join(directory, name), bytes.data, bytes.length); if !written.ok { return false; }
    DBuffer hash = d_buffer_create(65); winmd_sha256_hex(bytes.data, bytes.length, hash);
    if !first { d_put_byte(records, 44); d_put_byte(checksums, 44); }
    d_put(records, "{\"path\":"); sh39_library_json(records, name); d_put(records, ",\"role\":\"native release fixture\",\"media_type\":\"application/octet-stream\",\"bytes\":"); d_put_usize(records, bytes.length);
    d_put(records, ",\"sha256\":"); sh39_library_json(records, d_buffer_text(hash)); d_put_byte(records, 125);
    d_put(checksums, "{\"path\":"); sh39_library_json(checksums, name); d_put(checksums, ",\"sha256\":"); sh39_library_json(checksums, d_buffer_text(hash)); d_put_byte(checksums, 125);
    if name != "OpenC-Core-1.0-SHA256SUMS.txt" { d_put(sums, d_buffer_text(hash)); d_put(sums, "  "); d_put(sums, name); d_put_byte(sums, 10); }
    bool okay = records.ok && checksums.ok && sums.ok && hash.ok && hash.length == 64; d_buffer_destroy(hash); return okay;
}

unsafe bool sh39_release_set_fixture(text directory, bool empty_sums) {
    if !sh39_library_mkdir(directory) { return false; }
    DBuffer names = d_buffer_create(4096); usize index = 0;
    while index < 14 { d_put(names, sh39_release_asset_name(index, "1.0.1")); d_put_byte(names, 10); index = index + 1; }
    DBuffer records = d_buffer_create(32768); DBuffer checksums = d_buffer_create(16384); DBuffer sums = d_buffer_create(4096);
    text previous = ""; bool valid = true; usize count = 0;
    while valid {
        text name = sh39_audit_next_path(d_buffer_text(names), previous); if name == "" { break; } previous = name;
        DBuffer payload = d_buffer_create(128); d_put(payload, name); d_put_byte(payload, 10);
        valid = sh39_release_fixture_asset(records, checksums, sums, directory, name, payload, count == 0) && valid; d_buffer_destroy(payload); count = count + 1;
    }
    if empty_sums { sums.length = 0; }
    DBuffer ignored = d_buffer_create(1);
    valid = sh39_release_fixture_asset(records, checksums, ignored, directory, "OpenC-Core-1.0-SHA256SUMS.txt", sums, false) && valid;
    DBuffer record = d_buffer_create(65536);
    d_put(record, "{\"schema\":\"openc.release_record.v2\",\"version\":\"1.0.1\",\"component\":\"Core_and_Hosted_reference_distribution\",\"release_scope\":\"windows_x86_64_hosted\",\"release_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"authority\":[\"OpenC project owner\"],\"authorization\":{\"authorized_by\":\"OpenC project owner\",\"authorized_utc\":null,\"status\":\"CANDIDATE_RELEASE_READY\"},\"gates\":[");
    index = 1; while index <= 29 { if index != 1 { d_put_byte(record, 44); } d_put(record, "{\"id\":\"G"); d_put_usize(record, index); d_put(record, "\",\"status\":\"PASS\"}"); index = index + 1; }
    d_put(record, "],\"artifacts\":["); d_put(record, d_buffer_text(records)); d_put(record, "],\"checksums\":["); d_put(record, d_buffer_text(checksums));
    d_put(record, "],\"signatures\":[],\"signatures_required\":false,\"published_utc\":null,\"released\":false}\n");
    valid = count == 14 && record.ok && sh39_library_write(sh39_library_join(directory, "OpenC-Core-1.0-release-record.json"), record) && valid;
    d_buffer_destroy(record); d_buffer_destroy(ignored); d_buffer_destroy(records); d_buffer_destroy(checksums); d_buffer_destroy(sums); d_buffer_destroy(names); return valid;
}

unsafe bool sh39_release_set_rewrite(text directory, text pattern, text replacement) {
    text filename = sh39_library_join(directory, "OpenC-Core-1.0-release-record.json");
    DBuffer source = sh39_library_read(filename, 65536); DBuffer changed = d_buffer_create(source.length + 4096);
    bool found = source.ok && native_contains(d_buffer_text(source), pattern); if found { sh39_library_replace(changed, d_buffer_text(source), pattern, replacement); }
    bool written = found && changed.ok && sh39_library_write(filename, changed); d_buffer_destroy(changed); d_buffer_destroy(source); return written;
}

unsafe bool sh39_release_set_drop(text directory, text name) {
    return sh39_library_remove(sh39_library_join(directory, name));
}

unsafe void sh39_release_set_cli_request(text directory, text intent, text digest, ref DBuffer request) {
    d_put(request, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"verify-set\",\"directory\":");
    sh39_library_json(request, directory); d_put(request, ",\"intent\":"); sh39_library_json(request, intent);
    d_put(request, ",\"intent_sha256\":"); sh39_library_json(request, digest);
    d_put(request, ",\"commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"published\":false}");
}

unsafe bool sh39_release_set_cli_observe(text compiler, text root, text output, text name, ref DBuffer request, bool expected, ref DBuffer report) {
    text request_path = sh39_library_join(output, text.concat(name, ".request.json")); text destination = sh39_library_join(output, text.concat(name, "-receipt"));
    bool prepared = request.ok && sh39_library_write(request_path, request);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool release");
    sh39_library_arg(command, text.concat("--root=", root)); sh39_library_arg(command, text.concat("--request=", request_path)); sh39_library_arg(command, text.concat("--output=", destination));
    Sh39Capture capture = sh39_capture_create(1048576); bool observed = false;
    if prepared { observed = command.ok && sh39_process_capture(d_buffer_text(command), root, "", 30000, capture) && sh39_library_capture_ok(capture, 268435456, 1048576); }
    DBuffer receipt = sh39_library_read(sh39_library_join(destination, "release-receipt.json"), 65536); text body = d_buffer_text(receipt);
    i32 exit_code = 1; text state = "FAIL"; if expected { exit_code = 0; state = "PASS"; }
    bool valid = observed && capture.exit_code == exit_code && capture.errors.length == 0 && receipt.ok && d_buffer_text(capture.output) == body &&
        sh39_library_field(body, "schema") == "openc.sh39.release_set_receipt.v1" && sh39_library_field(body, "status") == state &&
        sh39_library_raw(body, "network_accessed") == "false" && sh39_library_raw(body, "publication_attempted") == "false" &&
        sh39_library_raw(body, "release_authorized") == "false" && sh39_library_raw(body, "foreign_runtime_invoked") == "false";
    if expected { valid = valid && sh39_library_raw(body, "input_unchanged") == "true" && sh39_release_member_count(sh39_library_raw(body, "assets")) == 16; }
    else { valid = valid && sh39_library_raw(body, "assets") == "null"; }
    d_put(report, ",{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command));
    d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, capture); d_put(report, ",\"status\":"); sh39_put_status(report, valid); d_put_byte(report, 125);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(receipt); d_buffer_destroy(command); return valid;
}

unsafe usize sh39_release_set_cli_tests(text compiler, text root, text output, text intent, ref DBuffer report) {
    DBuffer prefix = d_buffer_create(text.byte_length(root) + 2); DBuffer normalized = d_buffer_create(text.byte_length(output) + 1);
    ptr byte prefix_owner = reinterpret(ptr byte, &prefix); scope d_buffer_destroy_owner(prefix_owner);
    ptr byte normalized_owner = reinterpret(ptr byte, &normalized); scope d_buffer_destroy_owner(normalized_owner);
    usize cursor = 0;
    while cursor < text.byte_length(root) { u8 value = byte_at_or_zero(root, cursor); if value == 92 { value = 47; } d_put_byte(prefix, value); cursor = cursor + 1; }
    if prefix.length == 0 || *(prefix.data + prefix.length - 1) != cast(byte, 47) { d_put_byte(prefix, 47); }
    cursor = 0;
    while cursor < text.byte_length(output) { u8 value = byte_at_or_zero(output, cursor); if value == 92 { value = 47; } d_put_byte(normalized, value); cursor = cursor + 1; }
    if !prefix.ok || !normalized.ok || !cli_has_prefix(d_buffer_text(normalized), d_buffer_text(prefix)) { return 0; }
    text relative = cli_remove_prefix(d_buffer_text(normalized), d_buffer_text(prefix)); if !sh39_release_relative(relative) { return 0; }
    text intent_relative = text.concat(relative, "/intent.json");
    DBuffer digest = d_buffer_create(65); DBuffer source = d_buffer_create(1024); d_put(source, intent);
    winmd_sha256_hex(source.data, source.length, digest);
    bool ready = digest.ok && digest.length == 64 && sh39_library_write(sh39_library_join(output, "intent.json"), source);
    text[12] labels = {"valid", "tampered-vsix", "extra-file", "nested-extra-file", "missing-file", "empty-checksum-file", "digest-relabelled-empty-checksums", "missing-gate", "premature-authorization", "record-self-inclusion", "duplicate-artifact", "wrong-commit"};
    usize index = 0; usize passed = 0;
    while index < 12 {
        DBuffer request = d_buffer_create(8192); sh39_release_set_cli_request(text.concat(text.concat(relative, "/"), labels[index]), intent_relative, d_buffer_text(digest), request);
        if ready && sh39_release_set_cli_observe(compiler, root, output, text.concat("cli-", labels[index]), request, index == 0, report) { passed = passed + 1; }
        d_buffer_destroy(request); index = index + 1;
    }
    DBuffer baseline = d_buffer_create(8192); sh39_release_set_cli_request(text.concat(relative, "/valid"), intent_relative, d_buffer_text(digest), baseline);
    text[14] patterns = {"\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", d_buffer_text(digest), "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", intent_relative, intent_relative};
    text[14] replacements = {"\"published\":\"false\"", "\"published\":0", "\"published\":null", "\"published\":true", "\"published\":[]", "\"published\":{}", "\"published\":false,\"published\":false", "\"published\":false,\"extra\":true", "\"published\":false,\"directory\":\"other\"", "\"published\":false,\"commit\":\"bad\"", "0000000000000000000000000000000000000000000000000000000000000000", "bad", "../intent.json", "C:/intent.json"};
    index = 0;
    while index < 14 {
        DBuffer request = d_buffer_create(8192); sh39_library_replace(request, d_buffer_text(baseline), patterns[index], replacements[index]);
        DBuffer name = d_buffer_create(64); d_put(name, "cli-request-rejection-"); d_put_usize(name, index);
        if ready && sh39_release_set_cli_observe(compiler, root, output, d_buffer_text(name), request, false, report) { passed = passed + 1; }
        d_buffer_destroy(name); d_buffer_destroy(request); index = index + 1;
    }
    d_buffer_destroy(baseline); d_buffer_destroy(digest); d_buffer_destroy(source); return passed;
}

unsafe i32 main() {
    if process.argument_count() != 2 && process.argument_count() != 3 { return 64; } text root = process.argument(0); text output = process.argument(1);
    bool admitted = sh39_library_mkdir(output); DBuffer before = d_buffer_create(65536); text[6] sources = {"sh39_release_json.p", "sh39_release_evidence.p", "sh39_release_policy.p", "sh39_release.p", "sh39_release_io.p", "sh39_release_set.p"}; usize input_index = 0;
    while input_index < 6 { admitted = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, before) && admitted; input_index = input_index + 1; }
    DBuffer report = d_buffer_create(65536); d_put(report, "{\"schema\":\"openc.sh39.release_set_component.v1\",\"scope\":\"publication-directory-verifier-not-assembly-candidate-or-publishing\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"cases\":[");
    text intent = "{\"version\":\"1.0.1\",\"release_scope\":\"windows_x86_64_hosted\"}"; text commit = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    text[12] labels = {"valid", "tampered-vsix", "extra-file", "nested-extra-file", "missing-file", "empty-checksum-file", "digest-relabelled-empty-checksums", "missing-gate", "premature-authorization", "record-self-inclusion", "duplicate-artifact", "wrong-commit"};
    DBuffer first = d_buffer_create(65536); DBuffer second = d_buffer_create(65536); usize index = 0; usize passed = 0;
    while index < 12 {
        text directory = sh39_library_join(output, labels[index]); bool ready = admitted && sh39_release_set_fixture(directory, index == 6);
        if index == 1 { ready = sh39_library_put_file(sh39_library_join(directory, "OpenC-vscode-1.0.1.vsix"), "tampered") && ready; }
        if index == 2 { ready = sh39_library_put_file(sh39_library_join(directory, "extra.bin"), "extra") && ready; }
        if index == 3 { ready = sh39_library_mkdir(sh39_library_join(directory, "nested")) && sh39_library_put_file(sh39_library_join(directory, "nested/extra.bin"), "extra") && ready; }
        if index == 4 { ready = sh39_release_set_drop(directory, "OpenC-vscode-1.0.1.vsix") && ready; }
        if index == 5 { ready = sh39_library_put_file(sh39_library_join(directory, "OpenC-Core-1.0-SHA256SUMS.txt"), "") && ready; }
        if index == 7 { ready = sh39_release_set_rewrite(directory, ",{\"id\":\"G29\",\"status\":\"PASS\"}", "") && ready; }
        if index == 8 { ready = sh39_release_set_rewrite(directory, "\"status\":\"CANDIDATE_RELEASE_READY\"", "\"status\":\"AUTHORIZED\"") && ready; }
        if index == 9 { ready = sh39_release_set_rewrite(directory, "OpenC-Core-1.0-SHA256SUMS.txt", "OpenC-Core-1.0-release-record.json") && ready; }
        if index == 10 { ready = sh39_release_set_rewrite(directory, "OpenC-Core-1.0-security.md", "OpenC-Core-1.0-standard.md") && ready; }
        if index == 11 { ready = sh39_release_set_rewrite(directory, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb") && ready; }
        DBuffer snapshot = d_buffer_create(65536); DBuffer errors = d_buffer_create(4096); bool observed = false;
        if ready { observed = sh39_release_verify_set(directory, intent, commit, false, snapshot, errors); }
        bool okay = ready && observed == (index == 0); if index == 0 && observed { d_put(first, d_buffer_text(snapshot)); }
        if index != 0 { d_put_byte(report, 44); } d_put(report, "{\"name\":"); sh39_library_json(report, labels[index]); d_put(report, ",\"observed\":"); native_put_bool(report, observed);
        d_put(report, ",\"diagnostics\":"); sh39_library_json(report, d_buffer_text(errors)); d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125);
        if okay { passed = passed + 1; } d_buffer_destroy(errors); d_buffer_destroy(snapshot); index = index + 1;
    }
    text twin = sh39_library_join(output, "twin"); DBuffer twin_errors = d_buffer_create(4096); bool twin_ready = admitted && sh39_release_set_fixture(twin, false);
    bool equal = twin_ready && sh39_release_verify_set(twin, intent, commit, false, second, twin_errors) && first.length > 0 && sh39_library_same(first, second);
    d_put(report, ",{\"name\":\"independent-directory-snapshots-equal\",\"status\":"); sh39_put_status(report, equal); d_put(report, "}"); if equal { passed = passed + 1; }
    usize required = 13;
    if process.argument_count() == 3 { required = required + 26; passed = passed + sh39_release_set_cli_tests(process.argument(2), root, output, intent, report); }
    d_put_byte(report, 93);
    DBuffer after = d_buffer_create(65536); bool immutable = true; input_index = 0;
    while input_index < 6 { immutable = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, after) && immutable; input_index = input_index + 1; }
    immutable = sh39_library_same(before, after) && immutable; bool complete = admitted && passed == required && immutable && report.ok;
    d_put(report, ",\"required\":"); d_put_usize(report, required); d_put(report, ",\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); io.print(d_buffer_text(report));
    d_buffer_destroy(report); d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(first); d_buffer_destroy(second); d_buffer_destroy(twin_errors); if complete && written { return 0; } return 1;
}
