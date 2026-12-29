import system.file;
import system.memory;
import system.path;
import system.text;

unsafe text sh39_cc_absolute(text base, text filename) {
    bool absolute = byte_at_or_zero(filename, 0) == 47 || byte_at_or_zero(filename, 0) == 92 ||
        (text.byte_length(filename) >= 3 && byte_at_or_zero(filename, 1) == 58 && (byte_at_or_zero(filename, 2) == 47 || byte_at_or_zero(filename, 2) == 92));
    text joined = filename; if !absolute { joined = sh39_resources_join(base, filename); }
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return ""; }
    scope sh28_platform_library_close(kernel);
    ptr byte wide = sh28_platform_utf16(joined); ptr byte output = memory.alloc(65536);
    if wide == null || output == null { memory.free(wide); memory.free(output); return ""; }
    usize address = sh39_content_gate_export(kernel, "GetFullPathNameW");
    usize count = sh39_content_gate_call(address, 4, sh28_platform_word(wide), 32768, sh28_platform_word(output), 0, 0, 0);
    text result = ""; if count != 0 && count < 32768 { result = sh39_cc_wide(output, count); }
    memory.free(wide); memory.free(output); return result;
}

unsafe text sh39_cc_basename(text filename) {
    usize cursor = 0; usize start = 0;
    while cursor < text.byte_length(filename) { u8 value = byte_at_or_zero(filename, cursor); if value == 47 || value == 92 { start = cursor + 1; } cursor = cursor + 1; }
    return project_slice(filename, start, text.byte_length(filename) - start);
}

unsafe bool sh39_cc_snapshot_modules(ref Sh39ContentGate gate, text source, text origin, text directory, ref DBuffer modules, ref DBuffer inputs, ref usize sources) {
    Sh39ContentSet names = sh39_content_gate_set(); Sh39ContentSet paths = sh39_content_gate_set();
    ptr byte names_owner = reinterpret(ptr byte, &names); ptr byte paths_owner = reinterpret(ptr byte, &paths); scope sh39_content_gate_set_destroy(names_owner); scope sh39_content_gate_set_destroy(paths_owner);
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(source, state, 123) { return false; }
    d_put(modules, "{"); usize group_count = 0;
    while !state.failed {
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { state.cursor = state.cursor + 1; break; }
        TextSpan key = project_json_string(source, state); text module = project_slice(source, key.start, key.length);
        if !project_json_take(source, state, 58) || !project_json_take(source, state, 91) { return false; }
        if group_count != 0 { d_put(modules, ","); } cli_json_text(modules, module); d_put(modules, ":["); usize count = 0;
        while !state.failed {
            project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 93 { state.cursor = state.cursor + 1; break; }
            TextSpan raw = project_json_string(source, state); DBuffer decoded = d_buffer_create(raw.length + 1);
            bool valid = !state.failed && lsp_decode_json_string(source, TextSpan{start = raw.start - 1, length = raw.length + 2}, decoded);
            text original = sh39_cc_absolute(origin, d_buffer_text(decoded)); text basename = sh39_cc_basename(original);
            text relative = sh39_resources_join("source", basename); text target = sh39_resources_join(directory, relative);
            valid = valid && original != "" && sh39_resources_relative(basename) && cli_release_has_suffix(basename, ".p");
            usize existing = 0; while existing < names.count && sh39_content_gate_set_at(names, existing) != basename { existing = existing + 1; }
            if existing < names.count { valid = valid && sh39_content_gate_set_at(paths, existing) == original; }
            else { valid = valid && sh39_content_gate_add(names, basename) && sh39_content_gate_add(paths, original); }
            DBuffer bytes = d_buffer_create(16777216); DBuffer digest = d_buffer_create(65); DBuffer copied_hash = d_buffer_create(65); DBuffer original_hash = d_buffer_create(65);
            valid = valid && sh39_content_gate_read(original, 16777216, bytes);
            if valid {
                winmd_sha256_hex(bytes.data, bytes.length, digest); status written = file.write_bytes(target, bytes.data, bytes.length);
                valid = written.ok && sh39_cc_hash(target, 16777216, copied_hash) && sh39_cc_hash(original, 16777216, original_hash) &&
                    d_buffer_text(digest) == d_buffer_text(copied_hash) && d_buffer_text(digest) == d_buffer_text(original_hash);
            }
            if valid {
                if sources != 0 { d_put(inputs, ","); } d_put(inputs, "{\"module\":"); cli_json_text(inputs, module); d_put(inputs, ",\"input\":"); cli_json_text(inputs, original);
                d_put(inputs, ",\"copied\":"); cli_json_text(inputs, relative); d_put(inputs, ",\"bytes\":"); d_put_usize(inputs, bytes.length);
                d_put(inputs, ",\"sha256\":"); cli_json_text(inputs, d_buffer_text(digest)); d_put(inputs, "}");
                if count != 0 { d_put(modules, ","); } cli_json_text(modules, relative);
            }
            d_buffer_destroy(decoded); d_buffer_destroy(bytes); d_buffer_destroy(digest); d_buffer_destroy(copied_hash); d_buffer_destroy(original_hash);
            if !valid { sh39_content_gate_assert(gate, false, "declared snapshot source copied with unique basename and unchanged raw SHA-256"); return false; }
            count = count + 1; sources = sources + 1; if sources > 8192 { return false; }
            project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 93 { state.cursor = state.cursor + 1; break; }
            if !project_json_take(source, state, 44) { return false; }
        }
        if count == 0 { return false; } d_put(modules, "]"); group_count = group_count + 1;
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { state.cursor = state.cursor + 1; break; }
        if !project_json_take(source, state, 44) { return false; }
    }
    project_json_skip_space(source, state); d_put(modules, "}");
    return !state.failed && state.cursor == text.byte_length(source) && group_count != 0 && modules.ok && inputs.ok;
}

unsafe bool sh39_cc_snapshot(ref Sh39ContentGate gate, text selected, text directory, ref DBuffer rewritten, ref usize sources) {
    bool explicit_snapshot = selected != ""; if selected == "" { selected = sh39_resources_join(gate.root, "compiler/selfhost/openc.project.json"); }
    text original = sh39_cc_absolute(gate.root, selected); text origin = path.directory(original);
    status made = sh28_template_create_directory(directory); text copied_sources = sh39_resources_join(directory, "source"); status source_directory = sh28_template_create_directory(copied_sources);
    DBuffer project = d_buffer_create(2097152); DBuffer modules = d_buffer_create(2097152); DBuffer inputs = d_buffer_create(4194304); DBuffer identity = d_buffer_create(65);
    bool valid = made.ok && source_directory.ok && sh39_content_gate_read(original, 2097152, project) && sh39_cc_hash(original, 2097152, identity);
    if valid { valid = sh39_cc_snapshot_modules(gate, sh39_json_field(d_buffer_text(project), "modules"), origin, directory, modules, inputs, sources); }
    JsonState state = JsonState{cursor = 0, failed = false}; text document = d_buffer_text(project); valid = valid && project_json_take(document, state, 123);
    d_put(rewritten, "{"); usize fields = 0; bool output_seen = false;
    while valid {
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { state.cursor = state.cursor + 1; break; }
        TextSpan key = project_json_string(document, state); text name = project_slice(document, key.start, key.length);
        valid = project_json_take(document, state, 58); project_json_skip_space(document, state); usize start = state.cursor; project_json_skip_value(document, state);
        text raw = project_slice(document, start, state.cursor - start); if fields != 0 { d_put(rewritten, ","); } cli_json_text(rewritten, name); d_put(rewritten, ":");
        if name == "modules" { d_put(rewritten, d_buffer_text(modules)); }
        else if name == "standard_library_directory" || name == "runtime_directory" || name == "windows_manifest" {
            DBuffer decoded = d_buffer_create(text.byte_length(raw) + 1); valid = valid && lsp_decode_json_string(raw, TextSpan{start = 0, length = text.byte_length(raw)}, decoded);
            text path = sh39_cc_absolute(origin, d_buffer_text(decoded)); valid = valid && path != "";
            if name == "windows_manifest" && d_buffer_text(decoded) != "" { text target = sh39_resources_join(directory, "windows.manifest"); valid = valid && sh39_content_gate_copy(path, target) && cli_release_files_equal(path, target); cli_json_text(rewritten, target); }
            else { cli_json_text(rewritten, path); } d_buffer_destroy(decoded);
        } else if name == "output_directory" { cli_json_text(rewritten, "build"); output_seen = true; }
        else { d_put(rewritten, raw); }
        fields = fields + 1; project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { state.cursor = state.cursor + 1; break; }
        valid = valid && project_json_take(document, state, 44);
    }
    if !output_seen { d_put(rewritten, ",\"output_directory\":\"build\""); } d_put(rewritten, "}\n"); project_json_skip_space(document, state);
    valid = valid && !state.failed && state.cursor == project.length && rewritten.ok && sources != 0;
    DBuffer provenance = d_buffer_create(6291456); d_put(provenance, "{\"path\":"); cli_json_text(provenance, original); d_put(provenance, ",\"sha256\":"); cli_json_text(provenance, d_buffer_text(identity));
    d_put(provenance, ",\"scope\":"); if explicit_snapshot { cli_json_text(provenance, "explicit candidate snapshot"); } else { cli_json_text(provenance, "current canonical project"); }
    d_put(provenance, ",\"inputs\":["); d_put(provenance, d_buffer_text(inputs)); d_put(provenance, "]}\n");
    valid = valid && provenance.ok && sh39_content_gate_write(sh39_resources_join(directory, "source-project-provenance.json"), d_buffer_text(provenance)) &&
        sh39_content_gate_write(sh39_resources_join(directory, "openc.project.json"), d_buffer_text(rewritten));
    sh39_content_gate_assert(gate, valid, "only declared compiler source inputs copied, raw hashes bound, module order/options preserved, manifest copied and provenance written");
    d_buffer_destroy(provenance); d_buffer_destroy(project); d_buffer_destroy(modules); d_buffer_destroy(inputs); d_buffer_destroy(identity); return valid;
}

unsafe bool sh39_cc_mutate(text filename, text old, text replacement) {
    DBuffer raw = d_buffer_create(1048576); DBuffer normalized = d_buffer_create(1048576); DBuffer changed = d_buffer_create(2097152);
    bool valid = sh39_content_gate_read(filename, 1048576, raw) && sh39_resources_normalize(raw, normalized) && sh39_cc_replace(d_buffer_text(normalized), old, replacement, changed) && sh39_content_gate_write(filename, d_buffer_text(changed));
    d_buffer_destroy(raw); d_buffer_destroy(normalized); d_buffer_destroy(changed); return valid;
}

unsafe bool sh39_cc_compiler_build(ref Sh39ContentGate gate, text tool, text project, text output, bool no_cache, ref DBuffer timings, ref DBuffer hash) {
    DBuffer timing_name = d_buffer_create(32768); d_put(timing_name, output); d_put(timing_name, ".json");
    DBuffer command = d_buffer_create(65536); native_put_quoted(command, tool); d_put(command, " build");
    sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", output); sh39_content_gate_named(command, "--timings=", d_buffer_text(timing_name)); if no_cache { d_put(command, " --no-cache"); }
    bool built = sh39_cc_execute(gate, command, 0, 120000, "", false) && sh39_cc_image_hash(output, hash) && sh39_content_gate_read(d_buffer_text(timing_name), 2097152, timings);
    sh39_content_gate_assert(gate, built, "actual compiler build and complete image/timing artifacts observed"); d_buffer_destroy(command); d_buffer_destroy(timing_name); return built;
}

unsafe bool sh39_cc_fault_chain(ref Sh39ContentGate gate, text project, text prefix, bool no_cache, ref text current, ref DBuffer fixed_hash) {
    current = gate.compiler; DBuffer previous = d_buffer_create(65); bool valid = true; usize generation = 1;
    while valid && generation <= 3 {
        DBuffer basename = d_buffer_create(1024); d_put(basename, prefix); d_put_usize(basename, generation); d_put(basename, ".exe");
        text target = sh39_resources_join(gate.output, d_buffer_text(basename)); DBuffer timings = d_buffer_create(2097152); DBuffer digest = d_buffer_create(65);
        valid = sh39_cc_compiler_build(gate, current, project, target, no_cache, timings, digest);
        if generation == 2 { d_put(previous, d_buffer_text(digest)); }
        if generation == 3 { valid = valid && d_buffer_text(previous) == d_buffer_text(digest); d_put(fixed_hash, d_buffer_text(digest)); }
        current = target; d_buffer_destroy(basename); d_buffer_destroy(timings); d_buffer_destroy(digest); generation = generation + 1;
    }
    sh39_content_gate_assert(gate, valid && generation == 4 && fixed_hash.length == 64, "three actual fault compiler generations close stage2 SHA-256 exactly to stage3");
    d_buffer_destroy(previous); return valid && generation == 4 && fixed_hash.ok;
}
