import system.file;
import system.memory;
import system.text;

unsafe bool sh39_gate_imports(text source, ref Sh39ReferenceGateNames pending, bool safe_only) {
    Sh39MetadataUnit unit = sh39_unit_create(source); bool ok = unit.ok;
    usize token = 0;
    while ok && safe_only && token < unit.tokens.length {
        if sh39_commands_token(unit, token, "unsafe") || sh39_commands_token(unit, token, "external") { ok = false; }
        token = token + 1;
    }
    PackedBuffer imports = PackedBuffer{length = 0, capacity = unit.tokens.length + 1};
    ptr byte data = memory.alloc(imports.capacity * record_stride());
    if ok { project_record_imports(d_buffer_text(unit.source), unit.token_data, unit.tokens, 0, 0, 0, data, imports); }
    usize index = 0;
    while ok && index < imports.length {
        usize start = read_record_field(data, index, 3); usize length = read_record_field(data, index, 4);
        DBuffer name = d_buffer_create(length + 1); sh39_ref_compact(text.from_utf8(unit.source.data + start, length), name);
        ok = name.ok && sh39_module_name(d_buffer_text(name)) && sh39_gate_name_add(pending, d_buffer_text(name));
        d_buffer_destroy(name); index = index + 1;
    }
    memory.free(data); sh39_unit_destroy(unit); return ok;
}

unsafe bool sh39_gate_project(ref Sh39ReferenceGate gate, text source_path, text authored, text directory, bool script_prelude) {
    bool ok = sh39_gate_bind(gate, "standard_library/openc.project.json");
    DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, "standard_library/openc.project.json"), 131072);
    Sh39ReferenceJson sdk = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    usize modules = sh39_jfield(sdk, 0, "modules");
    Sh39ReferenceGateNames pending = sh39_gate_names_create(); Sh39ReferenceGateNames selected = sh39_gate_names_create();
    text[6] base = {"system.io", "system.file", "system.memory", "system.path", "system.process", "system.text"}; usize index = 0;
    while index < 6 { ok = sh39_gate_name_add(pending, base[index]) && ok; index = index + 1; }
    if script_prelude { ok = sh39_gate_name_add(pending, "system.script") && ok; }
    ok = ok && sdk.ok && sh39_gate_imports(authored, pending, false);
    DBuffer project = d_buffer_create(262144); d_put(project, "{\"name\":\"retained-reference-program\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[");
    sh39_json_text(project, "main.p"); d_put(project, "]"); index = 0;
    while ok && index < pending.records.length {
        text module = sh39_gate_name(pending, index); index = index + 1;
        if sh39_gate_name_find(selected, module) < selected.records.length { continue; }
        if module == "windows.raw.foundation" || module == "windows.raw.window" { continue; }
        ok = sh39_gate_name_add(selected, module); usize files = sh39_jfield(sdk, modules, module);
        ok = ok && sh39_jkind(sdk, files, 2) && sh39_jcount(sdk, files) != 0;
        d_put(project, ","); sh39_json_text(project, module); d_put(project, ":["); usize source_index = 0;
        while ok && source_index < sh39_jcount(sdk, files) {
            text relative = sh39_jstr(sdk, sh39_jat(sdk, files, source_index));
            text logical = text.concat("standard_library/", relative);
            ok = sh39_relative_path(relative) && sh39_gate_bind(gate, logical);
            DBuffer dependency = sh39_gate_read(sh39_reference_path(gate.root, logical), 4194304);
            ok = ok && dependency.ok && sh39_gate_imports(d_buffer_text(dependency), pending, false);
            if source_index != 0 { d_put(project, ","); } sh39_json_text(project, text.concat("@openc/", logical));
            d_buffer_destroy(dependency); source_index = source_index + 1;
        }
        d_put(project, "]");
    }
    d_put(project, "}}\n"); ok = ok && sdk.ok && project.ok && sh39_gate_write(sh39_reference_path(directory, "openc.project.json"), d_buffer_text(project));
    d_buffer_destroy(project); sh39_jdestroy(sdk); sh39_gate_names_destroy(pending); sh39_gate_names_destroy(selected); return ok;
}

unsafe bool sh39_gate_prepare(ref Sh39ReferenceGate gate, text id, text relative, text supplied,
    bool safe_only, bool script_prelude, bool script_execution, bool native_script, ref DBuffer invocation) {
    text directory = sh39_reference_path(gate.output, id);
    bool ok = sh39_relative_path(id) && sh39_links_attributes(directory) == 4294967295 && cli_release_ensure_directory(directory);
    DBuffer raw = d_buffer_create(4194304); DBuffer authored = d_buffer_create(4194304);
    if relative != "" {
        ok = ok && sh39_gate_bind(gate, relative) && sh39_ref_read(gate.root, relative, 4194304, raw);
    } else { d_put(raw, supplied); }
    ok = ok && raw.ok && sh39_ref_normalize(raw, authored); d_buffer_destroy(raw);
    Sh39ReferenceGateNames imports = sh39_gate_names_create();
    ok = ok && sh39_gate_imports(d_buffer_text(authored), imports, safe_only); sh39_gate_names_destroy(imports);
    bool script_source = script_execution || native_script;
    DBuffer prepared = d_buffer_create(authored.length + 64); d_put(prepared, d_buffer_text(authored));
    if script_source { sh39_ref_trim(prepared); d_put(prepared, "\nunsafe { process.exit(main()); }\n"); }
    text filename = sh39_reference_path(directory, "main.p");
    ok = ok && prepared.ok && sh39_gate_write(filename, d_buffer_text(prepared)) &&
        sh39_gate_project(gate, filename, d_buffer_text(authored), directory, script_prelude);
    DBuffer source_sha = d_buffer_create(64); sh39_sha_text(d_buffer_text(prepared), source_sha);
    bool prepared_row = sh39_gate_row_begin(gate, text.concat(id, ":prepare"), ok);
    d_put(gate.rows, ",\"prepared_source\":"); sh39_json_text(gate.rows, filename); d_put(gate.rows, ",\"prepared_source_sha256\":"); sh39_json_text(gate.rows, d_buffer_text(source_sha)); d_put(gate.rows, "}");
    d_buffer_destroy(source_sha); d_buffer_destroy(prepared); d_buffer_destroy(authored);
    if !prepared_row { return false; }
    if script_execution {
        native_put_quoted(invocation, gate.compiler); d_put(invocation, " script"); sh39_gate_arg(invocation, filename); d_put(invocation, " --"); return invocation.ok;
    }
    text binary = sh39_reference_path(directory, "program.exe"); DBuffer command = d_buffer_create(32768);
    native_put_quoted(command, gate.compiler); d_put(command, " build");
    if native_script { d_put(command, " --script"); sh39_gate_arg(command, filename); }
    else { sh39_gate_named(command, "--project=", sh39_reference_path(directory, "openc.project.json")); }
    sh39_gate_named(command, "--output=", binary); d_put(command, " --no-cache");
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    ok = sh39_gate_run(gate, text.concat(id, ":build"), command, directory, "", 0, 180000, output, errors) && sh39_links_attributes(binary) != 4294967295;
    if native_script { ok = ok && output.length == 0 && errors.length == 0; }
    sh39_gate_assert(gate, text.concat(id, ":artifact-required"), ok);
    d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors);
    if ok { native_put_quoted(invocation, binary); } return ok && invocation.ok;
}

unsafe bool sh39_gate_path_equivalent(text first, text second) {
    usize first_length = text.byte_length(first); usize second_length = text.byte_length(second);
    while first_length > 3 && (byte_at_or_zero(first, first_length - 1) == 47 || byte_at_or_zero(first, first_length - 1) == 92) { first_length = first_length - 1; }
    while second_length > 3 && (byte_at_or_zero(second, second_length - 1) == 47 || byte_at_or_zero(second, second_length - 1) == 92) { second_length = second_length - 1; }
    if first_length != second_length { return false; } usize index = 0;
    while index < first_length {
        u8 left = byte_at_or_zero(first, index); u8 right = byte_at_or_zero(second, index);
        if left == 92 { left = 47; } if right == 92 { right = 47; }
        if left >= 65 && left <= 90 { left = left + 32; } if right >= 65 && right <= 90 { right = right + 32; }
        if left != right { return false; } index = index + 1;
    }
    return true;
}

unsafe bool sh39_gate_file_equals(text filename, text expected) {
    DBuffer bytes = sh39_gate_read(filename, 4194304); bool ok = sh39_gate_text_equal(bytes, expected); d_buffer_destroy(bytes); return ok;
}
