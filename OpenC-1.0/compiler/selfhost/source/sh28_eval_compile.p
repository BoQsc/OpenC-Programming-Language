import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

// Retain the shared frontend's typed Core IR. No source evaluator or second
// expression grammar lives here. Source record 0 is an owned in-memory view.
unsafe bool sh28_compile_source(ref Sh28Session session) {
    text source = d_buffer_text(session.source);
    usize source_length = text.byte_length(source);
    usize capacity = 128;
    PackedBuffer modules = PackedBuffer{ length = 1, capacity = 1 };
    PackedBuffer types = PackedBuffer{ length = 0, capacity = capacity };
    PackedBuffer symbols = PackedBuffer{ length = 0, capacity = capacity };
    ptr byte module_data = memory.alloc(record_stride());
    ptr byte source_data = memory.alloc(record_stride());
    ptr byte type_data = null;
    ptr byte symbol_data = null;
    ptr byte detail_data = null;
    if module_data == null || source_data == null {
        memory.free(module_data); memory.free(source_data); memory.free(type_data);
        memory.free(symbol_data); memory.free(detail_data);
        sh28_error(session, "error[SH28-MEMORY]: frontend allocation failed"); return false;
    }
    usize field = 0;
    while field < 5 { write_record_field(module_data, 0, field, 0); write_record_field(source_data, 0, field, 0); field = field + 1; }
    write_record_field(module_data, 0, 1, 12);
    write_record_field(module_data, 0, 3, 1);
    ptr byte representation = reinterpret(ptr byte, &source);
    write_record_field(source_data, 0, 3, read_usize(representation, 0));
    write_record_field(source_data, 0, 4, source_length);
    ResolutionParsedSource parsed = resolution_parse_source_retained("sh28.session", "", source_data, 0);
    if !parsed.reusable {
        memory.free(parsed.token_data); memory.free(parsed.syntax_data);
        memory.free(module_data); memory.free(source_data); memory.free(type_data);
        memory.free(symbol_data); memory.free(detail_data);
        sh28_error(session, "error[SH28-SYNTAX]: shared parser rejected cell"); return false;
    }
    PackedBuffer tokens = parsed.tokens;
    PackedBuffer syntax = parsed.syntax;
    ptr byte token_data = parsed.token_data;
    ptr byte syntax_data = parsed.syntax_data;
    if syntax.length > 16384 {
        memory.free(token_data); memory.free(syntax_data); memory.free(module_data); memory.free(source_data);
        sh28_error(session, "error[SH28-LIMIT]: session exceeds 16384 AST nodes"); return false;
    }
    capacity = syntax.length * 4 + 128;
    types.capacity = capacity; symbols.capacity = capacity;
    type_data = memory.alloc(capacity * record_stride());
    symbol_data = memory.alloc(capacity * record_stride());
    detail_data = memory.alloc(capacity * record_stride());
    if type_data == null || symbol_data == null || detail_data == null {
        memory.free(token_data); memory.free(syntax_data); memory.free(module_data); memory.free(source_data);
        memory.free(type_data); memory.free(symbol_data); memory.free(detail_data);
        sh28_error(session, "error[SH28-MEMORY]: semantic allocation failed"); return false;
    }
    semantic_initialize_types(type_data, types);
    IrContext base = backend_base_context("sh28.session", "", module_data, modules, source_data,
        type_data, types, symbol_data, detail_data, symbols, 1);
    semantic_predeclare_parsed_source(base.project_source, "", module_data, modules, source_data,
        0, 0, type_data, base.types, source, token_data, tokens, syntax_data, syntax);
    resolution_collect_parsed_source_symbols(base.project_source, "", module_data, modules, source_data,
        0, 0, type_data, base.types, symbol_data, detail_data, base.symbols,
        source, token_data, tokens, syntax_data, syntax);
    if !sh28_eval_modules_prepare(session, base) {
        memory.free(token_data); memory.free(syntax_data);
        memory.free(base.module_data); memory.free(base.source_data); memory.free(base.type_data);
        memory.free(base.symbol_data); memory.free(base.detail_data); return false;
    }
    module_data = base.module_data; modules = base.modules; source_data = base.source_data;
    type_data = base.type_data; symbol_data = base.symbol_data; detail_data = base.detail_data;
    types = base.types; symbols = base.symbols; capacity = base.types.capacity;
    usize module_index = semantic_source_module(module_data, modules, 0); usize source_record = 0;
    BuildTimings timings = build_timings_empty();
    usize phase_started = process.monotonic_milliseconds();
    memory.free(token_data); memory.free(syntax_data);
    IrContext context = sh28_eval_modules_context(session, base, source_record);
    if context.syntax_data == null {
        memory.free(base.module_data); memory.free(base.source_data); memory.free(base.type_data);
        memory.free(base.symbol_data); memory.free(base.detail_data);
        sh28_error(session, "error[SH28-MEMORY]: source context preparation failed"); return false;
    }
    // Execute the same checked local-update IR as native compilation; imported
    // function contexts inherit this setting from the committed context.
    context.native_compact_updates = true;
    tokens = context.tokens; syntax = context.syntax; token_data = context.token_data; syntax_data = context.syntax_data;
    context.native_layout_size_cache = memory.alloc((context.types.capacity + 1) * size_of(usize));
    context.native_layout_alignment_cache = memory.alloc((context.types.capacity + 1) * size_of(usize));
    context.native_layout_state_cache = memory.alloc((context.types.capacity + 1) * size_of(usize));
    session.context = context; session.has_context = true;
    if context.native_layout_size_cache == null || context.native_layout_alignment_cache == null || context.native_layout_state_cache == null {
        sh28_error(session, "error[SH28-MEMORY]: layout cache allocation failed"); return false;
    }
    usize layout_type = 0;
    while layout_type <= context.types.capacity {
        write_usize(context.native_layout_state_cache, layout_type * size_of(usize), 0); layout_type = layout_type + 1;
    }
    context.function_bucket_capacity = ir_index_capacity(context.symbols.length * 2 + 1);
    context.function_bucket_heads = memory.alloc((context.function_bucket_capacity) * size_of(usize));
    context.function_bucket_next = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.function_parameter_first = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.function_parameter_count = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.parameter_next = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.function_local_range_first = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.function_local_range_end = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.type_aggregate_symbols = memory.alloc((context.types.capacity + 1) * size_of(usize));
    context.aggregate_field_first = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.field_next = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.enum_item_value = memory.alloc((context.symbols.length + 1) * size_of(usize));
    context.symbol_export_cache = memory.alloc(context.symbols.length + 1);
    ptr byte parameter_last = memory.alloc((context.symbols.length + 1) * size_of(usize));
    if context.function_bucket_heads == null ||
        context.function_bucket_next == null ||
        context.function_parameter_first == null ||
        context.function_parameter_count == null ||
        context.parameter_next == null ||
        context.function_local_range_first == null ||
        context.function_local_range_end == null ||
        context.type_aggregate_symbols == null ||
        context.aggregate_field_first == null ||
        context.field_next == null ||
        context.enum_item_value == null ||
        context.symbol_export_cache == null || parameter_last == null {
        memory.free(parameter_last); session.context = context; session.has_context = true; sh28_error(session, "error[SH28-MEMORY]: symbol index allocation failed"); return false;
    }
    ir_initialize_symbol_indexes(context, parameter_last);
    memory.free(parameter_last);
    session.context = context;
    session.has_context = true;
    usize symbol = 0;
    while symbol < context.symbols.length {
        write_usize(context.local_values, symbol * size_of(usize), 1); symbol = symbol + 1;
    }
    DBuffer acceptance_details = d_buffer_create(65536);
    ptr byte acceptance_owner = reinterpret(ptr byte, &acceptance_details); scope d_buffer_destroy_owner(acceptance_owner);
    context.acceptance_diagnostic_sink = acceptance_owner;
    usize entry_symbol = 0;
    while entry_symbol < context.symbols.length {
        if read_record_field(context.symbol_data,entry_symbol,0) == resolution_symbol_function() &&
            read_record_field(context.symbol_data,entry_symbol,1) == 0 && d_symbol_name_is(context,entry_symbol,"__sh28_cell") {
            context.tooling_entry_symbol = entry_symbol + 1;
        }
        entry_symbol = entry_symbol + 1;
    }
    context.suppress_acceptance_diagnostics = true;
    if !sh28_eval_modules_validate_imports(session, context) {
        sh28_eval_acceptance_records(session,context,acceptance_details);
        context.acceptance_diagnostic_sink = null; session.context = context; return false;
    }
    usize errors = acceptance_validate_context(context, timings);
    errors = errors + acceptance_validate_duplicate_functions(context);
    usize acceptance_errors = errors;
    PackedBuffer flow_errors = PackedBuffer{ length = 0, capacity = capacity };
    ptr byte flow_data = memory.alloc(capacity * record_stride());
    if flow_data == null { sh28_error(session, "error[SH28-MEMORY]: flow arena allocation failed"); return false; }
    flow_validate_source(base.project_source, "", module_data, modules, source_data, module_index, 0,
        type_data, symbol_data, detail_data, context.symbols, true, true, null,
        flow_data, flow_errors, timings);
    errors = errors + flow_errors.length;
    usize first_flow_rule = 0;
    if flow_errors.length != 0 { first_flow_rule = read_record_field(flow_data, 0, 3); }
    usize name_errors = sh28_validate_typed_names(context);
    errors = errors + name_errors;
    ir_initialize_local_values(context);
    if errors != 0 {
        session.context = context; sh28_error(session, "error[SH28-CHECK]: shared type/ownership checks rejected cell");
        d_put(session.diagnostic, " (acceptance="); d_put_usize(session.diagnostic, acceptance_errors);
        d_put(session.diagnostic, ", flow="); d_put_usize(session.diagnostic, flow_errors.length);
        if first_flow_rule != 0 { d_put(session.diagnostic, " "); d_put(session.diagnostic, flow_rule_text(first_flow_rule)); }
        d_put(session.diagnostic, ", names="); d_put_usize(session.diagnostic, name_errors); d_put(session.diagnostic, ")");
        if acceptance_details.length != 0 { sh28_eval_acceptance_records(session,context,acceptance_details); }
        sh28_eval_flow_diagnostics(session,context,flow_data,flow_errors);
        memory.free(flow_data); return false;
    }
    memory.free(flow_data);
    sh28_eval_acceptance_records(session,context,acceptance_details);
    usize node = 0; usize owner = 0;
    while node < syntax.length {
        if read_record_field(syntax_data, node, 0) == 2 && span_equals_ascii(source,
            read_record_field(syntax_data, node, 3), read_record_field(syntax_data, node, 4), "__sh28_cell") {
            owner = ir_owner_symbol(context, node, resolution_symbol_function(), 0); break;
        }
        node = node + 1;
    }
    if owner == 0 { sh28_error(session, "error[SH28-ENTRY]: missing script entry"); return false; }
    ir_lower_function(context, node, owner - 1);
    sh28_compact_semantics(context);
    context.acceptance_diagnostic_sink = null;
    session.context = context;
    return context.types.capacity != 0;
}
