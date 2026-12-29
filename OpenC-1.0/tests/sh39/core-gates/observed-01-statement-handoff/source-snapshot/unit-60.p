import system.file;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_snapshot_file(text source, text target, bool create) {
    ptr byte data;
    usize length;
    status loaded = file.read_bytes_raw(source, out data, out length);
    if !loaded.ok { return false; }
    DBuffer hash = d_buffer_create(65);
    winmd_sha256_hex(data, length, hash);
    bool passed = hash.ok;
    if create {
        cli_release_ensure_directory(path.directory(target));
        status written = cli_cache_write_exclusive(target, data, length);
        passed = passed && written.ok;
    }
    memory.free(data);
    passed = passed && sh39_hash_matches(target, d_buffer_text(hash));
    d_buffer_destroy(hash);
    return passed;
}

unsafe bool sh39_snapshot_member_path(text directory, text declared, text expected) {
    if !sh39_relative_safe(declared) || !cli_has_prefix(declared, "snapshot/compiler/selfhost/") { return false; }
    text resolved = sh39_workflow_join(directory, declared);
    bool matches = resolved == expected; sh28_platform_release_text(resolved); return matches;
}

unsafe bool sh39_bootstrap_snapshot(text root, text directory, bool create, ref DBuffer output) {
    text canonical_directory = sh39_workflow_join(root, "compiler/selfhost");
    scope sh28_platform_release_text(canonical_directory);
    text snapshot_directory = sh39_workflow_join(directory, "snapshot/compiler/selfhost");
    scope sh28_platform_release_text(snapshot_directory);
    text canonical = sh39_workflow_join(canonical_directory, "openc.project.json");
    scope sh28_platform_release_text(canonical);
    text project;
    status loaded = file.read_text(canonical, out project);
    if !loaded.ok { return false; }
    scope sh28_platform_release_text(project);
    if !sh39_json_valid(project) { return false; }
    text modules = sh39_json_field(project, "modules");
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(modules, state, 123) { return false; }
    d_put(output, "{\"name\":\"openc-sh39-frozen-selfhost\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{");
    usize module_count = 0;
    usize source_count = 0;
    DBuffer seen = d_buffer_create(1048576);
    bool passed = true;
    project_json_skip_space(modules, state);
    while passed && byte_at_or_zero(modules, state.cursor) != 125 {
        TextSpan name = project_json_string(modules, state);
        if !project_json_take(modules, state, 58) || !project_json_take(modules, state, 91) { passed = false; break; }
        if module_count != 0 { d_put(output, ","); }
        text module_name = project_slice(modules, name.start, name.length);
        if cli_contains_byte(module_name, 92) { passed = false; break; }
        cli_json_text(output, module_name);
        d_put(output, ":[");
        project_json_skip_space(modules, state);
        usize in_module = 0;
        while passed && byte_at_or_zero(modules, state.cursor) != 93 {
            TextSpan raw = project_json_string(modules, state);
            text relative = project_slice(modules, raw.start, raw.length);
            if state.failed || !sh39_relative_safe(relative) || !cli_has_prefix(relative, "source/") { passed = false; break; }
            DBuffer marker = d_buffer_create(text.byte_length(relative) + 3);
            d_put(marker, "\n"); d_put(marker, relative); d_put(marker, "\n");
            if native_contains(d_buffer_text(seen), d_buffer_text(marker)) { passed = false; }
            d_put(seen, d_buffer_text(marker));
            d_buffer_destroy(marker);
            if !seen.ok || !passed { passed = false; break; }
            text original = sh39_workflow_join(canonical_directory, relative);
            text copy = sh39_workflow_join(snapshot_directory, relative);
            text declared = sh39_workflow_join("snapshot/compiler/selfhost", relative);
            passed = sh39_snapshot_member_path(directory, declared, copy) && sh39_snapshot_file(original, copy, create);
            if in_module != 0 { d_put(output, ","); }
            cli_json_text(output, declared); sh28_platform_release_text(declared);
            sh28_platform_release_text(original); sh28_platform_release_text(copy);
            in_module = in_module + 1;
            source_count = source_count + 1;
            project_json_skip_space(modules, state);
            if byte_at_or_zero(modules, state.cursor) == 93 { break; }
            if !project_json_take(modules, state, 44) { passed = false; }
        }
        if !project_json_take(modules, state, 93) { passed = false; }
        d_put(output, "]");
        module_count = module_count + 1;
        project_json_skip_space(modules, state);
        if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        if !project_json_take(modules, state, 44) { passed = false; }
    }
    d_buffer_destroy(seen);
    if !project_json_take(modules, state, 125) { passed = false; }
    project_json_skip_space(modules, state);
    if state.failed || state.cursor != text.byte_length(modules) || module_count == 0 || source_count == 0 { passed = false; }
    d_put(output, "}");
    text subsystem = sh39_json_field(project, "subsystem");
    if subsystem != "" { d_put(output, ",\"subsystem\":"); d_put(output, subsystem); }
    text manifest = sh39_json_field(project, "windows_manifest");
    if manifest != "" {
        DBuffer name = d_buffer_create(text.byte_length(manifest) + 1);
        if !sh39_json_string(manifest, name) || !sh39_relative_safe(d_buffer_text(name)) { passed = false; }
        text original = sh39_workflow_join(canonical_directory, d_buffer_text(name));
        text copy = sh39_workflow_join(snapshot_directory, d_buffer_text(name));
        text declared = sh39_workflow_join("snapshot/compiler/selfhost", d_buffer_text(name));
        if passed { passed = sh39_snapshot_member_path(directory, declared, copy) && sh39_snapshot_file(original, copy, create); }
        d_put(output, ",\"windows_manifest\":"); cli_json_text(output, declared); sh28_platform_release_text(declared);
        sh28_platform_release_text(original); sh28_platform_release_text(copy);
        d_buffer_destroy(name);
    }
    d_put(output, ",\"runtime_directory\":"); cli_json_text(output, sh39_workflow_join(root, "runtime"));
    d_put(output, ",\"standard_library_directory\":"); cli_json_text(output, sh39_workflow_join(root, "standard_library"));
    d_put(output, ",\"output_directory\":"); cli_json_text(output, sh39_workflow_join(directory, "objects"));
    d_put(output, "}");
    text filename = sh39_workflow_join(directory, "openc.project.json");
    scope sh28_platform_release_text(filename);
    if create && passed { passed = sh39_write_new(filename, d_buffer_text(output)); }
    else if passed {
        text saved;
        status read = file.read_text(filename, out saved);
        if !read.ok { passed = false; }
        else { passed = d_buffer_text(output) == saved; sh28_platform_release_text(saved); }
    }
    return passed && output.ok;
}
