import system.memory;
import system.text;

unsafe bool sh39_migration_component(text value) {
    usize length = text.byte_length(value); if length == 0 || value == "." || value == ".." || byte_at_or_zero(value, length - 1) == 32 || byte_at_or_zero(value, length - 1) == 46 { return false; }
    DBuffer lowered = d_buffer_create(length + 1); usize cursor = 0;
    while cursor < length {
        u8 character = byte_at_or_zero(value, cursor);
        if character < 32 || character == 58 || character == 42 || character == 63 || character == 34 || character == 60 || character == 62 || character == 124 || character == 92 || character == 47 { d_buffer_destroy(lowered); return false; }
        if character >= 65 && character <= 90 { character = character + 32; } d_put_byte(lowered, character); cursor = cursor + 1;
    }
    text name = d_buffer_text(lowered); bool safe = lowered.ok && name != "build-output" && name != "con" && name != "prn" && name != "aux" && name != "nul" &&
        name != "conin$" && name != "conout$" && name != "clock$";
    usize stem = 0; while stem < length && byte_at_or_zero(name, stem) != 46 { stem = stem + 1; }
    if stem == 3 && (starts_with_ascii(name, 0, "con") || starts_with_ascii(name, 0, "prn") || starts_with_ascii(name, 0, "aux") || starts_with_ascii(name, 0, "nul")) { safe = false; }
    if stem == 4 && (starts_with_ascii(name, 0, "com") || starts_with_ascii(name, 0, "lpt")) && byte_at_or_zero(name, 3) >= 49 && byte_at_or_zero(name, 3) <= 57 { safe = false; }
    d_buffer_destroy(lowered); return safe;
}

unsafe bool sh39_migration_relative(text value) {
    usize length = text.byte_length(value); if length == 0 || length > 1024 { return false; } usize cursor = 0; usize start = 0;
    while cursor <= length {
        if cursor == length || byte_at_or_zero(value, cursor) == 47 {
            if !sh39_migration_component(sh39_library_slice(value, start, cursor - start)) { return false; } start = cursor + 1;
        }
        cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_migration_parents(ref Sh39FilesHost host, text directory, text relative) {
    if !sh39_migration_relative(relative) { return false; } usize cursor = 0;
    while cursor < text.byte_length(relative) {
        if byte_at_or_zero(relative, cursor) == 47 {
            text prefix = sh39_library_join(directory, sh39_library_slice(relative, 0, cursor)); usize attributes = sh39_files_attributes(host, prefix);
            if attributes == 4294967295 { if !sh39_files_mkdir(host, prefix) { return false; } attributes = sh39_files_attributes(host, prefix); }
            if (attributes & 16) == 0 || (attributes & 1024) != 0 { return false; }
        }
        cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_migration_snapshot_file(ref Sh39FilesHost host, text input_root, text output_root, text relative, text staged_name, ref DBuffer bindings) {
    if !sh39_migration_relative(relative) || !sh39_migration_parents(host, output_root, staged_name) { return false; }
    text input = sh39_library_join(input_root, relative); text output = sh39_library_join(output_root, staged_name);
    usize attributes = sh39_files_attributes(host, input); if attributes == 4294967295 || (attributes & 1040) != 0 { return false; }
    DBuffer bytes = sh39_library_read(input, 33554432); ptr byte owner = reinterpret(ptr byte, &bytes); scope d_buffer_destroy_owner(owner);
    DBuffer digest = d_buffer_create(65); if bytes.ok { winmd_sha256_hex(bytes.data, bytes.length, digest); }
    bool copied = bytes.ok && digest.ok && digest.length == 64 && sh39_files_write(host, output, bytes) && sh39_semantic_bound(output, d_buffer_text(digest), 33554432);
    d_put(bindings, input); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10); d_buffer_destroy(digest); return copied && bindings.ok;
}

unsafe bool sh39_migration_snapshot(text root, text directory, ref DBuffer bindings, ref usize sources) {
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    text input_root = sh39_library_join(root, "compiler/selfhost"); text project_path = sh39_library_join(input_root, "openc.project.json");
    DBuffer canonical = sh39_library_read(project_path, 262144); ptr byte canonical_owner = reinterpret(ptr byte, &canonical); scope d_buffer_destroy_owner(canonical_owner);
    if !host.ok || !canonical.ok || !sh39_json_valid(d_buffer_text(canonical)) || !sh39_files_mkdir(host, directory) { return false; }
    DBuffer project_hash = d_buffer_create(65); winmd_sha256_hex(canonical.data, canonical.length, project_hash);
    d_put(bindings, project_path); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(project_hash)); d_put_byte(bindings, 10); d_buffer_destroy(project_hash);
    text project = d_buffer_text(canonical); text modules = sh39_library_raw(project, "modules");
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(modules, state, 123) { return false; }
    DBuffer seen = d_buffer_create(262144); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(seen_owner); d_put_byte(seen, 10);
    DBuffer staged_modules = d_buffer_create(262144); ptr byte modules_owner = reinterpret(ptr byte, &staged_modules); scope d_buffer_destroy_owner(modules_owner); d_put_byte(staged_modules, 123);
    sources = 0; usize module_count = 0; bool okay = true;
    while okay && !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        TextSpan module_name = project_json_string(modules, state); if !project_json_take(modules, state, 58) { break; } project_json_skip_space(modules, state);
        if module_count != 0 { d_put_byte(staged_modules, 44); } sh39_library_json(staged_modules, project_slice(modules, module_name.start, module_name.length)); d_put(staged_modules, ":[");
        usize start = state.cursor; if !sh39_json_value(modules, state, 1) { break; }
        text list = sh39_library_slice(modules, start, state.cursor - start); JsonState members = JsonState{cursor = 0, failed = false}; usize count = 0;
        while !members.failed {
            text raw = sh39_library_next(list, members); if raw == "" { break; } text member = sh39_library_decode(raw);
            DBuffer key = d_buffer_create(text.byte_length(member) + 3); d_put_byte(key, 10); d_put(key, member); d_put_byte(key, 10);
            bool unique = key.ok && !native_contains(d_buffer_text(seen), d_buffer_text(key)); d_buffer_destroy(key);
            DBuffer logical = d_buffer_create(32768); bool contained = sh39_discovery_project_member("compiler/selfhost", member, logical);
            text staged_name = member;
            if contained && starts_with_ascii(d_buffer_text(logical), 0, "standard_library/") { staged_name = text.concat("_sdk/", cli_remove_prefix(d_buffer_text(logical), "standard_library/")); }
            bool copied = unique && contained && sh39_migration_relative(staged_name) && sh39_migration_snapshot_file(host, root, directory, d_buffer_text(logical), staged_name, bindings);
            d_buffer_destroy(logical); if !copied { okay = false; break; }
            if count != 0 { d_put_byte(staged_modules, 44); } sh39_library_json(staged_modules, staged_name);
            d_put(seen, member); d_put_byte(seen, 10); count = count + 1; sources = sources + 1; if sources > 4096 { okay = false; break; }
        }
        d_put_byte(staged_modules, 93); if members.failed || count == 0 { okay = false; } module_count = module_count + 1;
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; } if !project_json_take(modules, state, 44) { break; }
    }
    if !project_json_take(modules, state, 125) || state.failed || !seen.ok || sources < 500 || module_count == 0 { okay = false; }
    d_put_byte(staged_modules, 125); okay = okay && staged_modules.ok;
    text manifest = sh39_library_field(project, "windows_manifest");
    if manifest != "" { okay = sh39_migration_snapshot_file(host, root, directory, sh39_library_join("compiler/selfhost", manifest), manifest, bindings) && okay; }
    DBuffer staged = d_buffer_create(262144); ptr byte staged_owner = reinterpret(ptr byte, &staged); scope d_buffer_destroy_owner(staged_owner);
    d_put_byte(staged, 123); text[7] fields = {"name", "version", "edition", "profile", "target", "subsystem", "windows_manifest"}; usize index = 0; usize written = 0;
    while index < 7 {
        text raw = sh39_library_raw(project, fields[index]); if raw != "" {
            if written != 0 { d_put_byte(staged, 44); } sh39_library_json(staged, fields[index]); d_put_byte(staged, 58); d_put(staged, raw); written = written + 1;
        }
        index = index + 1;
    }
    if written != 0 { d_put_byte(staged, 44); } d_put(staged, "\"modules\":"); d_put(staged, d_buffer_text(staged_modules)); d_put(staged, "}\n");
    return okay && staged.ok && bindings.ok && sh39_files_write(host, sh39_library_join(directory, "openc.project.json"), staged);
}

unsafe bool sh39_migration_bindings_unchanged(text bindings) {
    usize cursor = 0;
    while cursor < text.byte_length(bindings) {
        usize start = cursor; while cursor < text.byte_length(bindings) && byte_at_or_zero(bindings, cursor) != 0 { cursor = cursor + 1; }
        if cursor == text.byte_length(bindings) { return false; } text path = sh39_library_slice(bindings, start, cursor - start); cursor = cursor + 1; start = cursor;
        while cursor < text.byte_length(bindings) && byte_at_or_zero(bindings, cursor) != 10 { cursor = cursor + 1; }
        if cursor == text.byte_length(bindings) || cursor - start != 64 || !sh39_semantic_bound(path, sh39_library_slice(bindings, start, 64), 33554432) { return false; }
        cursor = cursor + 1;
    }
    return true;
}
