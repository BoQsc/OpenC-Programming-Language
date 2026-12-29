import system.memory;
import system.text;

text sh39_release_asset_name(usize index, text version) {
    if index == 0 { return "OpenC-Core-1.0-standard.md"; } if index == 1 { return "OpenC-Core-1.0-grammar.ebnf"; }
    if index == 2 { return "OpenC-Core-1.0-rule-index.json"; } if index == 3 { return "OpenC-Core-1.0-diagnostics.json"; }
    if index == 4 { return "OpenC-Core-1.0-rationale.md"; } if index == 5 { return "OpenC-Core-1.0-security.md"; }
    if index == 6 { return "OpenC-Core-1.0-reference-source.zip"; }
    if index == 7 { return text.concat(text.concat("OpenC-Hosted-", version), "-windows-x86_64-standalone.zip"); }
    if index == 8 { return text.concat(text.concat("OpenC-vscode-", version), ".vsix"); }
    if index == 9 { return text.concat(text.concat("OpenC-", version), "-native-release-result.json"); }
    if index == 10 { return text.concat(text.concat("OpenC-", version), "-finalization-audit.json"); }
    if index == 11 { return text.concat(text.concat("OpenC-", version), "-conformance-report.json"); }
    if index == 12 { return text.concat(text.concat("OpenC-", version), "-contract-audit.json"); }
    if index == 13 && version == "1.0.1" { return "OpenC-1.0.1-SH27-evidence.zip"; }
    if (index == 13 && version == "1.0.0") || (index == 14 && version == "1.0.1") { return "OpenC-Core-1.0-SHA256SUMS.txt"; }
    if (index == 14 && version == "1.0.0") || (index == 15 && version == "1.0.1") { return "OpenC-Core-1.0-release-record.json"; } return "";
}

unsafe bool sh39_release_asset_name_valid(text value, text version) {
    usize index = 0; usize count = 15; if version == "1.0.1" { count = 16; }
    while index < count { if sh39_release_asset_name(index, version) == value { return true; } index = index + 1; } return false;
}

unsafe bool sh39_release_asset_records(text directory, text record, text version, ref DBuffer errors) {
    text artifacts = sh39_library_raw(record, "artifacts"); text checksums = sh39_library_raw(record, "checksums");
    usize expected = 14; if version == "1.0.1" { expected = 15; }
    if !sh39_release_issue(sh39_release_array_count(artifacts) == expected && sh39_release_array_count(checksums) == expected, "release-record artifact/checksum counts differ", errors) { return false; }
    DBuffer seen = d_buffer_create(65536); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(seen_owner); d_put_byte(seen, 10);
    JsonState entries = JsonState{cursor = 0, failed = false}; JsonState sums = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !entries.failed {
        text entry = sh39_library_next(artifacts, entries); if entry == "" { break; } text checksum = sh39_library_next(checksums, sums);
        text path = sh39_library_field(entry, "path"); text wanted_hash = sh39_library_field(entry, "sha256");
        DBuffer key = d_buffer_create(text.byte_length(path) + 3); d_put_byte(key, 10); d_put(key, path); d_put_byte(key, 10);
        bool valid_name = path != "OpenC-Core-1.0-release-record.json" && sh39_release_asset_name_valid(path, version) && key.ok && !native_contains(d_buffer_text(seen), d_buffer_text(key));
        d_put(seen, path); d_put_byte(seen, 10); d_buffer_destroy(key);
        if !sh39_release_issue(valid_name && sh39_release_hex(wanted_hash, 64) &&
            sh39_release_object(entry, "\npath\nbytes\nsha256\nrole\nmedia_type\n", 5) && sh39_library_field(entry, "role") != "" && sh39_library_field(entry, "media_type") != "", "unsafe/duplicate/malformed artifact record", errors) ||
            !sh39_release_issue(sh39_release_object(checksum, "\npath\nsha256\n", 2) && sh39_library_field(checksum, "path") == path && sh39_library_field(checksum, "sha256") == wanted_hash, "release-record checksum coverage/order differs", errors) { return false; }
        usize wanted_size; status parsed = sh39_release_uint(sh39_library_raw(entry, "bytes"), out wanted_size);
        if parsed.ok {
            usize actual_size; text actual_hash; status read = sh39_release_file_hash(sh39_library_join(directory, path), wanted_size, out actual_size, out actual_hash);
            if read.ok { if actual_size != wanted_size || actual_hash != wanted_hash { return sh39_release_issue(false, "artifact bytes/digest differ", errors); } }
            else { return sh39_release_issue(false, "artifact missing, over bound or unreadable", errors); }
        } else { return sh39_release_issue(false, "artifact byte count is not an integer", errors); }
        count = count + 1;
    } return !entries.failed && !sums.failed && count == expected && seen.ok;
}

unsafe bool sh39_release_verify_set(text directory, text intent, text commit, bool published, ref DBuffer snapshot, ref DBuffer errors) {
    DBuffer record = sh39_library_read(sh39_library_join(directory, "OpenC-Core-1.0-release-record.json"), 4194304);
    ptr byte record_owner = reinterpret(ptr byte, &record); scope d_buffer_destroy_owner(record_owner);
    if !sh39_release_issue(record.ok && sh39_release_record_policy(d_buffer_text(record), intent, commit, published, errors), "publication release-record policy differs", errors) { return false; }
    text version = sh39_library_field(intent, "version"); usize expected = 15; if version == "1.0.1" { expected = 16; }
    Sh39ReleaseFiles files = Sh39ReleaseFiles{names = d_buffer_create(4194304), count = 0, errors = 0};
    sh39_release_files(directory, "", 0, 4096, files);
    bool complete = sh39_release_issue(files.errors == 0 && files.names.ok && files.count == expected, "publication directory has missing/extra/unsafe files", errors);
    if complete { complete = sh39_release_asset_records(directory, d_buffer_text(record), version, errors); }
    DBuffer expected_sums = d_buffer_create(65536); text previous = ""; usize count = 0; d_put_byte(snapshot, 123);
    while complete {
        text path = sh39_audit_next_path(d_buffer_text(files.names), previous); if path == "" { break; } previous = path;
        if !sh39_release_asset_name_valid(path, version) { complete = sh39_release_issue(false, "publication filename is outside the authorized set", errors); break; }
        usize length; text digest; status read = sh39_release_file_hash(sh39_library_join(directory, path), 4294967294, out length, out digest);
        if read.ok {
            if count != 0 { d_put_byte(snapshot, 44); } sh39_library_json(snapshot, path); d_put(snapshot, ":{\"bytes\":"); d_put_usize(snapshot, length); d_put(snapshot, ",\"sha256\":"); sh39_library_json(snapshot, digest); d_put_byte(snapshot, 125);
            if path != "OpenC-Core-1.0-release-record.json" && path != "OpenC-Core-1.0-SHA256SUMS.txt" { d_put(expected_sums, digest); d_put(expected_sums, "  "); d_put(expected_sums, path); d_put_byte(expected_sums, 10); }
            count = count + 1;
        } else { complete = sh39_release_issue(false, "publication snapshot file unreadable/over bound", errors); }
    }
    d_put_byte(snapshot, 125);
    DBuffer actual_sums = sh39_library_read(sh39_library_join(directory, "OpenC-Core-1.0-SHA256SUMS.txt"), 65536);
    complete = actual_sums.ok && sh39_library_same(expected_sums, actual_sums) && count == expected && snapshot.ok && complete;
    if !complete { sh39_release_issue(false, "publication snapshot/checksum bytes differ", errors); }
    d_buffer_destroy(actual_sums); d_buffer_destroy(expected_sums); d_buffer_destroy(files.names); return complete;
}

unsafe bool sh39_release_set_request(text root, text request, text output, ref DBuffer receipt) {
    DBuffer errors = d_buffer_create(65536); DBuffer before = d_buffer_create(65536); DBuffer after = d_buffer_create(65536);
    ptr byte errors_owner = reinterpret(ptr byte, &errors); scope d_buffer_destroy_owner(errors_owner);
    ptr byte before_owner = reinterpret(ptr byte, &before); scope d_buffer_destroy_owner(before_owner);
    ptr byte after_owner = reinterpret(ptr byte, &after); scope d_buffer_destroy_owner(after_owner);
    text relative = sh39_library_field(request, "directory"); text intent_relative = sh39_library_field(request, "intent");
    text expected = sh39_library_field(request, "intent_sha256"); text commit = sh39_library_field(request, "commit");
    text state = sh39_library_raw(request, "published");
    bool parsed = sh39_release_object(request, "\nschema\noperation\ndirectory\nintent\nintent_sha256\ncommit\npublished\n", 7) &&
        sh39_library_field(request, "schema") == "openc.sh39.release_request.v1" && sh39_library_field(request, "operation") == "verify-set" &&
        sh39_release_relative(relative) && sh39_release_relative(intent_relative) && sh39_release_hex(expected, 64) &&
        sh39_release_hex(commit, 40) && (state == "true" || state == "false");
    bool fresh = output != "" && sh39_library_attributes(output) == 4294967295 && sh39_library_mkdir(output);
    bool valid = sh39_release_issue(parsed, "invalid verify-set request/schema/path/hash/boolean", errors) && fresh;
    DBuffer intent = d_buffer_create(1); DBuffer digest = d_buffer_create(65);
    text intent_path = ""; text directory = ""; bool unchanged = false;
    if valid {
        intent_path = sh39_release_input(root, intent_relative); directory = sh39_release_input(root, relative);
        d_buffer_destroy(intent); intent = sh39_library_read(intent_path, 1048576);
        if intent.ok { winmd_sha256_hex(intent.data, intent.length, digest); }
        valid = sh39_release_issue(intent.ok && digest.ok && digest.length == 64 && d_buffer_text(digest) == expected,
            "intent bytes/digest differ", errors);
        if valid { valid = sh39_release_verify_set(directory, d_buffer_text(intent), commit, state == "true", before, errors); }
        if valid {
            unchanged = sh39_release_verify_set(directory, d_buffer_text(intent), commit, state == "true", after, errors) &&
                sh39_library_same(before, after) && sh39_library_hash(intent_path, expected);
            valid = sh39_release_issue(unchanged, "publication set or intent changed during verification", errors);
        }
    }
    bool complete = valid && unchanged && errors.ok && before.ok && after.ok;
    d_put(receipt, "{\"schema\":\"openc.sh39.release_set_receipt.v1\",\"implementation_language\":\"OpenC\",\"operation\":\"verify-set\",\"scope\":\"local-publication-set-bytes-and-policy-not-hosted-provenance-or-publication-authority\",\"foreign_runtime_invoked\":false,\"network_accessed\":false,\"publication_attempted\":false,\"release_authorized\":false,\"directory\":");
    sh39_library_json(receipt, relative); d_put(receipt, ",\"intent_sha256\":"); sh39_library_json(receipt, d_buffer_text(digest));
    d_put(receipt, ",\"commit\":"); sh39_library_json(receipt, commit); d_put(receipt, ",\"published\":");
    if state == "true" { d_put(receipt, "true"); } else { d_put(receipt, "false"); }
    d_put(receipt, ",\"input_unchanged\":"); native_put_bool(receipt, unchanged); d_put(receipt, ",\"assets\":");
    if complete { d_put(receipt, d_buffer_text(before)); } else { d_put(receipt, "null"); }
    d_put(receipt, ",\"diagnostics\":"); sh39_library_json(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, complete); d_put(receipt, "}\n");
    bool written = fresh && sh39_library_write(sh39_library_join(output, "release-receipt.json"), receipt);
    d_buffer_destroy(intent); d_buffer_destroy(digest); return complete && receipt.ok && written;
}
