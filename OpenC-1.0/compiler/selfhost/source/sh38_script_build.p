import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh38ScriptLocation { bool mapped; usize start; usize length; }
struct Sh38SourceLocation {
    bool valid;
    bool expanded;
    text path;
    text source;
    usize start;
    usize length;
    usize line;
    usize column;
}
struct Sh38ScriptFiles {
    ptr byte host;
    text directory;
    text project;
    text script;
    text launcher;
    text map;
    text program;
    text record;
}

unsafe void sh38_script_files_cleanup(ptr byte owner) {
    ref Sh38ScriptFiles files = *reinterpret(ptr Sh38ScriptFiles, owner);
    ref Sh28Host host = *reinterpret(ptr Sh28Host, files.host);
    sh28_cli_remove(host, files.record, false);
    sh28_cli_remove(host, files.program, false);
    sh28_cli_remove(host, files.map, false);
    sh28_cli_remove(host, files.launcher, false);
    sh28_cli_remove(host, files.script, false);
    sh28_cli_remove(host, files.project, false);
    sh28_cli_remove(host, files.directory, true);
}

unsafe Sh38ScriptLocation sh38_script_source_map(text generated_path, text generated_source,
    usize start, usize length, ref DBuffer original_path, ref DBuffer original_source) {
    Sh38ScriptLocation absent = Sh38ScriptLocation{mapped = false, start = 0, length = 0};
    if !starts_with_ascii(generated_source, 0, "// openc-sh38-script-entry-v1\n") { return absent; }
    DBuffer name = d_buffer_create(text.byte_length(generated_path) + 32);
    ptr byte name_owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(name_owner);
    d_put(name, generated_path); d_put(name, ".sh38-map");
    if !name.ok { return absent; }
    ptr byte bytes_data; usize bytes_length;
    status loaded = file.read_bytes_raw(d_buffer_text(name), out bytes_data, out bytes_length);
    if !loaded.ok { return absent; } scope memory.free(bytes_data);
    if bytes_length < 40 || bytes_length > 1048576 || text.from_utf8(bytes_data, 8) != "OCS38MAP" { return absent; }
    usize path_length = read_usize(bytes_data, 8);
    usize source_length = read_usize(bytes_data, 16);
    usize generated_length = read_usize(bytes_data, 24);
    usize fragments = read_usize(bytes_data, 32);
    if path_length == 0 || path_length > 32768 || source_length > 65536 || generated_length > 131584 || fragments > 16384 { return absent; }
    usize records = 40 + path_length + source_length + generated_length;
    if records + fragments * 24 != bytes_length || generated_length != text.byte_length(generated_source) { return absent; }
    text original = text.from_utf8(bytes_data + 40 + path_length, source_length);
    text generated = text.from_utf8(bytes_data + 40 + path_length + source_length, generated_length);
    if generated != generated_source || start > generated_length { return absent; }
    usize index = 0;
    while index < fragments {
        usize offset = records + index * 24;
        usize generated_start = read_usize(bytes_data, offset);
        usize original_start = read_usize(bytes_data, offset + 8);
        usize fragment_length = read_usize(bytes_data, offset + 16);
        if generated_start > generated_length || fragment_length > generated_length - generated_start ||
            original_start > source_length || fragment_length > source_length - original_start { return absent; }
        if start >= generated_start && start - generated_start < fragment_length {
            if project_slice(generated_source, generated_start, fragment_length) != project_slice(original, original_start, fragment_length) { return absent; }
            if original_path.data == null || original_source.data == null || original_path.capacity < path_length || original_source.capacity < source_length { return absent; }
            original_path.length = 0; original_path.ok = true; original_source.length = 0; original_source.ok = true;
            d_put(original_path, text.from_utf8(bytes_data + 40, path_length)); d_put(original_source, original);
            usize relative = start - generated_start;
            usize mapped_length = length;
            if mapped_length > fragment_length - relative { mapped_length = fragment_length - relative; }
            return Sh38ScriptLocation{mapped = original_path.ok && original_source.ok, start = original_start + relative, length = mapped_length};
        }
        index = index + 1;
    }
    return absent;
}

unsafe Sh38SourceLocation sh38_source_location(ref IrContext context, usize source_record,
    usize start, usize length, ref DBuffer original_path, ref DBuffer original_source) {
    Sh38SourceLocation result = Sh38SourceLocation{valid = false, expanded = false,
        path = "", source = "", start = start, length = length, line = 1, column = 1};
    if source_record >= c_project_source_count(context) { return result; }
    text source = context.source;
    if source_record != context.source_record || text.byte_length(source) == 0 {
        text loaded_source;
        status loaded = project_read_source_record(context.project_source, context.project_root,
            context.source_data, source_record, out loaded_source);
        if !loaded.ok { return result; }
        source = loaded_source;
    }
    text source_path = project_source_record_path(context.project_source, context.project_root, context.source_data, source_record);
    Sh38ScriptLocation mapped = sh38_script_source_map(source_path, source, start, length, original_path, original_source);
    if mapped.mapped {
        result.expanded = true;
        source_path = d_buffer_text(original_path); source = d_buffer_text(original_source);
        start = mapped.start; length = mapped.length;
    }
    if start > text.byte_length(source) { return result; }
    if length > text.byte_length(source) - start { length = text.byte_length(source) - start; }
    SourcePosition position = position_at(source, start);
    result.valid = true; result.path = source_path; result.source = source;
    result.start = start; result.length = length; result.line = position.line; result.column = position.column;
    return result;
}

unsafe Sh38SourceLocation sh38_instruction_location(ref IrContext context, usize instruction,
    ref DBuffer original_path, ref DBuffer original_source) {
    if instruction >= context.instructions.length {
        return Sh38SourceLocation{valid = false, expanded = false, path = "", source = "",
            start = 0, length = 0, line = 1, column = 1};
    }
    usize span = read_record_field(context.instruction_data, instruction, 4);
    return sh38_source_location(context, context.source_record,
        resolution_span_start(span), resolution_span_length(span), original_path, original_source);
}

unsafe void sh38_source_location_label(ref DBuffer output, Sh38SourceLocation location) {
    if !location.valid { return; }
    d_put(output, location.path); d_put(output, ":"); d_put_usize(output, location.line);
    d_put(output, ":"); d_put_usize(output, location.column);
}

unsafe bool sh38_native_unresolved_target(ref IrContext context, usize target) {
    if target >= context.symbols.length || read_record_field(context.symbol_data, target, 0) != resolution_symbol_function() { return false; }
    DBuffer original_path = d_buffer_create(32768); ptr byte path_owner = reinterpret(ptr byte, &original_path); scope d_buffer_destroy_owner(path_owner);
    DBuffer original_source = d_buffer_create(65536); ptr byte source_owner = reinterpret(ptr byte, &original_source); scope d_buffer_destroy_owner(source_owner);
    usize source_record = read_record_field(context.symbol_data, target, 1);
    usize start = read_record_field(context.symbol_data, target, 2);
    usize length = read_record_field(context.symbol_data, target, 3);
    Sh38SourceLocation location = sh38_source_location(context, source_record, start, length, original_path, original_source);
    if !location.valid { return false; }
    DBuffer message = d_buffer_create(65536); ptr byte message_owner = reinterpret(ptr byte, &message); scope d_buffer_destroy_owner(message_owner);
    d_put(message, "error[OPENC-NATIVE-LINK] "); sh38_source_location_label(message, location);
    d_put(message, ": native target '"); d_put(message, project_slice(location.source, location.start, location.length));
    d_put(message, "' is unavailable in this build; check its declaration, external symbol and supported native ABI/imports");
    sh38_diagnostic_excerpt(message, location.source, location.start, location.length); d_put(message, "\n");
    if message.ok { io.error(d_buffer_text(message)); }
    return message.ok;
}

text sh38_flow_rule_message(usize rule) {
    if rule == flow_rule_safe_init() { return "value may be uninitialized on this path; initialize it before reading"; }
    if rule == flow_rule_status_duplicate() { return "status field is initialized more than once"; }
    if rule == flow_rule_status_code() { return "status code must be a valid integer value"; }
    if rule == flow_rule_out_status() { return "check the returned status before reading an out value"; }
    if rule == flow_rule_out_carrier() { return "out values must be carried by the returned status"; }
    if rule == flow_rule_out_function_status() { return "a function with out parameters must return status"; }
    if rule == flow_rule_out_return() { return "initialize every out parameter exactly once on a successful return path, or forward matching out parameters directly"; }
    if rule == flow_rule_own_exit() { return "owned value is still live at function exit; transfer or destroy it"; }
    if rule == flow_rule_own_overwrite() { return "cannot overwrite a live owned value"; }
    if rule == flow_rule_resource_duplicate_owner() { return "resource already has an owner"; }
    if rule == flow_rule_scope_owner_state() { return "scope cleanup requires a live owned value"; }
    if rule == flow_rule_own_cleanup_reserved() { return "owned value is reserved for scope cleanup"; }
    if rule == flow_rule_own_double_discharge() { return "owned value is transferred or destroyed more than once"; }
    if rule == flow_rule_own_use_destroy() || rule == flow_rule_lifetime_use_destroy() { return "value is used after destruction"; }
    if rule == flow_rule_own_use_move() { return "value is used after ownership transfer"; }
    if rule == flow_rule_borrow_move() { return "cannot transfer ownership while a borrow is live"; }
    if rule == flow_rule_borrow_conflict() { return "borrow conflicts with another live access"; }
    if rule == flow_rule_scope_action() { return "scope cleanup requires a supported direct call"; }
    if rule == flow_rule_scope_nofail() { return "scope cleanup must not fail"; }
    if rule == flow_rule_pointer_onepast() { return "one-past pointer must not be dereferenced"; }
    if rule == flow_rule_pointer_address() { return "pointer address operation requires an explicit unsafe block"; }
    if rule == flow_rule_pointer_deref() { return "pointer dereference requires an explicit unsafe block"; }
    if rule == flow_rule_pointer_arithmetic() { return "pointer arithmetic requires an explicit unsafe block"; }
    if rule == flow_rule_reinterpret() { return "reinterpretation requires an explicit unsafe block"; }
    if rule == flow_rule_unsafe_required() { return "operation requires an explicit unsafe block"; }
    if rule == flow_rule_unsafe_call() { return acceptance_reason_message("unsafe_call"); }
    if rule == flow_rule_cleanup_ref() { return "cleanup reference does not identify a live value"; }
    return "source does not satisfy the required flow or lifetime rule";
}

unsafe void sh38_native_flow_diagnostics(text project, text root, ptr byte sources, usize source_count,
    ptr byte errors, PackedBuffer records) {
    DBuffer original_path = d_buffer_create(32768); ptr byte path_owner = reinterpret(ptr byte, &original_path); scope d_buffer_destroy_owner(path_owner);
    DBuffer original_source = d_buffer_create(65536); ptr byte source_owner = reinterpret(ptr byte, &original_source); scope d_buffer_destroy_owner(source_owner);
    DBuffer message = d_buffer_create(65536); ptr byte message_owner = reinterpret(ptr byte, &message); scope d_buffer_destroy_owner(message_owner);
    usize index = 0; usize emitted = 0;
    while index < records.length && emitted < 16 {
        text rule = flow_rule_text(read_record_field(errors, index, 3));
        usize source_record = read_record_field(errors, index, 0);
        if source_record < source_count {
            text source;
            status loaded = project_read_source_record(project, root, sources, source_record, out source);
            if loaded.ok {
                text source_path = project_source_record_path(project, root, sources, source_record);
                usize start = read_record_field(errors, index, 1); usize length = read_record_field(errors, index, 2);
                Sh38ScriptLocation mapped = sh38_script_source_map(source_path, source, start, length, original_path, original_source);
                if mapped.mapped {
                    source_path = d_buffer_text(original_path); source = d_buffer_text(original_source);
                    start = mapped.start; length = mapped.length;
                }
                if start <= text.byte_length(source) {
                    if length > text.byte_length(source) - start { length = text.byte_length(source) - start; }
                    SourcePosition position = position_at(source, start);
                    message.length = 0; message.ok = message.data != null;
                    d_put(message, "error["); d_put(message, rule); d_put(message, "] "); d_put(message, source_path);
                    d_put(message, ":"); d_put_usize(message, position.line); d_put(message, ":"); d_put_usize(message, position.column);
                    d_put(message, ": "); d_put(message, sh38_flow_rule_message(read_record_field(errors, index, 3)));
                    sh38_diagnostic_excerpt(message, source, start, length); d_put(message, "\n");
                    if message.ok { io.error(d_buffer_text(message)); }
                    emitted = emitted + 1;
                }
            }
        }
        index = index + 1;
    }
}

unsafe bool sh38_script_prelude_available(ref Sh28Session session) {
    if text.byte_length(session.module_project_path) == 0 { return true; }
    text project;
    status loaded = file.read_text_cached(session.module_project_path, out project);
    if !loaded.ok { return true; }
    ptr byte module_data = memory.alloc(64 * record_stride()); ptr byte source_data = memory.alloc(128 * record_stride());
    scope memory.free(module_data); scope memory.free(source_data);
    if module_data == null || source_data == null { return false; }
    PackedBuffer modules = PackedBuffer{length = 0, capacity = 64};
    PackedBuffer sources = PackedBuffer{length = 0, capacity = 128};
    if !project_parse_json(project, module_data, modules, source_data, sources) { return true; }
    if project_find_module(project, module_data, modules, "system.script") >= 0 { return true; }
    usize index = 0;
    while index < 6 {
        text name = "system.file";
        if index == 1 { name = "system.io"; }
        else if index == 2 { name = "system.memory"; }
        else if index == 3 { name = "system.path"; }
        else if index == 4 { name = "system.process"; }
        else if index == 5 { name = "system.text"; }
        i32 found = project_find_module(project, module_data, modules, name);
        if found < 0 || read_record_field(module_data, cast(usize, found), 3) != 0 { return true; }
        index = index + 1;
    }
    return false;
}

unsafe void sh38_script_header(ref DBuffer output, bool friendly_prelude) {
    d_put(output, "import system.io; import system.text; import system.memory; import system.path; import system.process; import system.file;\n");
    if friendly_prelude { d_put(output, "import system.script;\n"); }
    else { d_put(output, "                     \n"); }
}

text sh38_script_prelude_unavailable() {
    return "\nnote: the friendly scripting prelude is unavailable in this explicit legacy builtin-provider profile; use qualified io.* calls or select the typed SDK\n";
}

unsafe bool sh38_script_generate(ref Sh28Session session, text original_path, ref DBuffer generated, ref DBuffer mapping) {
    return sh38_script_generate_mode(session, original_path, sh38_script_prelude_available(session), generated, mapping);
}

unsafe bool sh38_script_generate_mode(ref Sh28Session session, text original_path, bool friendly_prelude,
    ref DBuffer generated, ref DBuffer mapping) {
    d_put(generated, "// openc-sh38-script-entry-v1\n");
    sh38_script_header(generated, friendly_prelude);
    usize declaration_start = generated.length;
    d_put(generated, d_buffer_text(session.pending_declarations));
    d_put(generated, "export void __openc_sh38_script_entry() {\n");
    usize statement_start = generated.length;
    d_put(generated, d_buffer_text(session.pending_statements));
    d_put(generated, "}\n");
    d_put(mapping, "OCS38MAP");
    pe32_put_u64(mapping, cast(u64, text.byte_length(original_path)));
    pe32_put_u64(mapping, cast(u64, session.cell_source.length));
    pe32_put_u64(mapping, cast(u64, generated.length));
    pe32_put_u64(mapping, cast(u64, session.cell_fragment_count));
    d_put(mapping, original_path); d_put(mapping, d_buffer_text(session.cell_source)); d_put(mapping, d_buffer_text(generated));
    usize fragment = 0;
    while fragment < session.cell_fragment_count {
        usize base = declaration_start;
        if read_record_field(session.cell_fragments, fragment, 0) == 1 { base = statement_start; }
        pe32_put_u64(mapping, cast(u64, base + read_record_field(session.cell_fragments, fragment, 1)));
        pe32_put_u64(mapping, cast(u64, read_record_field(session.cell_fragments, fragment, 3)));
        pe32_put_u64(mapping, cast(u64, read_record_field(session.cell_fragments, fragment, 4)));
        fragment = fragment + 1;
    }
    return generated.ok && mapping.ok;
}

unsafe text sh38_script_tooling_path(text project) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(project, state, 123) { return ""; }
    bool seen = false; text result = "";
    project_json_skip_space(project, state);
    if byte_at_or_zero(project, state.cursor) == 125 { return ""; }
    while !state.failed {
        TextSpan key = project_json_string(project, state);
        if !project_json_take(project, state, 58) { return ""; }
        if span_equals_ascii(project, key.start, key.length, "_openc_tooling_script_entry_v1") {
            if seen { return ""; }
            seen = true;
            TextSpan value = project_json_string(project, state);
            result = project_slice(project, value.start, value.length);
        } else { project_json_skip_value(project, state); }
        project_json_skip_space(project, state);
        u8 delimiter = byte_at_or_zero(project, state.cursor);
        if delimiter == 125 { state.cursor = state.cursor + 1; break; }
        if delimiter != 44 { return ""; }
        state.cursor = state.cursor + 1;
    }
    project_json_skip_space(project, state);
    if state.failed || state.cursor != text.byte_length(project) { return ""; }
    return result;
}

unsafe usize sh38_script_tooling_entry(ref IrContext context) {
    if !starts_with_ascii(context.source, 0, "// openc-sh38-script-entry-v1\n") { return 0; }
    text declared_path = sh38_script_tooling_path(context.project_source);
    if text.byte_length(declared_path) == 0 { return 0; }
    text source_path = project_source_record_path(context.project_source, context.project_root, context.source_data, context.source_record);
    if !sh28_eval_modules_same_path(declared_path, source_path) { return 0; }
    DBuffer map_path = d_buffer_create(text.byte_length(source_path) + 32);
    ptr byte path_owner = reinterpret(ptr byte, &map_path); scope d_buffer_destroy_owner(path_owner);
    d_put(map_path, source_path); d_put(map_path, ".sh38-map");
    if !map_path.ok { return 0; }
    ptr byte data; usize length;
    status loaded = file.read_bytes_raw(d_buffer_text(map_path), out data, out length);
    if !loaded.ok { return 0; } scope memory.free(data);
    if length < 40 || length > 1048576 || text.from_utf8(data, 8) != "OCS38MAP" { return 0; }
    usize path_length = read_usize(data, 8); usize original_length = read_usize(data, 16);
    usize generated_length = read_usize(data, 24); usize fragments = read_usize(data, 32);
    if path_length == 0 || path_length > 32768 || original_length > 65536 || generated_length > 131584 || fragments > 16384 ||
        40 + path_length + original_length + generated_length + fragments * 24 != length { return 0; }
    text original_path = text.from_utf8(data + 40, path_length);
    text original = text.from_utf8(data + 40 + path_length, original_length);
    text mapped_source = text.from_utf8(data + 40 + path_length + original_length, generated_length);
    if mapped_source != context.source { return 0; }
    Sh28Session session = sh28_session_create();
    bool valid = session.valid && sh28_script_parse(session, original, false);
    DBuffer generated = d_buffer_create(131584); ptr byte generated_owner = reinterpret(ptr byte, &generated); scope d_buffer_destroy_owner(generated_owner);
    DBuffer mapping = d_buffer_create(1048576); ptr byte mapping_owner = reinterpret(ptr byte, &mapping); scope d_buffer_destroy_owner(mapping_owner);
    if valid {
        valid = sh38_script_generate_mode(session, original_path, true, generated, mapping) &&
            d_buffer_text(generated) == context.source && d_buffer_text(mapping) == text.from_utf8(data, length);
        if !valid {
            generated.length = 0; generated.ok = generated.data != null; mapping.length = 0; mapping.ok = mapping.data != null;
            valid = sh38_script_generate_mode(session, original_path, false, generated, mapping) &&
                d_buffer_text(generated) == context.source && d_buffer_text(mapping) == text.from_utf8(data, length);
        }
    }
    sh28_session_destroy(session);
    if !valid { return 0; }
    usize selected = 0; usize symbol = 0;
    while symbol < context.symbols.length {
        if read_record_field(context.symbol_data, symbol, 0) == resolution_symbol_function() &&
            read_record_field(context.symbol_data, symbol, 1) == context.source_record &&
            d_symbol_name_is(context, symbol, "__openc_sh38_script_entry") {
            if selected != 0 { return 0; }
            selected = symbol + 1;
        }
        symbol = symbol + 1;
    }
    return selected;
}

unsafe bool sh38_native_sdk_available(text name) {
    usize library = 0;
    while library < sh28_content_module_count() {
        if sh28_content_module_name(library) == name { return true; }
        library = library + 1;
    }
    return false;
}

unsafe bool sh38_native_sdk_append(ref DBuffer manifest, text name) {
    if !sh38_native_sdk_available(name) { return true; }
    if manifest.length < 2 { return false; }
    manifest.length = manifest.length - 2;
    d_put(manifest, ","); cli_json_text(manifest, name); d_put(manifest, ":[");
    usize index = 0;
    while index < sh28_content_module_source_count(name) {
        if index != 0 { d_put(manifest, ","); }
        cli_json_text(manifest, sh28_content_module_source_path(name, index));
        index = index + 1;
    }
    d_put(manifest, "]}}");
    return manifest.ok;
}

unsafe bool sh38_native_sdk_closure(ref DBuffer manifest) {
    ptr byte module_data = memory.alloc(512 * record_stride()); ptr byte source_data = memory.alloc(512 * record_stride());
    scope memory.free(module_data); scope memory.free(source_data);
    if module_data == null || source_data == null || !manifest.ok { return false; }
    PackedBuffer modules = PackedBuffer{length = 0, capacity = 512};
    PackedBuffer sources = PackedBuffer{length = 0, capacity = 512};
    if !project_parse_json(d_buffer_text(manifest), module_data, modules, source_data, sources) { return false; }
    if project_find_module(d_buffer_text(manifest), module_data, modules, "system.text") < 0 {
        if !sh38_native_sdk_append(manifest, "system.text") || !project_parse_json(d_buffer_text(manifest), module_data, modules, source_data, sources) { return false; }
    }
    usize source_record = 0;
    while source_record < sources.length {
        text source;
        status loaded = project_read_source_record(d_buffer_text(manifest), "", source_data, source_record, out source);
        if loaded.ok {
            usize length = text.byte_length(source);
            PackedBuffer tokens = PackedBuffer{length = 0, capacity = length + 2};
            PackedBuffer diagnostics = PackedBuffer{length = 0, capacity = 16};
            ptr byte token_data = memory.alloc(tokens.capacity * record_stride());
            ptr byte diagnostic_data = memory.alloc(diagnostics.capacity * record_stride());
            if token_data == null || diagnostic_data == null { memory.free(token_data); memory.free(diagnostic_data); return false; }
            lex_source(source, token_data, tokens, diagnostic_data, diagnostics);
            PackedBuffer imports = PackedBuffer{length = 0, capacity = tokens.length + 1};
            ptr byte import_data = memory.alloc(imports.capacity * record_stride());
            if import_data == null { memory.free(token_data); memory.free(diagnostic_data); return false; }
            project_record_imports(source, token_data, tokens, 0, 0, source_record, import_data, imports);
            usize index = 0;
            bool valid = true;
            while index < imports.length && valid {
                text name = project_import_text(source, import_data, index);
                if project_find_module(d_buffer_text(manifest), module_data, modules, name) < 0 {
                    valid = sh38_native_sdk_append(manifest, name) && project_parse_json(d_buffer_text(manifest), module_data, modules, source_data, sources);
                }
                index = index + 1;
            }
            memory.free(import_data); memory.free(token_data); memory.free(diagnostic_data);
            if !valid { return false; }
        }
        source_record = source_record + 1;
    }
    return manifest.ok;
}

unsafe bool sh38_script_manifest(ref Sh28Session session, text script_path, text launcher_path,
    ref DBuffer manifest, ref DBuffer launcher) {
    Sh28EvalModules state = Sh28EvalModules{manifest = d_buffer_create(262144), owned_sources = null,
        parsed = null, source_modules = null, edges = null, source_count = 0, node_count = 0, source_bytes = 0};
    ptr byte state_owner = reinterpret(ptr byte, &state.manifest); scope d_buffer_destroy_owner(state_owner);
    if state.manifest.data == null || !sh28_eval_modules_manifest(session, state) { return false; }
    ptr byte module_data = memory.alloc(64 * record_stride()); ptr byte source_data = memory.alloc(128 * record_stride());
    scope memory.free(module_data); scope memory.free(source_data);
    if module_data == null || source_data == null { return false; }
    PackedBuffer modules = PackedBuffer{length = 0, capacity = 64};
    PackedBuffer sources = PackedBuffer{length = 0, capacity = 128};
    text original = d_buffer_text(state.manifest);
    if !project_parse_json(original, module_data, modules, source_data, sources) || modules.length == 0 || sources.length == 0 { return false; }
    DBuffer entry_module = d_buffer_create(128); ptr byte entry_owner = reinterpret(ptr byte, &entry_module); scope d_buffer_destroy_owner(entry_owner);
    usize attempt = 0;
    while attempt < 64 {
        entry_module.length = 0; d_put(entry_module, "$openc.sh38.entry"); d_put_usize(entry_module, attempt);
        if project_find_module(original, module_data, modules, d_buffer_text(entry_module)) < 0 { break; }
        attempt = attempt + 1;
    }
    if attempt == 64 { return false; }
    text root_name = project_slice(original, read_record_field(module_data, 0, 0), read_record_field(module_data, 0, 1));
    d_put(launcher, "import "); d_put(launcher, root_name); d_put(launcher, ";\ni32 main() { ");
    d_put(launcher, root_name); d_put(launcher, ".__openc_sh38_script_entry(); return 0; }\n");
    d_put(manifest, "{\"name\":\"sh38-script\",\"edition\":\"OpenC 1.0\",\"profile\":");
    cli_json_text(manifest, sh28_project_profile(original));
    d_put(manifest, ",\"target\":\"windows-x86_64\",\"subsystem\":\"console\",\"_openc_tooling_script_entry_v1\":");
    sh28_eval_modules_json_path(manifest, script_path);
    d_put(manifest, ",\"modules\":{");
    cli_json_text(manifest, d_buffer_text(entry_module)); d_put(manifest, ":["); sh28_eval_modules_json_path(manifest, launcher_path); d_put(manifest, "]");
    usize module = 0;
    while module < modules.length {
        text name = project_slice(original, read_record_field(module_data, module, 0), read_record_field(module_data, module, 1));
        d_put(manifest, ","); cli_json_text(manifest, name); d_put(manifest, ":[");
        usize first = read_record_field(module_data, module, 2); usize count = read_record_field(module_data, module, 3);
        usize index = 0;
        while index < count {
            if index != 0 { d_put(manifest, ","); }
            text source = project_source_record_path(original, "", source_data, first + index);
            if module == 0 && index == 0 { source = script_path; }
            sh28_eval_modules_json_path(manifest, source); index = index + 1;
        }
        d_put(manifest, "]"); module = module + 1;
    }
    d_put(manifest, "}}");
    return manifest.ok && launcher.ok;
}

unsafe void sh38_script_parse_diagnostic(ref Sh28Session session, text source_path) {
    text diagnostic = sh28_session_diagnostic(session);
    usize at = 0;
    usize original_start = 0;
    while at < text.byte_length(diagnostic) {
        if starts_with_ascii(diagnostic, at, " byte=") {
            usize first = at + 6; usize last = first;
            while last < text.byte_length(diagnostic) && byte_at_or_zero(diagnostic, last) >= 48 && byte_at_or_zero(diagnostic, last) <= 57 { last = last + 1; }
            original_start = native_parse_usize(project_slice(diagnostic, first, last - first)); break;
        }
        at = at + 1;
    }
    SourcePosition position = position_at(d_buffer_text(session.cell_source), original_start);
    DBuffer message = d_buffer_create(text.byte_length(source_path) + text.byte_length(diagnostic) + 128);
    ptr byte message_owner = reinterpret(ptr byte, &message); scope d_buffer_destroy_owner(message_owner);
    d_put(message, source_path); d_put(message, ":"); d_put_usize(message, position.line); d_put(message, ":"); d_put_usize(message, position.column);
    d_put(message, ": "); d_put(message, diagnostic); d_put(message, "\n");
    if message.ok { io.error(d_buffer_text(message)); }
}

unsafe i32 sh38_script_file_command(bool run) {
    usize arguments = process.argument_count();
    text output = ""; text timings = ""; usize argument_start = arguments;
    if arguments < 3 || !sh28_source_file(process.argument(2)) {
        io.error("usage: openc build --script FILE.p --output=PROGRAM.exe | run --script FILE.p [-- ARGS...]\n"); return 2;
    }
    usize at = 3;
    while at < arguments {
        text option = process.argument(at);
        if run && option == "--" { argument_start = at + 1; break; }
        if !run && starts_with_ascii(option, 0, "--output=") && text.byte_length(output) == 0 { output = cli_remove_prefix(option, "--output="); }
        else if !run && starts_with_ascii(option, 0, "--timings=") && text.byte_length(timings) == 0 { timings = cli_remove_prefix(option, "--timings="); }
        else if !run && option == "--no-cache" { }
        else { io.error("error[OPENC-SCRIPT-ARGS]: unexpected native script option; use -- before program arguments\n"); return 2; }
        at = at + 1;
    }
    if !run && text.byte_length(output) == 0 { io.error("error[OPENC-SCRIPT-ARGS]: native script build requires an explicit --output=PROGRAM.exe\n"); return 2; }
    Sh28Host host = sh28_host();
    ptr byte host_owner = reinterpret(ptr byte, &host); scope sh28_host_free_owner(host_owner); sh28_cli_host(host);
    Sh28Bytes source_path_buffer = sh28_absolute_path(host, process.argument(2));
    ptr byte source_owner = reinterpret(ptr byte, &source_path_buffer); scope sh28_free_owner(source_owner);
    Sh28Bytes output_path_buffer = sh28_bytes(1);
    ptr byte output_owner = reinterpret(ptr byte, &output_path_buffer); scope sh28_free_owner(output_owner);
    if !source_path_buffer.ok { io.error("error[OPENC-SCRIPT-SOURCE]: invalid source path\n"); return 2; }
    text source_path = sh28_view(source_path_buffer);
    if !run {
        sh28_free(output_path_buffer); output_path_buffer = sh28_absolute_path(host, output);
        if !output_path_buffer.ok { io.error("error[OPENC-SCRIPT-OUTPUT]: invalid output path\n"); return 2; }
        output = sh28_view(output_path_buffer);
        if sh28_eval_modules_same_path(source_path, output) { io.error("error[OPENC-SCRIPT-ARGS]: output must not replace the input source\n"); return 2; }
    }
    text source; status loaded = file.read_text(source_path, out source);
    if !loaded.ok { io.error("error[OPENC-SCRIPT-SOURCE]: cannot read "); io.error(source_path); io.error("\n"); return 1; }
    Sh28Session session = sh28_session_create();
    if !session.valid { sh28_session_destroy(session); io.error("error[OPENC-SCRIPT-MEMORY]: cannot create parser session\n"); return 1; }
    if !sh28_session_configure_file(session, source_path) || !sh28_script_parse(session, source, false) {
        sh38_script_parse_diagnostic(session, source_path); sh28_session_destroy(session); return 1;
    }
    bool friendly_prelude = sh38_script_prelude_available(session);
    text temporary; status made = sh28_cli_temporary(host, out temporary);
    if !made.ok { sh28_session_destroy(session); io.error("error[OPENC-SCRIPT-TEMP]: cannot create owned temporary directory\n"); return 1; }
    scope sh28_platform_release_text(temporary);
    Sh38ScriptFiles files = Sh38ScriptFiles{host = host_owner, directory = temporary,
        project = path.join(temporary, "openc.project.json"), script = path.join(temporary, "script.p"),
        launcher = path.join(temporary, "main.p"), map = path.join(temporary, "script.p.sh38-map"),
        program = path.join(temporary, "program.exe"), record = path.join(temporary, "program.exe.build.json")};
    ptr byte files_owner = reinterpret(ptr byte, &files); scope sh38_script_files_cleanup(files_owner);
    ptr byte wide_directory = sh28_platform_utf16(temporary);
    if wide_directory == null { sh28_session_destroy(session); return 1; }
    usize hidden = sh28_os(host, 78, sh28_address(wide_directory), 2, 0, 0, 0, 0); memory.free(wide_directory);
    if hidden == 0 { sh28_session_destroy(session); io.error("error[OPENC-SCRIPT-TEMP]: cannot hide owned temporary directory\n"); return 1; }
    DBuffer generated = d_buffer_create(131584); ptr byte generated_owner = reinterpret(ptr byte, &generated); scope d_buffer_destroy_owner(generated_owner);
    DBuffer mapping = d_buffer_create(1048576); ptr byte mapping_owner = reinterpret(ptr byte, &mapping); scope d_buffer_destroy_owner(mapping_owner);
    DBuffer manifest = d_buffer_create(262144); ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    DBuffer launcher = d_buffer_create(4096); ptr byte launcher_owner = reinterpret(ptr byte, &launcher); scope d_buffer_destroy_owner(launcher_owner);
    bool prepared = generated.data != null && mapping.data != null && manifest.data != null && launcher.data != null;
    if prepared { prepared = sh38_script_generate(session, source_path, generated, mapping) && sh38_script_manifest(session, files.script, files.launcher, manifest, launcher); }
    if !prepared { io.error("error[OPENC-SCRIPT-BUILD]: "); io.error(sh28_session_diagnostic(session)); io.error("native script preparation failed\n"); }
    sh28_session_destroy(session);
    if !prepared { return 1; }
    status source_written = file.write_text(files.script, d_buffer_text(generated));
    status map_written = file.write_bytes(files.map, mapping.data, mapping.length);
    status launcher_written = file.write_text(files.launcher, d_buffer_text(launcher));
    if !source_written.ok || !map_written.ok || !launcher_written.ok { io.error("error[OPENC-SCRIPT-TEMP]: cannot write owned build inputs\n"); return 1; }
    if !sh38_native_sdk_closure(manifest) { io.error("error[OPENC-SCRIPT-MODULE-LIMIT]: native dependency manifest exceeds its bounded capacity\n"); return 1; }
    status manifest_written = file.write_text(files.project, d_buffer_text(manifest));
    if !manifest_written.ok { io.error("error[OPENC-SCRIPT-TEMP]: cannot write owned build manifest\n"); return 1; }
    i32 result = build_default_windows_options(files.project, files.program, timings, false);
    if result != 0 { if !friendly_prelude { io.error(sh38_script_prelude_unavailable()); } return result; }
    if run { return sh28_cli_launch(host, files.program, argument_start); }
    ptr byte wide_program = sh28_platform_utf16(files.program); ptr byte wide_output = sh28_platform_utf16(output);
    if wide_program == null || wide_output == null { memory.free(wide_program); memory.free(wide_output); return 1; }
    usize published = sh28_os(host, 79, sh28_address(wide_program), sh28_address(wide_output), 3, 0, 0, 0);
    memory.free(wide_program); memory.free(wide_output);
    if published == 0 { io.error("error[OPENC-SCRIPT-OUTPUT]: cannot publish "); io.error(output); io.error("\n"); return 1; }
    return 0;
}
