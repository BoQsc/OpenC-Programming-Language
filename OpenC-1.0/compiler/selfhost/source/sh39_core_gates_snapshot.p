import system.text;

unsafe bool sh39_core_function_end(text source, usize start, ref usize finish) {
    usize cursor = start; usize depth = 0; bool begun = false; bool quoted = false; bool escaped = false;
    while cursor < text.byte_length(source) {
        u8 value = byte_at_or_zero(source, cursor); u8 next = byte_at_or_zero(source, cursor + 1);
        if quoted { if escaped { escaped = false; } else if value == 92 { escaped = true; } else if value == 34 { quoted = false; } cursor = cursor + 1; continue; }
        if value == 34 { quoted = true; cursor = cursor + 1; continue; }
        if value == 47 && next == 47 { while cursor < text.byte_length(source) && byte_at_or_zero(source, cursor) != 10 { cursor = cursor + 1; } continue; }
        if value == 47 && next == 42 { cursor = cursor + 2; while cursor + 1 < text.byte_length(source) && !(byte_at_or_zero(source, cursor) == 42 && byte_at_or_zero(source, cursor + 1) == 47) { cursor = cursor + 1; } cursor = cursor + 2; continue; }
        if value == 123 { depth = depth + 1; begun = true; }
        if value == 125 { if depth == 0 { return false; } depth = depth - 1; if begun && depth == 0 { finish = cursor + 1; return true; } }
        cursor = cursor + 1;
    }
    return false;
}

unsafe bool sh39_core_replace_once(ref DBuffer target, text source, text needle, text replacement) {
    usize at = native_find(source, needle); if at == text.byte_length(source) || native_contains(sh39_library_slice(source, at + text.byte_length(needle), text.byte_length(source) - at - text.byte_length(needle)), needle) { return false; }
    sh39_library_replace(target, source, needle, replacement); return target.ok;
}

unsafe text sh39_core_resolve(text base, text filename) {
    if byte_at_or_zero(filename, 1) == 58 || byte_at_or_zero(filename, 0) == 47 || byte_at_or_zero(filename, 0) == 92 { return filename; } return sh39_library_join(base, filename);
}

unsafe text sh39_core_parent(text filename) {
    usize cursor = text.byte_length(filename); while cursor != 0 && byte_at_or_zero(filename, cursor - 1) != 47 && byte_at_or_zero(filename, cursor - 1) != 92 { cursor = cursor - 1; }
    return sh39_library_slice(filename, 0, cursor);
}

unsafe bool sh39_core_snapshot(text root, text directory, text policy, text probe_path, ref Sh39CoreRun run) {
    return sh39_core_snapshot_from(root, sh39_library_join(root, "compiler/selfhost/openc.project.json"), directory, policy, probe_path, run);
}

unsafe bool sh39_core_snapshot_from(text root, text project_path, text directory, text policy, text probe_path, ref Sh39CoreRun run) {
    text base = sh39_core_parent(project_path); DBuffer original = sh39_library_read(project_path, 262144); ptr byte original_owner = reinterpret(ptr byte, &original); scope d_buffer_destroy_owner(original_owner);
    bool okay = original.ok && sh39_library_hash_input(project_path, 262144, run.bindings) && sh39_platform_bind(root, "compiler/selfhost/source/sh39_core_gates_snapshot.p", run.bindings) && sh39_library_mkdir(directory);
    DBuffer project = d_buffer_create(262144); ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{");
    text modules = sh39_library_raw(d_buffer_text(original), "modules"); JsonState state = JsonState{cursor = 0, failed = false}; usize ordinal = 0; usize module_count = 0; usize changed_count = 0;
    if !project_json_take(modules, state, 123) { return false; }
    while okay && !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(modules, state); text module = sh39_library_slice(modules, key.start, key.length);
        if !project_json_take(modules, state, 58) || !project_json_take(modules, state, 91) { return false; }
        if module_count != 0 { d_put_byte(project, 44); } sh39_library_json(project, module); d_put(project, ":["); usize count = 0;
        while !state.failed {
            project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 93 { break; }
            TextSpan item = project_json_string(modules, state); text relative = sh39_library_slice(modules, item.start, item.length); text input = sh39_core_resolve(base, relative); okay = sh39_library_hash_input(input, 16777216, run.bindings) && okay;
            DBuffer source = sh39_library_read(input, 16777216); DBuffer changed = d_buffer_create(source.length + 256); bool selected = false;
            if policy == "compact-disabled" && (relative == "source/backend_c_project.p" || native_contains(relative, "/backend_c_project.p")) {
                selected = true; okay = sh39_core_replace_once(changed, d_buffer_text(source), "context.native_compact_updates = timings.emission_mode == 2;", "context.native_compact_updates = false;") && okay; changed_count = changed_count + 1;
            }
            if policy == "statement" && (relative == "source/main_driver.p" || native_contains(relative, "/main_driver.p")) {
                selected = true; text value = d_buffer_text(source); text signature = "unsafe i32 main()"; usize start = native_find(value, signature); usize finish = 0;
                bool unique = start < source.length && !native_contains(sh39_library_slice(value, start + text.byte_length(signature), source.length - start - text.byte_length(signature)), signature);
                bool located = unique && sh39_core_function_end(value, start, finish);
                if located { d_put_slice(changed, value, 0, start); d_put(changed, "unsafe i32 regression_legacy_main() { return 64; }"); d_put_slice(changed, value, finish, source.length - finish); }
                okay = located && changed.ok && okay; changed_count = changed_count + 1;
            }
            DBuffer filename = d_buffer_create(64); d_put(filename, "unit-"); d_put_usize(filename, ordinal); d_put(filename, ".p"); text destination = sh39_library_join(directory, d_buffer_text(filename));
            if selected { okay = sh39_library_write(destination, changed) && okay; } else { okay = source.ok && sh39_library_write(destination, source) && okay; }
            okay = sh39_library_hash_input(destination, 16777216, run.bindings) && okay;
            if count != 0 { d_put_byte(project, 44); } sh39_library_json(project, d_buffer_text(filename)); count = count + 1; ordinal = ordinal + 1;
            d_buffer_destroy(filename); d_buffer_destroy(source); d_buffer_destroy(changed);
            project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 93 { break; } if !project_json_take(modules, state, 44) { return false; }
        }
        if probe_path != "" && module == "openc.selfhost.main" { if count != 0 { d_put_byte(project, 44); } sh39_library_json(project, probe_path); }
        d_put_byte(project, 93); if !project_json_take(modules, state, 93) { return false; } module_count = module_count + 1;
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; } if !project_json_take(modules, state, 44) { return false; }
    }
    if !project_json_take(modules, state, 125) { okay = false; } d_put(project, "}");
    text subsystem = sh39_library_raw(d_buffer_text(original), "subsystem"); if subsystem != "" { d_put(project, ",\"subsystem\":"); d_put(project, subsystem); }
    text manifest = sh39_library_field(d_buffer_text(original), "windows_manifest"); if manifest != "" { d_put(project, ",\"windows_manifest\":"); sh39_library_json(project, sh39_core_resolve(base, manifest)); }
    text sdk = sh39_library_field(d_buffer_text(original), "standard_library_directory"); text runtime = sh39_library_field(d_buffer_text(original), "runtime_directory");
    if sdk == "" { sdk = sh39_library_join(root, "standard_library"); } else { sdk = sh39_core_resolve(base, sdk); }
    if runtime == "" { runtime = sh39_library_join(root, "runtime"); } else { runtime = sh39_core_resolve(base, runtime); }
    d_put(project, ",\"standard_library_directory\":"); sh39_library_json(project, sdk); d_put(project, ",\"runtime_directory\":"); sh39_library_json(project, runtime); d_put(project, "}");
    sh39_platform_check(run.checks, "snapshot_exact_one_documented_policy_change", changed_count == 1);
    return okay && !state.failed && changed_count == 1 && module_count != 0 && project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project);
}
