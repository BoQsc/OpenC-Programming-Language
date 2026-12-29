import system.memory;
import system.text;

unsafe text sh39_release_local_checks() {
    return "\nbyte_exact_fixed_point\nfull_native_workflow_19\nstrict_twenty_generations\nworker_faults_28\nordinary_cache_cases_30\ninteger_and_fallback_cases_32\nmatching_clean_editor_profile\nnative_finalization_44\nnative_release_nine\nindependent_archive_manifests\nindependent_standalone_programs_and_conformance\nrestricted_host_available_dmd_ratios\nrestricted_large_dmd_engineering_target\nimmutable_public_1_0_0_assets\n";
}

unsafe usize sh39_release_local_map(text document, text allowed, bool only_true, text wanted, ref text selected) {
    selected = ""; if !sh39_json_valid(document) { return ~cast(usize, 0); }
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(document, state, 123) { return ~cast(usize, 0); }
    DBuffer seen = d_buffer_create(65537); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(seen_owner); d_put_byte(seen, 10); usize count = 0;
    while !state.failed {
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { break; }
        usize first = state.cursor; project_json_string(document, state);
        text key = sh39_library_decode(sh39_library_slice(document, first, state.cursor - first));
        DBuffer needle = d_buffer_create(text.byte_length(key) + 3); d_put_byte(needle, 10); d_put(needle, key); d_put_byte(needle, 10);
        bool valid = key != "" && !native_contains(key, "\n") && needle.ok && !native_contains(d_buffer_text(seen), d_buffer_text(needle)) &&
            (allowed == "" || native_contains(allowed, d_buffer_text(needle))); d_buffer_destroy(needle);
        if !valid || !project_json_take(document, state, 58) { return ~cast(usize, 0); }
        d_put(seen, key); d_put_byte(seen, 10); project_json_skip_space(document, state); first = state.cursor;
        if !sh39_json_value(document, state, 1) { return ~cast(usize, 0); } text value = sh39_library_slice(document, first, state.cursor - first);
        if only_true && value != "true" { return ~cast(usize, 0); } if key == wanted { selected = value; } count = count + 1;
        if count > 4096 || !seen.ok { return ~cast(usize, 0); }
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { break; } if !project_json_take(document, state, 44) { return ~cast(usize, 0); }
    }
    if !project_json_take(document, state, 125) || state.failed { return ~cast(usize, 0); } return count;
}

unsafe bool sh39_release_local_archive(text filename, text compiler_hash, text output, ref DBuffer members, ref DBuffer errors) {
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open(filename, zip); if !sh39_release_issue(opened.ok, "local ZIP preflight failed", errors) { return false; }
    if !sh39_release_issue(zip.entries > 0 && zip.entries <= 256, "local ZIP member budget failed", errors) { return false; }
    DBuffer names = d_buffer_create(393212); ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    DBuffer seen = d_buffer_create(16641); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(seen_owner);
    usize summary_offset = 0; usize summary_compressed = 0; usize summary_bytes = 0; usize summary_crc = 0; usize summary_method = 0; usize summaries = 0; usize expanded = 0; usize index = 0;
    while index < zip.entries {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { return sh39_release_issue(false, "local ZIP member metadata failed", errors); }
        if entry.bytes > 33554432 - expanded { return sh39_release_issue(false, "local ZIP expanded byte budget failed", errors); } expanded = expanded + entry.bytes;
        DBuffer digest = d_buffer_create(65);
        ptr byte original_data = sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &entry.original)));
        winmd_sha256_hex(original_data, text.byte_length(entry.original), digest);
        bool unique = digest.ok && digest.length == 64 && !native_contains(d_buffer_text(seen), d_buffer_text(digest));
        d_put(seen, d_buffer_text(digest)); d_put_byte(seen, 10); d_buffer_destroy(digest);
        if !unique || !seen.ok { return sh39_release_issue(false, "local ZIP duplicate member name", errors); }
        if entry.original == "SUMMARY.json" {
            summaries = summaries + 1; summary_offset = entry.offset; summary_compressed = entry.compressed; summary_bytes = entry.bytes; summary_crc = entry.crc; summary_method = entry.method;
        }
        index = index + 1;
    }
    if !sh39_release_issue(summaries == 1 && summary_bytes <= 65536, "local SUMMARY missing or oversized", errors) { return false; }
    text summary_path = sh39_library_join(output, "local-summary.raw.json"); text summary_hash;
    status decoded = sh39_release_unpack_slice(filename, summary_offset, summary_compressed, summary_bytes, summary_method, summary_crc, summary_path, out summary_hash);
    if !sh39_release_issue(decoded.ok, "local SUMMARY member decode failed", errors) { return false; }
    DBuffer summary = sh39_library_read(summary_path, 65536); ptr byte summary_owner = reinterpret(ptr byte, &summary); scope d_buffer_destroy_owner(summary_owner);
    bool cleaned = sh39_library_remove(summary_path);
    text document = d_buffer_text(summary); text checks = sh39_library_raw(document, "checks"); text files = sh39_library_raw(document, "files");
    text unused = ""; usize check_count = sh39_release_local_map(checks, sh39_release_local_checks(), true, "", unused);
    usize file_count = sh39_release_local_map(files, "", false, "", unused);
    bool valid = cleaned && summary.ok && sh39_release_object(document, "", 0) && sh39_library_field(document, "schema") == "openc.sh27.local_verification.v1" &&
        sh39_library_field(document, "status") == "PASS_LOCAL_GATES" && sh39_library_field(document, "compiler_sha256") == compiler_hash &&
        check_count == 14 && file_count == zip.entries - 1;
    if !sh39_release_issue(valid, "local SUMMARY identity/checks/coverage failed", errors) { return false; }
    zip.cursor = zip.central; zip.ordinal = 0; index = 0; usize recorded = 0; d_put_byte(members, 123);
    while index < zip.entries {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { return sh39_release_issue(false, "local ZIP changed during validation", errors); }
        if entry.original != "SUMMARY.json" {
            text record = ""; if sh39_release_local_map(files, "", false, entry.original, record) != file_count { return false; }
            text size_raw = ""; usize record_count = sh39_release_local_map(record, "", false, "bytes", size_raw); usize declared;
            status size = sh39_release_uint(size_raw, out declared);
            if !size.ok { return sh39_release_issue(false, "local member declared size invalid", errors); }
            text digest_raw = ""; if sh39_release_local_map(record, "", false, "sha256", digest_raw) != record_count { return false; } text wanted = sh39_library_decode(digest_raw);
            if declared != entry.bytes || !sh39_release_hex(wanted, 64) { return sh39_release_issue(false, "local member size or digest invalid", errors); }
            text digest; status unpacked = sh39_release_unpack_slice(filename, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, "", out digest);
            if !unpacked.ok { return sh39_release_issue(false, "local member CRC or decode failed", errors); }
            if digest != wanted { return sh39_release_issue(false, "local raw member SHA-256 differs", errors); }
            if recorded != 0 { d_put_byte(members, 44); } sh39_host_json(members, entry.original); d_put(members, ":{\"bytes\":"); d_put_usize(members, declared);
            d_put(members, ",\"sha256\":"); sh39_host_json(members, digest); d_put_byte(members, 125); recorded = recorded + 1;
        }
        index = index + 1;
    }
    d_put_byte(members, 125); return members.ok && recorded == zip.entries - 1;
}

unsafe bool sh39_release_local_verification(text root, text qualification, text fresh_output, ref DBuffer receipt) {
    text local = sh39_library_raw(qualification, "local_verification"); text relative = sh39_library_field(local, "path");
    text compiler_hash = sh39_library_field(qualification, "compiler_sha256"); text expected_hash = sh39_library_field(local, "sha256");
    DBuffer errors = d_buffer_create(65536); ptr byte errors_owner = reinterpret(ptr byte, &errors); scope d_buffer_destroy_owner(errors_owner);
    usize expected_size; status size = sh39_release_uint(sh39_library_raw(local, "bytes"), out expected_size);
    bool valid = false; bool fresh = false; bool copied = false;
    DBuffer members = d_buffer_create(131072); ptr byte members_owner = reinterpret(ptr byte, &members); scope d_buffer_destroy_owner(members_owner);
    if size.ok {
        valid = expected_size <= 16777216 && relative == ".github/release-evidence/v1.0.1/local-verification.zip" && sh39_release_hex(compiler_hash, 64) && sh39_release_hex(expected_hash, 64);
        if valid {
            text filename = sh39_library_join(sh39_library_join(root, ".."), relative); usize actual_size; text actual_hash;
            status measured = sh39_release_file_hash(filename, 16777216, out actual_size, out actual_hash);
            if measured.ok { valid = actual_size == expected_size && actual_hash == expected_hash; } else { valid = false; }
            if valid {
                fresh = sh39_library_mkdir(fresh_output); valid = fresh;
                if valid { valid = sh39_release_local_archive(filename, compiler_hash, fresh_output, members, errors); }
                if valid {
                    usize copy_size; text copy_hash;
                    status retained = sh39_release_file_copy_new(filename, sh39_library_join(fresh_output, "local-verification.zip"), 16777216, out copy_size, out copy_hash);
                    if retained.ok { copied = copy_size == expected_size && copy_hash == expected_hash; } valid = copied;
                }
            }
        }
    }
    if !valid && errors.length == 0 { sh39_release_issue(false, "local archive request, digest, output or retained copy failed", errors); }
    d_put(receipt, "{\"schema\":\"openc.sh39.local_verification_receipt.v1\",\"scope\":\"retained-local-archive-content-policy-not-new-qualification\",\"network_accessed\":false,\"publication_attempted\":false,\"release_authorized\":false,\"path\":"); sh39_host_json(receipt, relative);
    d_put(receipt, ",\"sha256\":"); sh39_host_json(receipt, expected_hash); d_put(receipt, ",\"compiler_sha256\":"); sh39_host_json(receipt, compiler_hash);
    d_put(receipt, ",\"fresh_output\":"); native_put_bool(receipt, fresh); d_put(receipt, ",\"archive_copied\":"); native_put_bool(receipt, copied);
    d_put(receipt, ",\"members\":"); if valid { d_put(receipt, d_buffer_text(members)); } else { d_put(receipt, "null"); }
    d_put(receipt, ",\"diagnostics\":"); sh39_host_json(receipt, d_buffer_text(errors)); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, valid); d_put(receipt, "}\n");
    bool persisted = false;
    if fresh && receipt.ok {
        status written = sh39_release_file_write_new(sh39_library_join(fresh_output, "local-verification-receipt.json"), receipt.data, receipt.length); persisted = written.ok;
    }
    return valid && persisted && receipt.ok && errors.ok;
}
