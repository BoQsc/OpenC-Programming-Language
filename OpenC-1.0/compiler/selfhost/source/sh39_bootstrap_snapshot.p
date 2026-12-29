import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_snapshot_file(text source, text target, bool create) {
    ptr byte data;
    usize length;
    status loaded = file.read_bytes_raw(source, out data, out length);
    if !loaded.ok { return false; }
    DBuffer hash = d_buffer_create(65);
    module_cache_digest(data, length, hash);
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
    if !sh39_relative_safe(declared) || (!cli_has_prefix(declared, "snapshot/compiler/selfhost/") && !cli_has_prefix(declared, "snapshot/standard_library/")) { return false; }
    text resolved = sh39_workflow_join(directory, declared);
    bool matches = resolved == expected; sh28_platform_release_text(resolved); return matches;
}

unsafe text sh39_snapshot_source_name(text declared) {
    if sh39_relative_safe(declared) && cli_has_prefix(declared, "source/") { return sh39_workflow_join("compiler/selfhost", declared); }
    text prefix = "../../standard_library/";
    if !cli_has_prefix(declared, prefix) { return ""; }
    text suffix = project_slice(declared, text.byte_length(prefix), text.byte_length(declared) - text.byte_length(prefix));
    if !sh39_relative_safe(suffix) { return ""; }
    return sh39_workflow_join("standard_library", suffix);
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
    if !sh39_json_valid(project) || !sh39_snapshot_resources_valid(root, project) { return false; }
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
            text source_name = sh39_snapshot_source_name(relative);
            if state.failed || source_name == "" { passed = false; break; }
            DBuffer marker = d_buffer_create(text.byte_length(source_name) + 3);
            d_put(marker, "\n"); d_put(marker, source_name); d_put(marker, "\n");
            if native_contains(d_buffer_text(seen), d_buffer_text(marker)) { passed = false; }
            d_put(seen, d_buffer_text(marker));
            d_buffer_destroy(marker);
            if !seen.ok || !passed { sh28_platform_release_text(source_name); passed = false; break; }
            text original = sh39_workflow_join(root, source_name);
            text declared = sh39_workflow_join("snapshot", source_name);
            text copy = sh39_workflow_join(directory, declared);
            passed = sh39_snapshot_member_path(directory, declared, copy) && sh39_snapshot_file(original, copy, create);
            if in_module != 0 { d_put(output, ","); }
            cli_json_text(output, declared); sh28_platform_release_text(declared);
            sh28_platform_release_text(original); sh28_platform_release_text(copy);
            sh28_platform_release_text(source_name);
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

bool sh39_snapshot_path_prefix(text value, text prefix) {
    if text.byte_length(value) < text.byte_length(prefix) { return false; }
    usize index = 0;
    while index < text.byte_length(prefix) {
        u8 actual = byte_at_or_zero(value, index); u8 expected = byte_at_or_zero(prefix, index);
        if actual >= 65 && actual <= 90 { actual = actual + 32; }
        if expected >= 65 && expected <= 90 { expected = expected + 32; }
        if actual != expected { return false; } index = index + 1;
    }
    return true;
}

unsafe bool sh39_snapshot_fresh_output(text root, text output, ref Sh39DirectoryApi api) {
    if text.byte_length(output) < 4 || byte_at_or_zero(output, 1) != 58 || byte_at_or_zero(output, 2) != 47 {
        io.error("snapshot output guard: local-drive path required\n"); return false;
    }
    if sh39_inventory_attributes(output, api) != 0 {
        io.error("snapshot output guard: destination exists or cannot be inspected\n"); return false;
    }
    text inside = sh39_workflow_join(root, "");
    DBuffer prefix = d_buffer_create(text.byte_length(inside) + 32); d_put(prefix, inside);
    if byte_at_or_zero(inside, text.byte_length(inside) - 1) != 47 { d_put(prefix, "/"); }
    bool nested = sh39_snapshot_path_prefix(output, d_buffer_text(prefix)); d_put(prefix, "build-output/");
    bool allowed = !nested || sh39_snapshot_path_prefix(output, d_buffer_text(prefix));
    d_buffer_destroy(prefix); sh28_platform_release_text(inside);
    if !allowed { io.error("snapshot output guard: source-tree destination outside build-output\n"); return false; }
    usize index = 3;
    while allowed && index < text.byte_length(output) {
        if byte_at_or_zero(output, index) == 47 {
            usize attributes = sh39_inventory_attributes(project_slice(output, 0, index), api);
            allowed = attributes == 0 || (attributes != ~cast(usize, 0) && (attributes & 16) != 0 && (attributes & 1024) == 0);
            if !allowed {
                io.error("snapshot output guard: unsafe or unreadable parent "); io.error(project_slice(output, 0, index));
                io.error("\n"); return false;
            }
        }
        index = index + 1;
    }
    return allowed;
}

unsafe bool sh39_snapshot_declared_file(text filename, text role, bool required, ref Sh39DirectoryApi api, ref usize count, ref DBuffer output) {
    usize attributes = sh39_inventory_attributes(filename, api);
    if attributes == ~cast(usize, 0) || (attributes & 1040) != 0 || (required && attributes == 0) { return false; }
    if count != 0 { d_put(output, ","); }
    d_put(output, "{\"role\":"); cli_json_text(output, role); d_put(output, ",\"path\":"); cli_json_text(output, filename);
    d_put(output, ",\"present\":"); native_put_bool(output, attributes != 0);
    if attributes != 0 {
        usize bytes; status sized = sh39_file_size(filename, out bytes); if !sized.ok { return false; }
        DBuffer digest = d_buffer_create(65); bool hashed = cli_workflow_sha256(filename, digest);
        d_put(output, ",\"bytes\":"); d_put_usize(output, bytes); d_put(output, ",\"sha256\":"); cli_json_text(output, d_buffer_text(digest));
        d_buffer_destroy(digest); if !hashed { return false; }
    }
    d_put(output, "}"); count = count + 1; return output.ok;
}

unsafe bool sh39_snapshot_declared_inputs(text root, ref DBuffer output) {
    text canonical = sh39_workflow_join(root, "compiler/selfhost"); scope sh28_platform_release_text(canonical);
    text filename = sh39_workflow_join(canonical, "openc.project.json"); scope sh28_platform_release_text(filename);
    text project; status loaded = file.read_text(filename, out project); if !loaded.ok { return false; }
    scope sh28_platform_release_text(project); if !sh39_json_valid(project) { return false; }
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    if !sh39_directory_api(api) { return false; } scope sh28_platform_library_close(api.library);
    d_put(output, "{\"schema\":\"openc.sh39.declared_compiler_inputs.v1\",\"scope\":\"canonical compiler project, declared units, Windows manifest and runtime/SDK configuration bindings only; not global qualification freeze\",\"inputs\":[");
    usize count = 0; bool valid = sh39_snapshot_declared_file(filename, "compiler-project", true, api, count, output);
    text modules = sh39_json_field(project, "modules"); JsonState state = JsonState{cursor = 0, failed = false};
    valid = project_json_take(modules, state, 123) && valid; project_json_skip_space(modules, state); usize source_count = 0;
    while valid && !state.failed && byte_at_or_zero(modules, state.cursor) != 125 {
        project_json_string(modules, state); if !project_json_take(modules, state, 58) { return false; }
        project_json_skip_space(modules, state); usize start = state.cursor; if !sh39_json_value(modules, state, 1) { return false; }
        text list = project_slice(modules, start, state.cursor - start); JsonState sources = JsonState{cursor = 0, failed = false};
        while valid && !sources.failed {
            text raw = sh39_scripting_next(list, sources); if raw == "" { break; }
            DBuffer member = d_buffer_create(text.byte_length(raw) + 1);
            valid = sh39_json_string(raw, member);
            text source_name = sh39_snapshot_source_name(d_buffer_text(member));
            valid = valid && source_name != "";
            text source = sh39_workflow_join(root, source_name);
            valid = valid && sh39_snapshot_declared_file(source, "compiler-source", true, api, count, output);
            sh28_platform_release_text(source); if source_name != "" { sh28_platform_release_text(source_name); } d_buffer_destroy(member); source_count = source_count + 1;
        }
        if sources.failed { valid = false; } project_json_skip_space(modules, state);
        if byte_at_or_zero(modules, state.cursor) == 125 { break; } if !project_json_take(modules, state, 44) { return false; }
    }
    valid = valid && !state.failed && project_json_take(modules, state, 125) && source_count != 0;
    text manifest = sh39_json_field(project, "windows_manifest");
    if valid && manifest != "" {
        DBuffer member = d_buffer_create(text.byte_length(manifest) + 1); valid = sh39_json_string(manifest, member) && sh39_relative_safe(d_buffer_text(member));
        text source = sh39_workflow_join(canonical, d_buffer_text(member)); valid = valid && sh39_snapshot_declared_file(source, "windows-manifest", true, api, count, output);
        sh28_platform_release_text(source); d_buffer_destroy(member);
    }
    d_put(output, "],\"configuration_bindings\":["); text[2] keys = {"runtime_directory", "standard_library_directory"}; text[2] defaults = {"runtime", "standard_library"};
    usize index = 0;
    while valid && index < 2 {
        if index != 0 { d_put(output, ","); } text raw = sh39_json_field(project, keys[index]); text declared = "";
        if raw != "" { declared = sh39_decoded_field(project, keys[index]); if declared == "" { valid = false; } }
        text unresolved = sh39_workflow_join(root, defaults[index]);
        if raw != "" { sh28_platform_release_text(unresolved); unresolved = sh39_workflow_join(canonical, declared); }
        text directory = sh39_workflow_absolute(unresolved); sh28_platform_release_text(unresolved);
        d_put(output, "{\"key\":"); cli_json_text(output, keys[index]); d_put(output, ",\"declared\":"); if raw == "" { d_put(output, "null"); } else { d_put(output, raw); }
        d_put(output, ",\"directory\":"); cli_json_text(output, directory); d_put(output, ",\"files\":["); usize configurations = 0;
        text configuration = sh39_workflow_join(directory, "openc.project.json");
        valid = directory != "" && valid && sh39_snapshot_declared_file(configuration, "directory-project-configuration", false, api, configurations, output);
        d_put(output, "]}"); sh28_platform_release_text(configuration); sh28_platform_release_text(directory);
        if raw != "" { sh28_platform_release_text(declared); } index = index + 1;
    }
    d_put(output, "],\"declared_source_count\":"); d_put_usize(output, source_count); d_put(output, "}"); return valid && output.ok;
}

unsafe i32 sh39_snapshot_command() {
    text root_argument = process.current_directory(); text output_argument = ""; bool root_seen = false; bool output_seen = false;
    usize argument = 2;
    while argument < process.argument_count() {
        text value = process.argument(argument);
        if cli_has_prefix(value, "--root=") && !root_seen { root_argument = cli_remove_prefix(value, "--root="); root_seen = true; }
        else if cli_has_prefix(value, "--output=") && !output_seen { output_argument = cli_remove_prefix(value, "--output="); output_seen = true; }
        else { io.error("usage: openc tool snapshot [--root=ROOT] --output=FRESH-DIRECTORY\n"); return 64; }
        argument = argument + 1;
    }
    text root = sh39_workflow_absolute(root_argument); text output = sh39_workflow_absolute(output_argument);
    if root == "" || output == "" || !output_seen {
        if root != "" { sh28_platform_release_text(root); } if output != "" { sh28_platform_release_text(output); } return 64;
    }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(output);
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    if !sh39_directory_api(api) { return 1; } scope sh28_platform_library_close(api.library);
    if !sh39_snapshot_fresh_output(root, output, api) { io.error("snapshot requires a fresh local-drive directory, safe parents, and no source-tree destination outside build-output\n"); return 64; }
    DBuffer before = d_buffer_create(8388608); ptr byte before_owner = reinterpret(ptr byte, &before); scope d_buffer_destroy_owner(before_owner);
    bool admitted = sh39_snapshot_declared_inputs(root, before);
    if !admitted { io.error("snapshot input inventory failed\n"); return 1; }
    cli_release_ensure_directory(path.directory(output)); status created = sh28_template_create_directory(output);
    if !created.ok { return 1; }
    DBuffer manifest = d_buffer_create(1048576); ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    bool copied = sh39_bootstrap_snapshot(root, output, true, manifest);
    DBuffer verified = d_buffer_create(1048576); ptr byte verified_owner = reinterpret(ptr byte, &verified); scope d_buffer_destroy_owner(verified_owner);
    bool copy_unchanged = copied && sh39_bootstrap_snapshot(root, output, false, verified) && d_buffer_text(manifest) == d_buffer_text(verified);
    DBuffer after = d_buffer_create(8388608); ptr byte after_owner = reinterpret(ptr byte, &after); scope d_buffer_destroy_owner(after_owner);
    bool unchanged = sh39_snapshot_declared_inputs(root, after) && d_buffer_text(before) == d_buffer_text(after);
    DBuffer members = d_buffer_create(8388608); ptr byte members_owner = reinterpret(ptr byte, &members); scope d_buffer_destroy_owner(members_owner);
    bool inventoried = sh39_source_inventory(output, members);
    text project = sh39_workflow_join(output, "openc.project.json"); scope sh28_platform_release_text(project);
    DBuffer digest = d_buffer_create(65); ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    bool hashed = copied && cli_workflow_sha256(project, digest);
    JsonState sources = JsonState{cursor = 0, failed = false}; usize count = 0;
    text files = sh39_json_field(sh39_json_field(d_buffer_text(manifest), "modules"), "openc.selfhost.main");
    while !sources.failed { text member = sh39_scripting_next(files, sources); if member == "" { break; } count = count + 1; }
    bool published = inventoried && sh39_write_new(sh39_workflow_join(output, "snapshot-files.json"), d_buffer_text(members)) &&
        sh39_write_new(sh39_workflow_join(output, "source-inputs.before.json"), d_buffer_text(before)) &&
        sh39_write_new(sh39_workflow_join(output, "source-inputs.after.json"), d_buffer_text(after));
    DBuffer ledger_hash = d_buffer_create(65); ptr byte ledger_hash_owner = reinterpret(ptr byte, &ledger_hash); scope d_buffer_destroy_owner(ledger_hash_owner);
    DBuffer source_hash = d_buffer_create(65); ptr byte source_hash_owner = reinterpret(ptr byte, &source_hash); scope d_buffer_destroy_owner(source_hash_owner);
    published = published && cli_workflow_sha256(sh39_workflow_join(output, "snapshot-files.json"), ledger_hash) &&
        cli_workflow_sha256(sh39_workflow_join(output, "source-inputs.before.json"), source_hash) &&
        sh39_hash_matches(sh39_workflow_join(output, "source-inputs.after.json"), d_buffer_text(source_hash));
    bool passed = admitted && copied && copy_unchanged && unchanged && hashed && published && !sources.failed && count != 0;
    DBuffer report = d_buffer_create(65536); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.component_snapshot.v2\",\"scope\":\"declared compiler input snapshot with runtime/SDK configuration bindings; not global source freeze, compiler build, bootstrap or qualification\",\"qualification_claimed\":false,\"foreign_runtime_invoked\":false,\"root\":"); cli_json_text(report, root);
    d_put(report, ",\"output\":"); cli_json_text(report, output); d_put(report, ",\"project\":"); cli_json_text(report, project);
    d_put(report, ",\"project_sha256\":"); cli_json_text(report, d_buffer_text(digest)); d_put(report, ",\"main_source_count\":"); d_put_usize(report, count);
    d_put(report, ",\"copied_files_ledger_sha256\":"); cli_json_text(report, d_buffer_text(ledger_hash));
    d_put(report, ",\"source_inputs_sha256\":"); cli_json_text(report, d_buffer_text(source_hash));
    d_put(report, ",\"copied_files_ledger\":\"snapshot-files.json\",\"source_before\":\"source-inputs.before.json\",\"source_after\":\"source-inputs.after.json\",\"runtime_and_sdk_directories\":\"explicit original paths, not copied; declared compiler units and Windows manifest copied\",\"source_and_copy_unchanged\":"); native_put_bool(report, copy_unchanged && unchanged);
    d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(sh39_workflow_join(output, "snapshot.json"), d_buffer_text(report));
    if passed && written { io.println("SH-39 component-input snapshot: PASS (not qualification)"); return 0; }
    io.error("SH-39 component-input snapshot: FAIL\n"); return 1;
}
