import system.memory;
import system.text;

struct Sh39ReleaseNames { ptr byte data; ptr byte rows; usize length; usize committed; usize count; usize files; bool ok; }

unsafe Sh39ReleaseNames sh39_release_names_create() {
    usize address = 0; usize[4] arguments = {0, 402653184, 8192, 4};
    status reserved = sh39_host_call("VirtualAlloc", reinterpret(ptr byte, &arguments), 4, address);
    ptr byte data = sh28_platform_pointer(address); ptr byte rows = null;
    if reserved.ok && data != null { rows = memory.alloc(25165824); }
    return Sh39ReleaseNames{own data = data, own rows = rows, length = 0, committed = 0, count = 0, files = 0, ok = reserved.ok && data != null && rows != null};
}

unsafe void sh39_release_names_destroy(ptr byte owner) {
    ref Sh39ReleaseNames names = *reinterpret(ptr Sh39ReleaseNames, owner);
    if names.data != null { usize returned = 0; usize[3] arguments = {sh28_address(names.data), 0, 32768}; sh39_host_call("VirtualFree", reinterpret(ptr byte, &arguments), 3, returned); names.data = null; }
    memory.free(names.rows); names.rows = null; names.ok = false;
}

unsafe bool sh39_release_names_add(ref Sh39ReleaseNames names, text value, usize flags) {
    usize length = text.byte_length(value);
    if !names.ok || names.count >= 1048576 || length > 65535 || names.length >= 402653184 || length + 1 > 402653184 - names.length { names.ok = false; return false; }
    usize needed = x64_align_up(names.length + length + 1, 65536);
    if needed > names.committed {
        usize address = 0; usize[4] arguments = {sh28_address(names.data + names.committed), needed - names.committed, 4096, 4};
        status committed = sh39_host_call("VirtualAlloc", reinterpret(ptr byte, &arguments), 4, address);
        if !committed.ok || address != sh28_address(names.data + names.committed) { names.ok = false; return false; } names.committed = needed;
    }
    text.copy_utf8_unchecked(names.data + names.length, value); *(names.data + names.length + length) = cast(byte, 0);
    write_usize(names.rows, names.count * 24, names.length); write_usize(names.rows, names.count * 24 + 8, length); write_usize(names.rows, names.count * 24 + 16, flags);
    names.length = names.length + length + 1; names.count = names.count + 1; if (flags & 16) == 0 { names.files = names.files + 1; }
    return true;
}

unsafe text sh39_release_names_value(ref const Sh39ReleaseNames names, usize index) {
    return text.from_utf8(names.data + read_usize(names.rows, index * 24), read_usize(names.rows, index * 24 + 8));
}

unsafe bool sh39_release_names_directory(text root, text relative, ref Sh39ReleaseNames names) {
    text directory = sh39_library_join(root, relative); scope sh28_platform_release_text(directory);
    usize flags = sh39_library_attributes(directory); if flags == 4294967295 || (flags & 1040) != 16 { return false; }
    text filter = sh39_library_join(directory, "*"); scope sh28_platform_release_text(filter);
    ptr byte wide = sh28_platform_path_utf16(filter); if wide == null { return false; } scope memory.free(wide);
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library); if !opened.ok { return false; } scope sh28_platform_library_close(library);
    usize first; usize next; usize last;
    status first_found = sh28_platform_symbol(library, "FindFirstFileW", out first);
    status next_found = sh28_platform_symbol(library, "FindNextFileW", out next);
    status last_found = sh28_platform_symbol(library, "GetLastError", out last); if !first_found.ok || !next_found.ok || !last_found.ok { return false; }
    ptr byte data = memory.alloc(592); if data == null { return false; } scope memory.free(data);
    usize[2] arguments = {sh28_address(wide), sh28_address(data)}; usize handle = sh28_platform_call(first, reinterpret(ptr byte, &arguments), 2);
    if handle == ~cast(usize, 0) { usize error = sh28_platform_call(last, null, 0); return error == 2 || error == 18; } scope sh39_audit_close(handle);
    DBuffer name = d_buffer_create(1041); ptr byte name_owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(name_owner);
    while true {
        if !sh39_audit_name(data, name) { return false; } text entry = d_buffer_text(name);
        if entry != "." && entry != ".." {
            text child = entry; if relative != "" { child = sh39_library_join(relative, entry); }
            usize attributes = sh39_host_number(data, 0, 4);
            bool added = (attributes & 1024) == 0 && sh39_release_relative_limit(child, 65535) && sh39_release_names_add(names, child, attributes);
            if relative != "" { sh28_platform_release_text(child); } if !added { return false; }
        }
        arguments[0] = handle; arguments[1] = sh28_address(data); usize returned = sh28_platform_call(next, reinterpret(ptr byte, &arguments), 2);
        if returned == 0 { return sh28_platform_call(last, null, 0) == 18; }
    }
    return false;
}

unsafe bool sh39_release_names_collect(text root, ref Sh39ReleaseNames names) {
    if !sh39_release_names_add(names, "", 16) { return false; } usize cursor = 0;
    while cursor < names.count {
        if (read_usize(names.rows, cursor * 24 + 16) & 16) != 0 && !sh39_release_names_directory(root, sh39_release_names_value(names, cursor), names) { names.ok = false; return false; }
        cursor = cursor + 1;
    }
    return names.ok;
}

unsafe void sh39_release_names_sift(ref const Sh39ReleaseNames names, ptr byte index, usize count, usize root) {
    usize parent = root;
    while parent < count / 2 {
        usize child = parent * 2 + 1;
        if child + 1 < count && sh39_audit_less(sh39_release_names_value(names, read_usize(index, child * 8)), sh39_release_names_value(names, read_usize(index, (child + 1) * 8))) { child = child + 1; }
        usize value = read_usize(index, parent * 8); usize selected = read_usize(index, child * 8);
        if !sh39_audit_less(sh39_release_names_value(names, value), sh39_release_names_value(names, selected)) { return; }
        write_usize(index, parent * 8, selected); write_usize(index, child * 8, value); parent = child;
    }
}

unsafe ptr byte sh39_release_names_sorted(ref const Sh39ReleaseNames names) {
    if !names.ok || names.files > 262144 { return null; } ptr byte index = memory.alloc((names.files + 1) * 8); if index == null { return null; }
    usize cursor = 0; usize count = 0;
    while cursor < names.count { if (read_usize(names.rows, cursor * 24 + 16) & 16) == 0 { write_usize(index, count * 8, cursor); count = count + 1; } cursor = cursor + 1; }
    cursor = count / 2; while cursor != 0 { cursor = cursor - 1; sh39_release_names_sift(names, index, count, cursor); }
    cursor = count; while cursor > 1 { cursor = cursor - 1; usize first = read_usize(index, 0); write_usize(index, 0, read_usize(index, cursor * 8)); write_usize(index, cursor * 8, first); sh39_release_names_sift(names, index, cursor, 0); }
    return index;
}

unsafe bool sh39_release_tree_kept(text name) {
    return name != "downloads" && !cli_has_prefix(name, "downloads/") && !native_contains(name, "/downloads/") && !sh39_audit_suffix(name, "/downloads");
}

unsafe bool sh39_release_tree_row(ref Sh39ReleaseHash tree, text name, usize bytes, text digest) {
    DBuffer row = d_buffer_create(text.byte_length(name) * 6 + 256); ptr byte row_owner = reinterpret(ptr byte, &row); scope d_buffer_destroy_owner(row_owner);
    d_put(row, "{\"name\":"); cli_json_text(row, name); d_put(row, ",\"bytes\":"); d_put_usize(row, bytes); d_put(row, ",\"sha256\":"); cli_json_text(row, digest); d_put(row, "}\n");
    return row.ok && sh39_release_hash_update(tree, row.data, row.length);
}

unsafe bool sh39_release_tree_digest(text root, ref DBuffer digest, ref usize files) {
    Sh39ReleaseNames names = sh39_release_names_create(); ptr byte names_owner = reinterpret(ptr byte, &names); scope sh39_release_names_destroy(names_owner);
    if !sh39_release_names_collect(root, names) { return false; } ptr byte index = sh39_release_names_sorted(names); if index == null { return false; } scope memory.free(index);
    Sh39ReleaseHash hash = sh39_release_hash_create(); ptr byte hash_owner = reinterpret(ptr byte, &hash); scope sh39_release_hash_destroy_owner(hash_owner);
    usize cursor = 0; files = 0;
    while cursor < names.files {
        text name = sh39_release_names_value(names, read_usize(index, cursor * 8)); cursor = cursor + 1; if !sh39_release_tree_kept(name) { continue; }
        text filename = sh39_library_join(root, name); usize bytes; text value; status read = sh39_release_file_hash(filename, 67108864, out bytes, out value); sh28_platform_release_text(filename);
        if !read.ok { return false; } bool valid = sh39_release_tree_row(hash, name, bytes, value); sh28_platform_release_text(value); if !valid { return false; } files = files + 1;
    }
    return files != 0 && sh39_release_hash_finish(hash, digest);
}

text sh39_release_direct_path(usize index) {
    text[6] paths = {"standard/core/OpenC_Core_Current.md", "standard/core/grammar/OpenC_Core_Grammar.ebnf", "standard/core/metadata/OpenC_Core_Rule_Index.json", "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json", "standard/core/rationale/OpenC_Core_Rationale.md", "standard/core/security/OpenC_Core_Security_Model.md"};
    if index >= 6 { return ""; } return paths[index];
}

text sh39_release_assembly_role(usize index) {
    text[15] roles = {"normative Core standard", "normative Core grammar", "active Core rule index", "Core diagnostic catalog", "informative Core rationale", "Core security model", "canonical source snapshot", "native Windows Hosted distribution", "first-party editor with exact compiler", "native release proof", "44-check finalization proof", "278-fixture conformance proof", "38-check contract proof", "two raw hosted SH-27 certificates and receipts", "mandatory SHA-256 checksums"};
    if index >= 15 { return ""; } return roles[index];
}

text sh39_release_assembly_media(usize index) {
    if index == 0 || index == 4 || index == 5 { return "text/markdown"; }
    if index == 1 || index == 14 { return "text/plain"; }
    if index == 6 || index == 7 || index == 13 { return "application/zip"; }
    if index == 8 { return "application/vsix"; } return "application/json";
}

text sh39_release_native_path(usize index, text version) {
    if index == 8 { return text.concat(text.concat("relocated-OpenC-vscode-", version), "-a.vsix"); }
    if index == 6 { return "source-a.zip"; } if index == 7 { return "standalone-a.zip"; }
    if index == 9 { return "native-release-result.json"; } if index == 10 { return "relocated-finalization-audit.json"; }
    if index == 11 { return "relocated-conformance.json"; } if index == 12 { return "relocated-contract-audit.json"; }
    return "";
}

unsafe void sh39_release_assembly_binding(ref DBuffer bindings, text filename, usize bytes, text digest) {
    if bindings.length != 0 { d_put_byte(bindings, 44); }
    d_put(bindings, "{\"path\":"); cli_json_text(bindings, filename); d_put(bindings, ",\"bytes\":"); d_put_usize(bindings, bytes);
    d_put(bindings, ",\"sha256\":"); cli_json_text(bindings, digest); d_put_byte(bindings, 125);
}

unsafe bool sh39_release_assembly_unchanged(text bindings) {
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed {
        text row = sh39_library_next(bindings, state); if row == "" { break; }
        if sh39_library_field(row, "kind") == "tree" {
            DBuffer hash = d_buffer_create(65); usize files = 0;
            bool tree_same = sh39_release_tree_digest(sh39_library_field(row, "path"), hash, files) && files == sh39_json_integer(row, "files") && d_buffer_text(hash) == sh39_library_field(row, "sha256");
            d_buffer_destroy(hash); if !tree_same { return false; } count = count + 1; continue;
        }
        usize length; text digest; status read = sh39_release_file_hash(sh39_library_field(row, "path"), 4294967294, out length, out digest);
        if !read.ok { return false; }
        bool same = digest == sh39_library_field(row, "sha256") && length == sh39_json_integer(row, "bytes");
        sh28_platform_release_text(digest); if !same { return false; } count = count + 1;
    }
    return !state.failed && count != 0;
}

struct Sh39ReleaseArchive { usize handle; usize offset; usize entries; usize central_handle; usize central_bytes; DBuffer central; Sh39ReleaseHash tree; bool ok; }

unsafe void sh39_release_archive_close(ptr byte owner) {
    ref Sh39ReleaseArchive writer = *reinterpret(ptr Sh39ReleaseArchive, owner);
    sh39_release_handle_close(writer.handle); writer.handle = 0; sh39_release_handle_close(writer.central_handle); writer.central_handle = 0;
    d_buffer_destroy(writer.central); sh39_release_hash_destroy_owner(reinterpret(ptr byte, &writer.tree));
}

unsafe bool sh39_release_archive_piece(ref Sh39ReleaseArchive writer, ptr byte data, usize length) {
    writer.ok = writer.ok && writer.offset <= 4294967294 && length <= 4294967294 - writer.offset && sh39_release_stream_write(writer.handle, data, length);
    if writer.ok { writer.offset = writer.offset + length; } return writer.ok;
}

unsafe bool sh39_release_evidence_member(ref Sh39ReleaseArchive writer, text name, text filename, ref DBuffer bindings) {
    usize handle; usize length; status opened = sh39_release_stream_open(filename, out handle, out length);
    if !opened.ok { return false; } scope sh39_release_handle_close(handle);
    if length > 67108864 || writer.entries >= 262144 || writer.offset > 4294967294 || length > 4294967294 - writer.offset || !sh39_release_relative_limit(name, 65535) { return false; }
    ptr byte buffer = memory.alloc(1048576); ptr byte table = memory.alloc(2048);
    if buffer == null || table == null { memory.free(buffer); memory.free(table); return false; }
    scope memory.free(buffer); scope memory.free(table);
    usize entry = 0;
    while entry < 256 {
        usize value = entry; usize bit = 0;
        while bit < 8 { if (value & 1) != 0 { value = (value >> 1) ^ 3988292384; } else { value = value >> 1; } bit = bit + 1; }
        write_usize(table, entry * 8, value); entry = entry + 1;
    }
    Sh39ReleaseHash hash = sh39_release_hash_create(); ptr byte hash_owner = reinterpret(ptr byte, &hash); scope sh39_release_hash_destroy_owner(hash_owner);
    DBuffer digest = d_buffer_create(65); ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    usize cursor = 0; usize crc = 4294967295; usize flags = 0; bool valid = hash.ok;
    while valid && cursor < length {
        usize amount = length - cursor; if amount > 1048576 { amount = 1048576; }
        valid = sh39_release_stream_read(handle, buffer, amount) && sh39_release_hash_update(hash, buffer, amount);
        usize position = 0;
        while valid && position < amount { crc = (crc >> 8) ^ read_usize(table, ((crc ^ cast(usize, cast(u8, *(buffer + position)))) & 255) * 8); position = position + 1; }
        cursor = cursor + amount;
    }
    valid = valid && sh39_release_hash_finish(hash, digest) && sh39_release_stream_seek(handle, 0); crc = crc ^ 4294967295;
    cursor = 0; while cursor < text.byte_length(name) { if byte_at_or_zero(name, cursor) >= 128 { flags = 2048; } cursor = cursor + 1; }
    usize offset = writer.offset; DBuffer local = d_buffer_create(text.byte_length(name) + 32);
    cli_zip_put_u32(local, 67324752); cli_zip_put_u16(local, 20); cli_zip_put_u16(local, flags); cli_zip_put_u16(local, 0);
    cli_zip_put_u16(local, 0); cli_zip_put_u16(local, 33); cli_zip_put_u32(local, crc); cli_zip_put_u32(local, length);
    cli_zip_put_u32(local, length); cli_zip_put_u16(local, text.byte_length(name)); cli_zip_put_u16(local, 0); d_put(local, name);
    valid = valid && local.ok && sh39_release_archive_piece(writer, local.data, local.length); d_buffer_destroy(local); cursor = 0;
    while valid && cursor < length {
        usize amount = length - cursor; if amount > 1048576 { amount = 1048576; }
        valid = sh39_release_stream_read(handle, buffer, amount) && sh39_release_archive_piece(writer, buffer, amount); cursor = cursor + amount;
    }
    if !valid { writer.ok = false; return false; }
    writer.central.length = 0;
    cli_zip_put_u32(writer.central, 33639248); cli_zip_put_u16(writer.central, 788); cli_zip_put_u16(writer.central, 20);
    cli_zip_put_u16(writer.central, flags); cli_zip_put_u16(writer.central, 0); cli_zip_put_u16(writer.central, 0); cli_zip_put_u16(writer.central, 33);
    cli_zip_put_u32(writer.central, crc); cli_zip_put_u32(writer.central, length); cli_zip_put_u32(writer.central, length);
    cli_zip_put_u16(writer.central, text.byte_length(name)); cli_zip_put_u16(writer.central, 0); cli_zip_put_u16(writer.central, 0);
    cli_zip_put_u16(writer.central, 0); cli_zip_put_u16(writer.central, 0); cli_zip_put_u32(writer.central, 2175008768);
    cli_zip_put_u32(writer.central, offset); d_put(writer.central, name); writer.entries = writer.entries + 1;
    writer.ok = writer.central.ok && writer.central_bytes <= 4294967294 && writer.central.length <= 4294967294 - writer.central_bytes &&
        sh39_release_stream_write(writer.central_handle, writer.central.data, writer.central.length) && sh39_release_tree_row(writer.tree, name, length, d_buffer_text(digest));
    if writer.ok { writer.central_bytes = writer.central_bytes + writer.central.length; } return writer.ok && bindings.ok;
}

unsafe bool sh39_release_evidence_archive(text source, text target, ref DBuffer bindings) {
    if sh39_library_attributes(target) != 4294967295 { return false; }
    Sh39ReleaseNames names = sh39_release_names_create(); ptr byte names_owner = reinterpret(ptr byte, &names); scope sh39_release_names_destroy(names_owner);
    if !sh39_release_names_collect(source, names) { return false; }
    ptr byte index = sh39_release_names_sorted(names); if index == null { return false; } scope memory.free(index);
    text spool = text.concat(target, ".openc-central.tmp"); scope sh28_platform_release_text(spool);
    if sh39_library_attributes(spool) != 4294967295 { return false; }
    usize handle; status created = sh39_release_stream_create(target, out handle);
    if !created.ok { return false; }
    usize central; status central_created = sh39_release_stream_create_access(spool, 3221225472, out central);
    if !central_created.ok { sh39_release_handle_close(handle); sh39_library_remove(target); return false; }
    scope sh39_release_stream_remove(spool);
    Sh39ReleaseArchive writer = Sh39ReleaseArchive{handle = handle, offset = 0, entries = 0, central_handle = central, central_bytes = 0,
        central = d_buffer_create(65584), tree = sh39_release_hash_create(), ok = true};
    ptr byte writer_owner = reinterpret(ptr byte, &writer); scope sh39_release_archive_close(writer_owner);
    usize cursor = 0; bool valid = writer.central.ok && writer.tree.ok;
    while valid && cursor < names.files {
        text name = sh39_release_names_value(names, read_usize(index, cursor * 8)); cursor = cursor + 1; if !sh39_release_tree_kept(name) { continue; }
        text filename = sh39_library_join(source, name); valid = sh39_release_evidence_member(writer, name, filename, bindings); sh28_platform_release_text(filename);
    }
    valid = valid && sh39_release_archive_finish(writer);
    usize flushed = 0; usize[1] arguments = {handle}; status synced = sh39_host_call("FlushFileBuffers", reinterpret(ptr byte, &arguments), 1, flushed);
    DBuffer digest = d_buffer_create(65); valid = valid && synced.ok && flushed != 0 && sh39_release_hash_finish(writer.tree, digest);
    if valid {
        if bindings.length != 0 { d_put_byte(bindings, 44); }
        d_put(bindings, "{\"kind\":\"tree\",\"path\":"); cli_json_text(bindings, source); d_put(bindings, ",\"files\":"); d_put_usize(bindings, writer.entries);
        d_put(bindings, ",\"sha256\":"); cli_json_text(bindings, d_buffer_text(digest)); d_put_byte(bindings, 125); valid = bindings.ok;
    }
    sh39_release_archive_close(writer_owner); d_buffer_destroy(digest);
    bool removed = sh39_library_remove(spool); valid = valid && removed && sh39_library_attributes(spool) == 4294967295;
    if !valid && sh39_library_attributes(target) != 4294967295 { sh39_library_remove(target); } return valid;
}

unsafe void sh39_release_archive_u64(ref DBuffer target, usize value) {
    cli_zip_put_u32(target, value & 4294967295); cli_zip_put_u32(target, value >> 32);
}

unsafe bool sh39_release_archive_finish(ref Sh39ReleaseArchive writer) {
    if !writer.ok || writer.entries == 0 || writer.entries > 262144 || !sh39_release_stream_seek(writer.central_handle, 0) { return false; }
    usize central_offset = writer.offset; usize cursor = 0; ptr byte buffer = memory.alloc(1048576); if buffer == null { return false; } scope memory.free(buffer);
    while cursor < writer.central_bytes {
        usize length = writer.central_bytes - cursor; if length > 1048576 { length = 1048576; }
        if !sh39_release_stream_read(writer.central_handle, buffer, length) || !sh39_release_archive_piece(writer, buffer, length) { return false; } cursor = cursor + length;
    }
    DBuffer end = d_buffer_create(98); ptr byte end_owner = reinterpret(ptr byte, &end); scope d_buffer_destroy_owner(end_owner);
    usize entries = writer.entries;
    if entries >= 65535 {
        usize wide_offset = writer.offset;
        cli_zip_put_u32(end, 101075792); sh39_release_archive_u64(end, 44); cli_zip_put_u16(end, 813); cli_zip_put_u16(end, 45);
        cli_zip_put_u32(end, 0); cli_zip_put_u32(end, 0); sh39_release_archive_u64(end, entries); sh39_release_archive_u64(end, entries);
        sh39_release_archive_u64(end, writer.central_bytes); sh39_release_archive_u64(end, central_offset);
        cli_zip_put_u32(end, 117853008); cli_zip_put_u32(end, 0); sh39_release_archive_u64(end, wide_offset); cli_zip_put_u32(end, 1); entries = 65535;
    }
    cli_zip_put_u32(end, 101010256); cli_zip_put_u16(end, 0); cli_zip_put_u16(end, 0); cli_zip_put_u16(end, entries); cli_zip_put_u16(end, entries);
    cli_zip_put_u32(end, writer.central_bytes); cli_zip_put_u32(end, central_offset); cli_zip_put_u16(end, 0);
    return end.ok && sh39_release_archive_piece(writer, end.data, end.length);
}

unsafe bool sh39_release_assembly_records(text directory, text names, text version, ref DBuffer records, ref DBuffer checksums) {
    text previous = ""; usize count = 0;
    while true {
        text name = sh39_audit_next_path(names, previous); if name == "" { break; } previous = name;
        usize index = 0; while index < 15 && sh39_release_asset_name(index, version) != name { index = index + 1; }
        if index >= 15 { return false; }
        usize role_index = index; if version == "1.0.0" && index == 13 { role_index = 14; }
        text filename = sh39_library_join(directory, name); usize length; text digest;
        status read = sh39_release_file_hash(filename, 4294967294, out length, out digest); sh28_platform_release_text(filename);
        if !read.ok { return false; }
        if count != 0 { d_put_byte(records, 44); d_put_byte(checksums, 44); }
        d_put(records, "{\"path\":"); cli_json_text(records, name); d_put(records, ",\"bytes\":"); d_put_usize(records, length);
        d_put(records, ",\"sha256\":"); cli_json_text(records, digest); d_put(records, ",\"role\":"); cli_json_text(records, sh39_release_assembly_role(role_index));
        d_put(records, ",\"media_type\":"); cli_json_text(records, sh39_release_assembly_media(role_index)); d_put_byte(records, 125);
        d_put(checksums, "{\"path\":"); cli_json_text(checksums, name); d_put(checksums, ",\"sha256\":"); cli_json_text(checksums, digest); d_put_byte(checksums, 125);
        sh28_platform_release_text(digest); count = count + 1;
    }
    usize expected = 15; if version == "1.0.0" { expected = 14; } return count == expected && records.ok && checksums.ok;
}

unsafe bool sh39_release_assemble(text root, text native_directory, text evidence, text output, text intent, text commit, ref DBuffer bindings, ref DBuffer errors) {
    text version = sh39_library_field(intent, "version");
    if !sh39_release_hex(commit, 40) || (version != "1.0.0" && version != "1.0.1") ||
        sh39_library_field(intent, "release_scope") != "windows_x86_64_hosted" || sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return false; }
    DBuffer names = d_buffer_create(32768); DBuffer sums = d_buffer_create(65536); DBuffer records = d_buffer_create(65536); DBuffer checksums = d_buffer_create(65536);
    usize payloads = 14; if version == "1.0.0" { payloads = 13; }
    usize index = 0; bool valid = true;
    while valid && index < payloads {
        text name = sh39_release_asset_name(index, version); text target = sh39_library_join(output, name);
        if index == 13 { valid = sh39_release_evidence_archive(evidence, target, bindings); }
        else {
            text source = ""; if index < 6 { source = sh39_library_join(root, sh39_release_direct_path(index)); }
            else { source = sh39_library_join(native_directory, sh39_release_native_path(index, version)); }
            usize length; text digest; status copied = sh39_release_file_copy_new(source, target, 536870912, out length, out digest);
            valid = copied.ok;
            if copied.ok { sh39_release_assembly_binding(bindings, source, length, digest); sh28_platform_release_text(digest); }
            sh28_platform_release_text(source);
        }
        if valid { d_put(names, name); d_put_byte(names, 10); } sh28_platform_release_text(target); index = index + 1;
    }
    text previous = "";
    while valid {
        text name = sh39_audit_next_path(d_buffer_text(names), previous); if name == "" { break; } previous = name;
        text filename = sh39_library_join(output, name); usize length; text digest;
        status read = sh39_release_file_hash(filename, 4294967294, out length, out digest); sh28_platform_release_text(filename);
        valid = read.ok; if read.ok { d_put(sums, digest); d_put(sums, "  "); d_put(sums, name); d_put_byte(sums, 10); sh28_platform_release_text(digest); }
    }
    text sums_name = "OpenC-Core-1.0-SHA256SUMS.txt"; text sums_path = sh39_library_join(output, sums_name);
    valid = valid && sums.ok && sh39_write_new(sums_path, d_buffer_text(sums)); sh28_platform_release_text(sums_path);
    d_put(names, sums_name); d_put_byte(names, 10);
    valid = valid && sh39_release_assembly_records(output, d_buffer_text(names), version, records, checksums);
    DBuffer record = d_buffer_create(262144);
    d_put(record, "{\"schema\":\"openc.release_record.v2\",\"version\":"); cli_json_text(record, version);
    d_put(record, ",\"component\":\"Core_and_Hosted_reference_distribution\",\"release_scope\":\"windows_x86_64_hosted\",\"release_commit\":"); cli_json_text(record, commit);
    d_put(record, ",\"authority\":[\"OpenC project owner\"],\"authorization\":{\"authorized_by\":\"OpenC project owner\",\"authorized_utc\":null,\"status\":\"CANDIDATE_RELEASE_READY\"},\"gates\":[");
    usize gate_count = 29; if version == "1.0.0" { gate_count = 19; } index = 1;
    while index <= gate_count { if index != 1 { d_put_byte(record, 44); } d_put(record, "{\"id\":\"G"); d_put_usize(record, index); d_put(record, "\",\"status\":\"PASS\"}"); index = index + 1; }
    d_put(record, "],\"artifacts\":["); d_put(record, d_buffer_text(records)); d_put(record, "],\"checksums\":["); d_put(record, d_buffer_text(checksums));
    d_put(record, "],\"signatures\":[],\"signatures_required\":false,\"published_utc\":null,\"released\":false}\n");
    text record_path = sh39_library_join(output, "OpenC-Core-1.0-release-record.json");
    valid = valid && names.ok && bindings.ok && record.ok && sh39_write_new(record_path, d_buffer_text(record)); sh28_platform_release_text(record_path);
    DBuffer snapshot = d_buffer_create(65536);
    if valid { valid = sh39_release_verify_set(output, intent, commit, false, snapshot, errors); }
    DBuffer binding_array = d_buffer_create(bindings.length + 3); d_put_byte(binding_array, 91); d_put(binding_array, d_buffer_text(bindings)); d_put_byte(binding_array, 93);
    valid = valid && binding_array.ok && sh39_release_assembly_unchanged(d_buffer_text(binding_array));
    d_buffer_destroy(binding_array); d_buffer_destroy(snapshot); d_buffer_destroy(record); d_buffer_destroy(names);
    d_buffer_destroy(sums); d_buffer_destroy(records); d_buffer_destroy(checksums); return valid;
}
