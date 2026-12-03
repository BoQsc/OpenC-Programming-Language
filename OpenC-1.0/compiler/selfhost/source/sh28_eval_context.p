import system.file;
import system.memory;
import system.process;
import system.text;

// Shared source-local frontend arena setup. Global graph, semantic tables,
// symbol indexes and layout caches are borrowed. c_release_source_context
// releases every returned local allocation; own_parse=false borrows a reusable
// parse cache and requires the caller to null token_data/syntax_data first.
unsafe IrContext c_prepare_source_context(ref IrContext base, usize module_index,
    usize source_record, ref BuildTimings timings, ptr byte parsed_source_cache, bool own_parse) {
    IrContext failed = c_parallel_base(base);
    failed.syntax_data = null; failed.token_data = null;
    usize phase_started = process.monotonic_milliseconds();
    text source;
    status loaded = project_read_source_record(base.project_source, base.project_root, base.source_data, source_record, out source);
    if !loaded.ok { return failed; }
    usize source_length = text.byte_length(source);
    ResolutionParsedSource parsed = resolution_cached_parsed_source(parsed_source_cache, source_record);
    bool owned_parse = !parsed.reusable || own_parse;
    if !parsed.reusable {
        parsed = resolution_parse_source_retained(base.project_source, base.project_root, base.source_data, source_record);
        if !parsed.reusable { resolution_release_parsed_source(parsed); return failed; }
    } else if own_parse {
        ptr byte copied_tokens = memory.alloc(parsed.tokens.capacity * record_stride());
        ptr byte copied_syntax = memory.alloc(parsed.syntax.capacity * record_stride());
        if copied_tokens == null || copied_syntax == null { memory.free(copied_tokens); memory.free(copied_syntax); return failed; }
        resolution_copy_records(copied_tokens, parsed.token_data, parsed.tokens.length);
        resolution_copy_records(copied_syntax, parsed.syntax_data, parsed.syntax.length);
        parsed.token_data = copied_tokens; parsed.syntax_data = copied_syntax;
    }
    PackedBuffer tokens = parsed.tokens; ptr byte token_data = parsed.token_data;
    PackedBuffer syntax = parsed.syntax; ptr byte syntax_data = parsed.syntax_data;
    timings.lex_parse_ms = timings.lex_parse_ms + process.monotonic_milliseconds() - phase_started;
    timings.syntax_nodes = timings.syntax_nodes + syntax.length;
    PackedBuffer blocks = PackedBuffer{
        length = 0, capacity = syntax.length / 2 + 32
    };
    PackedBuffer instructions = PackedBuffer{
        length = 0, capacity = syntax.length + 64
    };
    PackedBuffer operands = PackedBuffer{
        length = 0, capacity = syntax.length * 2 + 64
    };
    ptr byte block_data = memory.alloc(
        blocks.capacity * record_stride()
    );
    ptr byte instruction_data = memory.alloc(
        instructions.capacity * record_stride()
    );
    ptr byte instruction_detail = memory.alloc(
        instructions.capacity * record_stride()
    );
    ptr byte operand_data = memory.alloc(
        operands.capacity * record_stride()
    );
    ptr byte local_values = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte name_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    // Spelling-only caching is not scope-safe when locals are shadowed.
    usize spelling_cache_capacity = 0;
    ptr byte spelling_cache = null;
    ptr byte call_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte call_argument_first = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte call_argument_last = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte argument_next = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte type_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte profile_type_seen = null;
    if base.profile_type_queries_enabled {
        profile_type_seen = memory.alloc(
            (syntax.length + 1) * size_of(usize)
        );
        if profile_type_seen != null {
            usize profile_node = 0;
            while profile_node <= syntax.length {
                write_usize(
                    profile_type_seen,
                    profile_node * size_of(usize), 0
                );
                profile_node = profile_node + 1;
            }
        }
    }
    ptr byte resolved_type_ref_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte left_expression_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte right_expression_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte block_parent_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte control_parent_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte statement_nodes = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte block_statement_first = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte statement_next = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte control_block_first = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte block_next = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte control_child_first = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte control_child_next = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte initializer_field_first = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte initializer_field_next = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte initializer_field_owner = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte array_element_first = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte array_element_next = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte block_nodes = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte control_nodes = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte expression_nodes = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte call_nodes = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte expression_start_heads = memory.alloc(
        (source_length + 1) * size_of(usize)
    );
    ptr byte expression_start_next = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte expression_next_start = memory.alloc(
        (source_length + 1) * size_of(usize)
    );
    ptr byte function_at_position = memory.alloc(
        (source_length + 1) * size_of(usize)
    );
    ptr byte name_nodes = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte type_ref_nodes = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte declaration_symbol_cache = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte top_symbols = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte break_data = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    ptr byte continue_data = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    // Start from the already indexed, immutable project context.  This keeps
    // the per-source initializer proportional to source-local state instead
    // of rebuilding the complete IrContext field by field.
    IrContext context = c_parallel_base(base);
    context.source = source;
    context.token_data = ir_pointer_alias(token_data);
    context.tokens = tokens;
    context.syntax_data = ir_pointer_alias(syntax_data);
    context.syntax = syntax;
    context.module_index = module_index;
    context.source_record = source_record;
    context.function_result = semantic_type_void();
    context.name_cache = ir_pointer_alias(name_cache);
    context.spelling_cache = ir_pointer_alias(spelling_cache);
    context.spelling_cache_capacity = spelling_cache_capacity;
    context.call_cache = ir_pointer_alias(call_cache);
    context.call_argument_first = ir_pointer_alias(call_argument_first);
    context.call_argument_last = ir_pointer_alias(call_argument_last);
    context.argument_next = ir_pointer_alias(argument_next);
    context.type_cache = ir_pointer_alias(type_cache);
    context.profile_type_seen = ir_pointer_alias(profile_type_seen);
    context.resolved_type_ref_cache = ir_pointer_alias(
        resolved_type_ref_cache
    );
    context.left_expression_cache = ir_pointer_alias(left_expression_cache);
    context.right_expression_cache = ir_pointer_alias(
        right_expression_cache
    );
    context.block_parent_cache = ir_pointer_alias(block_parent_cache);
    context.control_parent_cache = ir_pointer_alias(control_parent_cache);
    context.statement_nodes = ir_pointer_alias(statement_nodes);
    context.block_statement_first = ir_pointer_alias(block_statement_first);
    context.statement_next = ir_pointer_alias(statement_next);
    context.control_block_first = ir_pointer_alias(control_block_first);
    context.block_next = ir_pointer_alias(block_next);
    context.control_child_first = ir_pointer_alias(control_child_first);
    context.control_child_next = ir_pointer_alias(control_child_next);
    context.initializer_field_first = ir_pointer_alias(
        initializer_field_first
    );
    context.initializer_field_next = ir_pointer_alias(initializer_field_next);
    context.initializer_field_owner = ir_pointer_alias(
        initializer_field_owner
    );
    context.array_element_first = ir_pointer_alias(array_element_first);
    context.array_element_next = ir_pointer_alias(array_element_next);
    context.block_nodes = ir_pointer_alias(block_nodes);
    context.control_nodes = ir_pointer_alias(control_nodes);
    context.expression_nodes = ir_pointer_alias(expression_nodes);
    context.call_nodes = ir_pointer_alias(call_nodes);
    context.expression_start_heads = ir_pointer_alias(expression_start_heads);
    context.expression_start_capacity = source_length + 1;
    context.expression_start_next = ir_pointer_alias(expression_start_next);
    context.expression_next_start = ir_pointer_alias(expression_next_start);
    context.function_at_position = ir_pointer_alias(function_at_position);
    context.name_nodes = ir_pointer_alias(name_nodes);
    context.type_ref_nodes = ir_pointer_alias(type_ref_nodes);
    context.declaration_symbol_cache = ir_pointer_alias(
        declaration_symbol_cache
    );
    context.top_symbols = ir_pointer_alias(top_symbols);
    context.local_values = ir_pointer_alias(local_values);
    context.block_data = ir_pointer_alias(block_data);
    context.blocks = blocks;
    context.instruction_data = ir_pointer_alias(instruction_data);
    context.instruction_detail = ir_pointer_alias(instruction_detail);
    context.instructions = instructions;
    context.operand_data = ir_pointer_alias(operand_data);
    context.operands = operands;
    context.break_data = ir_pointer_alias(break_data);
    context.continue_data = ir_pointer_alias(continue_data);
    if context.block_data == null ||
        context.instruction_data == null ||
        context.instruction_detail == null ||
        context.operand_data == null ||
        context.local_values == null ||
        context.name_cache == null ||
        context.call_cache == null ||
        context.call_argument_first == null ||
        context.call_argument_last == null ||
        context.argument_next == null ||
        context.type_cache == null ||
        context.resolved_type_ref_cache == null ||
        context.left_expression_cache == null ||
        context.right_expression_cache == null ||
        context.block_parent_cache == null ||
        context.control_parent_cache == null ||
        context.statement_nodes == null ||
        context.block_statement_first == null ||
        context.statement_next == null ||
        context.control_block_first == null ||
        context.block_next == null ||
        context.control_child_first == null ||
        context.control_child_next == null ||
        context.initializer_field_first == null ||
        context.initializer_field_next == null ||
        context.initializer_field_owner == null ||
        context.array_element_first == null ||
        context.array_element_next == null ||
        context.block_nodes == null ||
        context.control_nodes == null ||
        context.expression_nodes == null ||
        context.call_nodes == null ||
        context.expression_start_heads == null ||
        context.expression_start_next == null ||
        context.expression_next_start == null ||
        context.function_at_position == null ||
        context.name_nodes == null ||
        context.type_ref_nodes == null ||
        context.declaration_symbol_cache == null ||
        context.top_symbols == null ||
        context.break_data == null ||
        context.continue_data == null {
        if !owned_parse { context.syntax_data = null; context.token_data = null; }
        c_release_source_context(context, null); return failed;
    }
    ir_initialize_parent_caches(
        syntax, block_parent_cache, control_parent_cache
    );
    usize cache_node = 0;
    while cache_node <= syntax.length {
        write_usize(name_cache, cache_node * size_of(usize), 0);
        write_usize(call_cache, cache_node * size_of(usize), 0);
        write_usize(type_cache, cache_node * size_of(usize), 0);
        write_usize(
            left_expression_cache,
            cache_node * size_of(usize),
            syntax.length + 1
        );
        write_usize(
            right_expression_cache,
            cache_node * size_of(usize),
            syntax.length + 1
        );
        cache_node = cache_node + 1;
    }
    usize spelling_entry = 0;
    while spelling_entry < spelling_cache_capacity {
        write_record_field(spelling_cache, spelling_entry, 4, 0);
        spelling_entry = spelling_entry + 1;
    }
    ir_initialize_local_values(context);
    phase_started = process.monotonic_milliseconds();
    usize index_started = phase_started;
    ir_initialize_node_indexes(context);
    timings.index_nodes_ms = timings.index_nodes_ms +
        process.monotonic_milliseconds() - phase_started;
    phase_started = process.monotonic_milliseconds();
    ir_initialize_parent_position_caches(context);
    timings.index_parents_ms = timings.index_parents_ms +
        process.monotonic_milliseconds() - phase_started;
    ir_initialize_control_adjacency(context);
    phase_started = process.monotonic_milliseconds();
    ir_initialize_statement_adjacency(context);
    timings.index_statements_ms = timings.index_statements_ms +
        process.monotonic_milliseconds() - phase_started;
    ir_initialize_initializer_fields(context);
    ir_initialize_array_elements(context);
    ir_initialize_declaration_symbols(context);
    phase_started = process.monotonic_milliseconds();
    ir_initialize_function_positions(context);
    timings.index_function_positions_ms =
        timings.index_function_positions_ms +
        process.monotonic_milliseconds() - phase_started;
    timings.index_ms = timings.index_ms +
        process.monotonic_milliseconds() - index_started;
    return context;
}
