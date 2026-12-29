import system.memory;
import system.path;
import system.text;

unsafe void sh39_files_sequence(ref DBuffer bytes, usize count, usize modulus) {
    usize index = 0; while index < count { d_put_byte(bytes, cast(u8, index % modulus)); index = index + 1; }
}

unsafe void sh39_files_original(ref DBuffer bytes) { d_put(bytes, "pre-existing destination"); d_put_byte(bytes, 0); d_put_byte(bytes, 255); }

unsafe bool sh39_files_prepare(ref Sh39FilesHost host, text directory, text name) {
    if !sh39_files_mkdir(host, directory) { return false; }
    DBuffer source = d_buffer_create(1048594); ptr byte source_owner = reinterpret(ptr byte, &source); scope d_buffer_destroy_owner(source_owner);
    text source_name = "source.bin";
    if name == "copy-unicode-binary" {
        source_name = "source 世界🙂.bin"; sh39_files_sequence(source, 1048576, 256); d_put_byte(source, 0); d_put_byte(source, 255); d_put(source, "binary-tail-end");
    } else { sh39_files_sequence(source, 64, 256); }
    if !sh39_files_write(host, sh39_files_join(directory, source_name), source) { return false; }
    DBuffer extra = d_buffer_create(128); ptr byte extra_owner = reinterpret(ptr byte, &extra); scope d_buffer_destroy_owner(extra_owner);
    if name == "copy-empty" && !sh39_files_write(host, sh39_files_join(directory, "empty.bin"), extra) { return false; }
    if name == "copy-overwrite" || name == "copy-collision" || name == "copy-limit-preserves" {
        sh39_files_original(extra); if !sh39_files_write(host, sh39_files_join(directory, "existing.bin"), extra) { return false; }
    }
    if (name == "temporary-denied" || name == "copy-denied-destination") && !sh39_files_mkdir(host, sh39_files_join(directory, "blocked")) { return false; }
    if name == "copy-alias" && !sh39_files_link(host, sh39_files_join(directory, "source.bin"), sh39_files_join(directory, "alias.bin")) { return false; }
    return true;
}

unsafe usize sh39_files_expected_file(text name, text relative, ref DBuffer wanted) {
    if name == "copy-unicode-binary" {
        if relative != "source 世界🙂.bin" && relative != "copied 世界🙂.bin" { return 0; }
        sh39_files_sequence(wanted, 1048576, 256); d_put_byte(wanted, 0); d_put_byte(wanted, 255); d_put(wanted, "binary-tail-end"); return 1;
    }
    if relative == "source.bin" || (relative == "alias.bin" && name == "copy-alias") ||
        (relative == "copied.bin" && (name == "copy-limit" || name == "copy-repeated-cleanup")) ||
        (relative == "existing.bin" && name == "copy-overwrite") { sh39_files_sequence(wanted, 64, 256); return 1; }
    if relative == "existing.bin" && (name == "copy-collision" || name == "copy-limit-preserves") { sh39_files_original(wanted); return 1; }
    if (relative == "empty.bin" || relative == "copied.bin") && name == "copy-empty" { return 1; }
    if relative == "selected.txt" && name == "temporary-roundtrip" { return 2; }
    if relative == "handles.txt" && (name == "temporary-repeated-cleanup" || name == "copy-repeated-cleanup") { return 3; }
    return 0;
}

usize sh39_files_expected_file_count(text name) {
    if name == "copy-empty" || name == "copy-repeated-cleanup" { return 3; }
    if name == "copy-unicode-binary" || name == "copy-limit" || name == "copy-overwrite" ||
        name == "copy-collision" || name == "copy-limit-preserves" || name == "copy-alias" ||
        name == "temporary-roundtrip" || name == "temporary-repeated-cleanup" { return 2; }
    return 1;
}

unsafe bool sh39_files_find_name(ref Sh39FilesHost host, ptr byte data, ref DBuffer result) {
    usize units = 0;
    while units < 260 && (*reinterpret(ptr u16, data + 44 + units * 2)) != 0 { units = units + 1; }
    if units == 0 || units == 260 { return false; }
    usize count = sh39_files_os(host, 18, 65001, 128, sh39_files_word(data + 44), units, sh39_files_word(result.data), result.capacity, 0, 0);
    if count == 0 || count > result.capacity { return false; } result.length = count; return true;
}

unsafe bool sh39_files_selected(ref Sh39FilesHost host, text directory, ref DBuffer observed) {
    usize start = 0; usize cursor = 0;
    while cursor < observed.length { u8 value = cast(u8, *(observed.data + cursor)); if value == 47 || value == 92 { start = cursor + 1; } cursor = cursor + 1; }
    bool okay = start > 0 && starts_with_ascii(d_buffer_text(observed), start, ".openc-temp-");
    DBuffer parent = d_buffer_create(start + 1); if start > 0 { d_put_raw(parent, observed.data, start - 1); }
    okay = okay && parent.ok && sh39_files_same_path(host, directory, d_buffer_text(parent));
    usize index = start + 12;
    while okay && index < observed.length {
        u8 value = cast(u8, *(observed.data + index));
        if !((value >= 48 && value <= 57) || value == 45 || value == 46 || value == 116 || value == 109 || value == 112) { okay = false; }
        index = index + 1;
    }
    if okay {
        okay = sh39_files_attributes(host, d_buffer_text(observed)) == 4294967295;
        usize error = sh39_files_os(host, 12, 0, 0, 0, 0, 0, 0, 0, 0); okay = okay && (error == 2 || error == 3);
    }
    d_buffer_destroy(parent); return okay;
}

unsafe bool sh39_files_handles(ref DBuffer observed, ref usize before, ref usize after) {
    usize index = 0; usize value = 0; bool separator = false; bool digits = false;
    while index < observed.length {
        u8 character = cast(u8, *(observed.data + index));
        if character == 47 && !separator && digits { before = value; value = 0; separator = true; digits = false; }
        else {
            if character < 48 || character > 57 || value > 1000000 { return false; }
            value = value * 10 + cast(usize, character - 48); digits = true;
        }
        index = index + 1;
    }
    after = value; return separator && digits && before > 0 && after > 0 && after <= before + 2;
}

unsafe bool sh39_files_check_one(ref Sh39FilesHost host, text root, text relative, text case_name, ref DBuffer evidence, ref usize count, ref usize residue) {
    if count != 0 { d_put(evidence, ","); } count = count + 1;
    sh39_files_json(evidence, relative); d_put(evidence, ":{\"bytes\":");
    DBuffer observed = sh39_files_read(host, sh39_files_join(root, relative), 4194304);
    DBuffer wanted = d_buffer_create(1048594); usize kind = sh39_files_expected_file(case_name, relative, wanted);
    bool okay = observed.ok && wanted.ok && kind != 0;
    if kind == 1 { okay = okay && sh39_files_same(observed, wanted); }
    if kind == 2 { okay = okay && sh39_files_selected(host, root, observed); }
    usize before = 0; usize after = 0;
    if kind == 3 { okay = okay && sh39_files_handles(observed, before, after); }
    usize start = 0; usize cursor = 0;
    while cursor < text.byte_length(relative) { if byte_at_or_zero(relative, cursor) == 47 { start = cursor + 1; } cursor = cursor + 1; }
    if starts_with_ascii(relative, start, ".openc-temp-") || starts_with_ascii(relative, start, ".openc-copy-") { residue = residue + 1; okay = false; }
    DBuffer digest = d_buffer_create(65); if observed.ok { winmd_sha256_hex(observed.data, observed.length, digest); }
    d_put_usize(evidence, observed.length); d_put(evidence, ",\"sha256\":"); sh39_files_json(evidence, d_buffer_text(digest));
    d_put(evidence, ",\"content_matches\":"); sh39_files_bool(evidence, okay);
    if kind == 2 { d_put(evidence, ",\"selected_temporary\":"); sh39_files_json(evidence, d_buffer_text(observed)); }
    if kind == 3 {
        d_put(evidence, ",\"handles\":{\"before\":"); d_put_usize(evidence, before); d_put(evidence, ",\"after\":"); d_put_usize(evidence, after);
        d_put(evidence, ",\"maximum_growth\":2,\"iterations\":128}");
    }
    d_put(evidence, "}"); d_buffer_destroy(digest); d_buffer_destroy(wanted); d_buffer_destroy(observed); return okay;
}

unsafe bool sh39_files_check_tree(ref Sh39FilesHost host, text root, text relative, text case_name, ref DBuffer evidence, usize depth, ref usize count, ref usize residue) {
    if depth > 64 || count > 1024 { return false; }
    text directory = root; if relative != "" { directory = sh39_files_join(root, relative); }
    ptr byte pattern = sh28_platform_utf16(sh39_files_join(directory, "*")); ptr byte data = memory.alloc(592);
    if pattern == null || data == null { memory.free(pattern); memory.free(data); return false; }
    usize handle = sh39_files_os(host, 2, sh39_files_word(pattern), sh39_files_word(data), 0, 0, 0, 0, 0, 0); memory.free(pattern);
    if handle == ~cast(usize, 0) || handle == 0 { memory.free(data); return false; }
    bool okay = true; bool finished = false;
    while !finished {
        DBuffer name = d_buffer_create(4096);
        bool decoded = sh39_files_find_name(host, data, name);
        if !decoded { okay = false; finished = true; }
        else if d_buffer_text(name) != "." && d_buffer_text(name) != ".." {
            DBuffer child = d_buffer_create(text.byte_length(relative) + name.length + 2);
            if relative != "" { d_put(child, relative); d_put(child, "/"); } d_put(child, d_buffer_text(name));
            usize attributes = sh39_files_u32(data); bool checked = false;
            if (attributes & 1024) == 0 && child.ok {
                if (attributes & 16) != 0 { checked = sh39_files_check_tree(host, root, d_buffer_text(child), case_name, evidence, depth + 1, count, residue); }
                else { checked = sh39_files_check_one(host, root, d_buffer_text(child), case_name, evidence, count, residue); }
            }
            okay = checked && okay; d_buffer_destroy(child);
        }
        d_buffer_destroy(name);
        if !finished && sh39_files_os(host, 3, handle, sh39_files_word(data), 0, 0, 0, 0, 0, 0) == 0 {
            usize error = sh39_files_os(host, 12, 0, 0, 0, 0, 0, 0, 0, 0); okay = error == 18 && okay; finished = true;
        }
    }
    sh39_files_os(host, 4, handle, 0, 0, 0, 0, 0, 0, 0); memory.free(data); return okay;
}

unsafe bool sh39_files_independent(ref Sh39FilesHost host, text fixture, text name, ref DBuffer report) {
    d_put(report, "{\"files\":{"); usize count = 0; usize residue = 0;
    bool okay = sh39_files_check_tree(host, fixture, "", name, report, 0, count, residue);
    bool missing_absent = sh39_files_attributes(host, sh39_files_join(fixture, "missing")) == 4294967295;
    usize missing_error = sh39_files_os(host, 12, 0, 0, 0, 0, 0, 0, 0, 0); missing_absent = missing_absent && (missing_error == 2 || missing_error == 3);
    bool identity = true; if name == "copy-alias" { identity = sh39_files_same_identity(host, sh39_files_join(fixture, "source.bin"), sh39_files_join(fixture, "alias.bin")); }
    okay = okay && count == sh39_files_expected_file_count(name) && residue == 0 && missing_absent && identity;
    d_put(report, "},\"file_count\":"); d_put_usize(report, count); d_put(report, ",\"expected_file_count\":"); d_put_usize(report, sh39_files_expected_file_count(name));
    d_put(report, ",\"temporary_residue_count\":"); d_put_usize(report, residue);
    d_put(report, ",\"missing_parent_absent\":"); sh39_files_bool(report, missing_absent);
    d_put(report, ",\"hard_link_identity_preserved\":"); sh39_files_bool(report, identity);
    d_put(report, ",\"status\":"); sh39_files_status(report, okay); d_put(report, "}"); return okay && report.ok;
}
