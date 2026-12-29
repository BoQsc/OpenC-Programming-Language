import system.file;
import system.memory;
import system.text;

// The optional graph component probe is embedded in the controller.  These are
// the ENTRY ownership checks from verify_sh28_eval_modules.py, using the current
// Sh28Session and the retained compiler implementation, never another image.
unsafe bool sh39_mgc_index(ref IrContext base) {
    base.native_layout_size_cache = memory.alloc((base.types.capacity + 1) * size_of(usize));
    base.native_layout_alignment_cache = memory.alloc((base.types.capacity + 1) * size_of(usize));
    base.native_layout_state_cache = memory.alloc((base.types.capacity + 1) * size_of(usize));
    base.function_bucket_capacity = ir_index_capacity(base.symbols.length * 2 + 1);
    base.function_bucket_heads = memory.alloc(base.function_bucket_capacity * size_of(usize));
    base.function_bucket_next = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.function_parameter_first = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.function_parameter_count = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.parameter_next = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.function_local_range_first = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.function_local_range_end = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.type_aggregate_symbols = memory.alloc((base.types.capacity + 1) * size_of(usize));
    base.aggregate_field_first = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.field_next = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.enum_item_value = memory.alloc((base.symbols.length + 1) * size_of(usize));
    base.symbol_export_cache = memory.alloc((base.symbols.length + 1) * size_of(usize));
    ptr byte last = memory.alloc((base.symbols.length + 1) * size_of(usize));
    bool okay = base.native_layout_size_cache != null && base.native_layout_alignment_cache != null &&
        base.native_layout_state_cache != null && base.function_bucket_heads != null &&
        base.function_bucket_next != null && base.function_parameter_first != null &&
        base.function_parameter_count != null && base.parameter_next != null &&
        base.function_local_range_first != null && base.function_local_range_end != null &&
        base.type_aggregate_symbols != null && base.aggregate_field_first != null &&
        base.field_next != null && base.enum_item_value != null && base.symbol_export_cache != null && last != null;
    if okay { ir_initialize_symbol_indexes(base, last); }
    memory.free(last); return okay;
}

unsafe void sh39_mgc_unindex(ref IrContext base) {
    memory.free(base.native_layout_size_cache); memory.free(base.native_layout_alignment_cache); memory.free(base.native_layout_state_cache);
    memory.free(base.function_bucket_heads); memory.free(base.function_bucket_next);
    memory.free(base.function_parameter_first); memory.free(base.function_parameter_count); memory.free(base.parameter_next);
    memory.free(base.function_local_range_first); memory.free(base.function_local_range_end);
    memory.free(base.type_aggregate_symbols); memory.free(base.aggregate_field_first); memory.free(base.field_next);
    memory.free(base.enum_item_value); memory.free(base.symbol_export_cache);
}

unsafe bool sh39_mgc_contexts(ref Sh28Session session, ref IrContext base, ref Sh28EvalModules state, ref DBuffer output) {
    usize record = 0;
    while record < state.source_count {
        ResolutionParsedSource cached = resolution_cached_parsed_source(state.parsed, record);
        IrContext local = sh28_eval_modules_context(session, base, record);
        bool valid = local.syntax_data != null && local.source_record == record &&
            local.module_index == read_usize(state.source_modules, record * 8) &&
            local.token_data != cached.token_data && local.syntax_data != cached.syntax_data &&
            local.tokens.length == cached.tokens.length && local.syntax.length == cached.syntax.length &&
            local.module_data == base.module_data && local.source_data == base.source_data &&
            local.type_data == base.type_data && local.symbol_data == base.symbol_data &&
            local.detail_data == base.detail_data && local.function_bucket_heads == base.function_bucket_heads &&
            local.native_layout_size_cache == base.native_layout_size_cache && local.native_layout_size_cache != null &&
            local.native_layout_alignment_cache == base.native_layout_alignment_cache &&
            local.native_layout_state_cache == base.native_layout_state_cache;
        if local.syntax_data != null { c_release_source_context(local, null); }
        if !valid { return false; }
        // A released copied context must leave the retained parse backing alive.
        IrContext repeated = sh28_eval_modules_context(session, base, record);
        bool retained = repeated.syntax_data != null && repeated.syntax.length == cached.syntax.length;
        if repeated.syntax_data != null { c_release_source_context(repeated, null); }
        if !retained { return false; }
        record = record + 1;
    }
    IrContext rejected = sh28_eval_modules_context(session, base, state.source_count);
    if rejected.syntax_data != null { return false; }
    session.diagnostic.length = 0;
    d_put(output, "CONTEXTS "); d_put_usize(output, state.source_count); d_put_byte(output, 10);
    return true;
}

unsafe i32 sh39_mgc_entry(text manifest, text entry, text mode, ref DBuffer output, ref DBuffer errors, ref bool contexts) {
    DBuffer contents = sh39_library_read(entry, 131584);
    if !contents.ok { d_buffer_destroy(contents); return 90; }
    Sh28Session session = sh28_session_create();
    session.source.length = 0; d_put_raw(session.source, contents.data, contents.length); d_buffer_destroy(contents);
    session.module_project_path = manifest; session.module_source_path = entry;
    PackedBuffer modules = PackedBuffer{length = 1, capacity = 1};
    PackedBuffer types = PackedBuffer{length = 0, capacity = 128};
    PackedBuffer symbols = PackedBuffer{length = 0, capacity = 128};
    IrContext base = backend_base_context("sh28.session", "", memory.alloc(record_stride()), modules,
        memory.alloc(record_stride()), memory.alloc(128 * record_stride()), types,
        memory.alloc(128 * record_stride()), memory.alloc(128 * record_stride()), symbols, 1);
    bool allocated = session.valid && session.source.ok && base.module_data != null && base.source_data != null &&
        base.type_data != null && base.symbol_data != null && base.detail_data != null;
    bool prepared = allocated && sh28_eval_modules_prepare(session, base);
    bool valid = prepared;
    contexts = false;
    if prepared && (mode == "validate" || mode == "imports") {
        bool indexed = sh39_mgc_index(base);
        valid = indexed;
        if indexed {
            if mode == "imports" { valid = sh28_eval_modules_validate_imports(session, base); }
            else { valid = sh28_eval_modules_validate(session, base); }
            if valid {
                valid = sh39_mgc_contexts(session, base, *reinterpret(ptr Sh28EvalModules, session.modules_state), output);
                contexts = valid;
            }
        }
        sh39_mgc_unindex(base);
    }
    if valid {
        d_put(output, "GRAPH "); d_put_usize(output, base.modules.length); d_put_byte(output, 32);
        d_put_usize(output, sh28_eval_modules_sources(session)); d_put_byte(output, 32); d_put_usize(output, sh28_eval_modules_nodes(session)); d_put_byte(output, 10);
        usize module = 0;
        while module < base.modules.length {
            d_put(output, "MODULE "); d_put_usize(output, module); d_put_byte(output, 32);
            d_put(output, project_slice(base.project_source, read_record_field(base.module_data, module, 0), read_record_field(base.module_data, module, 1))); d_put_byte(output, 10);
            module = module + 1;
        }
        usize record = 0;
        while record < sh28_eval_modules_sources(session) {
            d_put(output, "SOURCE "); d_put_usize(output, record); d_put_byte(output, 32);
            d_put(output, project_source_record_path(base.project_source, base.project_root, base.source_data, record)); d_put_byte(output, 10);
            record = record + 1;
        }
    } else { d_put(errors, d_buffer_text(session.diagnostic)); d_put_byte(errors, 10); }
    memory.free(base.module_data); memory.free(base.source_data); memory.free(base.type_data);
    memory.free(base.symbol_data); memory.free(base.detail_data);
    sh28_session_destroy(session);
    if !valid { return 1; } return 0;
}

unsafe usize sh39_mgc_occurrences(text source, text needle) {
    usize at = 0; usize count = 0;
    while at < text.byte_length(source) {
        if starts_with_ascii(source, at, needle) { count = count + 1; at = at + text.byte_length(needle); }
        else { at = at + 1; }
    }
    return count;
}

unsafe bool sh39_mgc_buffered_shape(text source) {
    if !starts_with_ascii(source, 0, "error[SH28-MODULE-CHECK]") { return false; }
    NativeCursor cursor = NativeCursor{value = 0}; native_next_line(source, cursor);
    TextSpan header = native_next_line(source, cursor);
    text diagnostic = project_slice(source, header.start, header.length);
    if !starts_with_ascii(diagnostic, 0, "error[OPENC-SAFE-INIT-001]") || !native_contains(diagnostic, " byte=") ||
        !native_contains(diagnostic, " length=13 line=1 column=") { return false; }
    TextSpan excerpt = native_next_line(source, cursor); TextSpan marker = native_next_line(source, cursor);
    text excerpt_line = project_slice(source, excerpt.start, excerpt.length);
    text marker_line = project_slice(source, marker.start, marker.length);
    if !starts_with_ascii(excerpt_line, 0, "  | ") || !starts_with_ascii(marker_line, 0, "  | ") ||
        sh39_mgc_occurrences(marker_line, "^") != 1 || sh39_mgc_occurrences(marker_line, "~") != 12 ||
        !native_contains(marker_line, " phase=3") || !native_contains(excerpt_line, "return uninitialized;") { return false; }
    return cursor.value == text.byte_length(source) && sh39_mgc_occurrences(source, "error[") == 2 &&
        sh39_mgc_occurrences(source, "\n") == 4;
}

unsafe bool sh39_mgc_graph_diagnostic(usize ordinal, text source, text rule) {
    if !starts_with_ascii(source, 0, "error[SH28-MODULE-CHECK]: ") { return false; }
    usize required = 1; if ordinal == 5 { required = 3; }
    NativeCursor cursor = NativeCursor{value = 0}; native_next_line(source, cursor);
    usize index = 0;
    while index < required {
        TextSpan span = native_next_line(source, cursor); text line = project_slice(source, span.start, span.length);
        DBuffer prefix = d_buffer_create(256); d_put(prefix, "error["); d_put(prefix, rule); d_put(prefix, "] source=");
        usize source_id = 0; if ordinal == 5 { source_id = index; } if ordinal == 10 { source_id = 1; } d_put_usize(prefix, source_id);
        bool valid = prefix.ok && starts_with_ascii(line, 0, d_buffer_text(prefix)) && native_contains(line, " byte=0 length=") &&
            native_contains(line, " line=1 column=1 path="); d_buffer_destroy(prefix);
        if !valid { return false; } index = index + 1;
    }
    return cursor.value == text.byte_length(source) && sh39_mgc_occurrences(source, "error[") == required + 1 &&
        sh39_mgc_occurrences(source, "\n") == required + 1;
}

unsafe bool sh39_mgc_expected(usize ordinal, i32 exit_code, ref DBuffer output, ref DBuffer errors) {
    text expected = sh39_mgc_expected_rule(ordinal);
    bool okay = output.ok && errors.ok && exit_code == 0 && errors.length == 0;
    if expected != "" {
        okay = output.ok && errors.ok && exit_code == 1 && output.length == 0 && native_contains(d_buffer_text(errors), expected);
        if ordinal == 15 || ordinal == 17 { okay = sh39_mgc_buffered_shape(d_buffer_text(errors)) && okay; }
        else if ordinal == 5 || ordinal == 9 || ordinal == 10 { okay = sh39_mgc_graph_diagnostic(ordinal, d_buffer_text(errors), expected) && okay; }
        else { okay = sh39_mgc_occurrences(d_buffer_text(errors), "error[") == 1 && sh39_mgc_occurrences(d_buffer_text(errors), "\n") == 1 && okay; }
    }
    return sh39_mgc_required(ordinal, d_buffer_text(output), d_buffer_text(errors)) && okay;
}

unsafe bool sh39_module_graph_gate_components(text root, text output, ref DBuffer rows, ref usize count, ref usize passed) {
    text directory = sh39_library_join(output, "component-probe");
    bool created = sh39_library_mkdir(directory); bool all = created;
    usize ordinal = 0;
    while ordinal < 18 {
        text name = sh39_mgc_name(ordinal); text folder = sh39_library_join(directory, name);
        bool fixture = created && sh39_library_mkdir(folder);
        if fixture { fixture = sh39_mgc_fixture(ordinal, folder); }
        text manifest = sh39_library_join(folder, "openc.project.json");
        if ordinal == 7 || ordinal == 8 { manifest = ""; }
        if ordinal == 13 { manifest = sh39_library_join(folder, "missing.project.json"); }
        text mode = "validate";
        if ordinal == 5 || ordinal == 8 || ordinal == 9 || ordinal == 10 || ordinal == 11 || ordinal == 12 || ordinal == 13 || ordinal == 14 { mode = "graph"; }
        if ordinal == 15 || ordinal == 16 { mode = "imports"; }
        DBuffer observed = d_buffer_create(65536); DBuffer diagnostic = d_buffer_create(65536); bool contexts = false;
        i32 exit_code = 90;
        if fixture { exit_code = sh39_mgc_entry(manifest, sh39_library_join(folder, "entry.p"), mode, observed, diagnostic, contexts); }
        bool okay = fixture && sh39_mgc_expected(ordinal, exit_code, observed, diagnostic);
        bool logged = sh39_library_write(sh39_library_join(folder, "stdout.bin"), observed);
        logged = sh39_library_write(sh39_library_join(folder, "stderr.bin"), diagnostic) && logged; okay = okay && logged;
        if count != 0 { d_put_byte(rows, 44); }
        d_put(rows, "{\"name\":"); sh39_library_json(rows, name); d_put(rows, ",\"passed\":"); native_put_bool(rows, okay);
        d_put(rows, ",\"exit\":"); d_put_usize(rows, cast(usize, exit_code));
        d_put(rows, ",\"stdout\":"); sh39_library_json(rows, d_buffer_text(observed)); d_put(rows, ",\"stderr\":"); sh39_library_json(rows, d_buffer_text(diagnostic));
        d_put(rows, ",\"embedded_component\":true,\"separate_executable\":false,\"fixture_created\":"); native_put_bool(rows, fixture);
        d_put(rows, ",\"source_context_copy_retention_and_shared_indexes_verified\":"); native_put_bool(rows, contexts);
        d_put(rows, ",\"scope\":\"optional direct source-context pointer introspection; original ENTRY and 18 fixture assertions\",\"expected_rule\":"); sh39_library_json(rows, sh39_mgc_expected_rule(ordinal)); d_put_byte(rows, 125);
        count = count + 1; if okay { passed = passed + 1; } else { all = false; }
        d_buffer_destroy(observed); d_buffer_destroy(diagnostic); ordinal = ordinal + 1;
    }
    return all && rows.ok;
}
