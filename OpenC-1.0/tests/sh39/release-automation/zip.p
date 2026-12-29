import system.io;
import system.memory;
import system.process;
import system.text;

unsafe usize sh39_release_zip_test_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); } return 256;
}

unsafe bool sh39_release_zip_test_sources(text root, ref DBuffer hashes) {
    usize index = 0;
    while index < 4 {
        text name = "sh39_release_stream.p"; if index == 1 { name = "sh39_release_inflate.p"; }
        else if index == 2 { name = "sh39_release_zip.p"; } else if index == 3 { name = "sh39_release_zip_index.p"; }
        if !cli_workflow_sha256(sh39_library_join(sh39_library_join(root, "compiler/selfhost/source"), name), hashes) { return false; } index = index + 1;
    }
    return hashes.ok && hashes.length == 256;
}

unsafe bool sh39_release_zip_test_synthetic(text filename, text row) {
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open(filename, zip); bool expected = sh39_library_raw(row, "expected") == "true";
    if !expected { return opened.code == 2; } if !opened.ok { return false; }
    usize required = sh39_json_integer(row, "members"); if zip.entries != required { return false; }
    DBuffer names = d_buffer_create(393212); ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    usize index = 0;
    while index < required {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { return false; }
        if entry.name != sh39_library_field(row, "normalized") { return false; }
        text digest; status decoded = sh39_release_unpack_slice(filename, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, "", out digest);
        bool content = sh39_library_raw(row, "content_expected") == "true";
        if content { if !decoded.ok { return false; } if digest != sh39_library_field(row, "sha256") { return false; } }
        else if decoded.code != 2 { return false; } index = index + 1;
    }
    Sh39ReleaseZipEntry absent; status completed = sh39_release_zip_next(zip, names, out absent); return completed.code == 1;
}

unsafe bool sh39_release_zip_test_retained(text root, text path, text rows, ref usize members) {
    text filename = sh39_release_input(root, path); text expected_hash = ""; usize expected_count = 0;
    JsonState inventory = JsonState{cursor = 0, failed = false};
    while !inventory.failed {
        text row = sh39_library_next(rows, inventory); if row == "" { break; }
        if sh39_library_field(row, "path") == path { expected_hash = sh39_library_field(row, "archive_sha256"); expected_count = expected_count + 1; }
    }
    if inventory.failed || expected_count == 0 || !sh39_library_hash(filename, expected_hash) { return false; }
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open(filename, zip); if !opened.ok { return false; } if zip.entries != expected_count { return false; }
    DBuffer names = d_buffer_create(393212); ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    usize index = 0;
    while index < expected_count {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { return false; }
        text prefix = "local-verification.zip/"; if native_contains(path, "post-publication-validation.zip") { prefix = "post-publication-validation.zip/"; }
        else if native_contains(path, "publication-verification.zip") { prefix = "publication-verification.zip/"; }
        text wanted = text.concat(prefix, entry.original); text matched = ""; usize matches = 0; JsonState search = JsonState{cursor = 0, failed = false};
        while !search.failed {
            text candidate = sh39_library_next(rows, search); if candidate == "" { break; }
            if sh39_library_field(candidate, "path") == path && sh39_library_field(candidate, "name") == wanted { matched = candidate; matches = matches + 1; }
        }
        if search.failed || matches != 1 || entry.offset != sh39_json_integer(matched, "offset") || entry.compressed != sh39_json_integer(matched, "compressed") ||
            entry.bytes != sh39_json_integer(matched, "bytes") || entry.method != sh39_json_integer(matched, "method") || entry.crc != sh39_json_integer(matched, "crc32") { return false; }
        text digest; status decoded = sh39_release_unpack_slice(filename, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, "", out digest);
        if !decoded.ok { return false; } if digest != sh39_library_field(matched, "sha256") { return false; }
        members = members + 1; index = index + 1;
    }
    Sh39ReleaseZipEntry absent; status completed = sh39_release_zip_next(zip, names, out absent);
    return completed.code == 1 && sh39_library_hash(filename, expected_hash);
}

unsafe i32 main() {
    if process.argument_count() != 2 { return 64; } text root = process.argument(0); text output = process.argument(1);
    text inventory_path = sh39_library_join(root, "tests/sh39/release-automation/zip-inventory.json");
    text retained_path = sh39_library_join(root, "tests/sh39/release-automation/inflate-inventory.json");
    DBuffer inventory = sh39_library_read(inventory_path, 131072); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    DBuffer retained = sh39_library_read(retained_path, 131072); ptr byte retained_owner = reinterpret(ptr byte, &retained); scope d_buffer_destroy_owner(retained_owner);
    DBuffer initial = d_buffer_create(257); bool admitted = inventory.ok && retained.ok && sh39_library_hash(inventory_path, "1e54513ade8281d0396afea9d396f65e6830a78ecd1092e72766ef82d1746be3") &&
        sh39_library_hash(retained_path, "5e0a401e1a994ff5ffd9fb55197b928c84d9687a051b4d8feb93646188a8bb7f") && sh39_library_mkdir(output) && sh39_release_zip_test_sources(root, initial);
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_zip_component.v1\",\"scope\":\"bounded-ZIP-preflight-and-member-bytes-not-hosted-provenance-or-qualification\",\"foreign_runtime_invoked\":false,\"admitted\":"); native_put_bool(report, admitted); d_put(report, ",\"cases\":[");
    text rows = sh39_library_raw(d_buffer_text(inventory), "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        text hex = sh39_library_field(row, "hex"); DBuffer raw = d_buffer_create(text.byte_length(hex) / 2 + 1); usize cursor = 0; bool ready = admitted && text.byte_length(hex) % 2 == 0;
        while ready && cursor < text.byte_length(hex) {
            usize high = sh39_release_zip_test_digit(byte_at_or_zero(hex, cursor)); usize low = sh39_release_zip_test_digit(byte_at_or_zero(hex, cursor + 1));
            if high > 15 || low > 15 { ready = false; break; } d_put_byte(raw, cast(u8, high * 16 + low)); cursor = cursor + 2;
        }
        DBuffer label = d_buffer_create(64); d_put(label, "archive-"); d_put_usize(label, count); d_put(label, ".zip"); text filename = sh39_library_join(output, d_buffer_text(label)); d_buffer_destroy(label);
        if ready && raw.ok { status written = sh39_release_file_write_new(filename, raw.data, raw.length); ready = written.ok; } else { ready = false; } d_buffer_destroy(raw);
        bool case_complete = ready && sh39_release_zip_test_synthetic(filename, row);
        d_put(report, "{\"name\":"); sh39_host_json(report, sh39_library_field(row, "name")); d_put(report, ",\"status\":"); sh39_put_status(report, case_complete); d_put_byte(report, 125);
        count = count + 1; if case_complete { passed = passed + 1; } if count > 38 { state.failed = true; break; }
    }
    usize index = 0; usize members = 0;
    while index < 3 {
        text name = "local-verification.zip"; if index == 1 { name = "post-publication-validation.zip"; } else if index == 2 { name = "publication-verification.zip"; }
        bool retained_complete = admitted && sh39_release_zip_test_retained(root, text.concat("@repository/.github/release-evidence/v1.0.1/", name), sh39_library_raw(d_buffer_text(retained), "rows"), members);
        d_put(report, ",{\"name\":"); sh39_host_json(report, name); d_put(report, ",\"status\":"); sh39_put_status(report, retained_complete); d_put_byte(report, 125);
        count = count + 1; if retained_complete { passed = passed + 1; } index = index + 1;
    }
    DBuffer final_hashes = d_buffer_create(257); bool immutable = sh39_release_zip_test_sources(root, final_hashes) && d_buffer_text(final_hashes) == d_buffer_text(initial) &&
        sh39_library_hash(inventory_path, "1e54513ade8281d0396afea9d396f65e6830a78ecd1092e72766ef82d1746be3") && sh39_library_hash(retained_path, "5e0a401e1a994ff5ffd9fb55197b928c84d9687a051b4d8feb93646188a8bb7f");
    d_buffer_destroy(initial); d_buffer_destroy(final_hashes);
    bool complete = admitted && !state.failed && count == 41 && passed == 41 && members == 53 && immutable && report.ok;
    d_put(report, "],\"required\":41,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"retained_members_verified\":"); d_put_usize(report, members);
    d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool report_written = sh39_library_write(sh39_library_join(output, "report.json"), report); io.print(d_buffer_text(report)); if complete && report_written { return 0; } return 1;
}
