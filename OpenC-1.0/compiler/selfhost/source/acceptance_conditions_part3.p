import system.file;
import system.memory;
import system.text;

unsafe bool acceptance_symbol_local(
    ref IrContext context,
    usize symbol,
    usize function_symbol
) {
    if symbol >= context.symbols.length { return false; }
    return read_record_field(context.symbol_data, symbol, 0) ==
            resolution_symbol_variable() &&
        read_record_field(context.detail_data, symbol, 2) ==
            function_symbol + 1;
}

unsafe bool acceptance_function_has_guard(
    ref IrContext context,
    usize function_node
) {
    usize node_index = 0;
    usize node_count = context.syntax.length;
    if context.control_nodes != null { node_count = context.control_count; }
    while node_index < node_count {
        usize node = node_index;
        if context.control_nodes != null {
            node = read_usize(
                context.control_nodes, node_index * size_of(usize)
            );
        }
        if read_record_field(context.syntax_data, node, 0) == 14 &&
            semantic_node_contains(context.syntax_data, function_node, node) {
            return true;
        }
        node_index = node_index + 1;
    }
    return false;
}

unsafe bool acceptance_function_calls_unsafe(
    ref IrContext context,
    usize function_node
) {
    usize node_index = 0;
    usize node_count = context.syntax.length;
    if context.call_nodes != null { node_count = context.call_count; }
    while node_index < node_count {
        usize node = node_index;
        if context.call_nodes != null {
            node = read_usize(
                context.call_nodes, node_index * size_of(usize)
            );
        }
        if read_record_field(context.syntax_data, node, 0) == 38 &&
            semantic_node_contains(context.syntax_data, function_node, node) {
            usize target = ir_select_call(context, node);
            if target < context.symbols.length {
                usize declaration = read_record_field(
                    context.detail_data, target, 1
                );
                usize source_record = read_record_field(
                    context.symbol_data, target, 1
                );
                if source_record != context.source_record {
                    node_index = node_index + 1;
                    continue;
                }
                text source;
                status loaded = project_read_source_record(
                    context.project_source, context.project_root,
                    context.source_data, source_record, out source
                );
                if !loaded.ok {
                    return true;
                }
                if semantic_prefix_has(
                        source, context.token_data, context.tokens,
                        read_record_field(context.syntax_data, declaration, 1),
                        read_record_field(context.syntax_data, declaration, 3),
                        "unsafe"
                    ) { return true; }
            }
        }
        node_index = node_index + 1;
    }
    return false;
}

unsafe bool acceptance_block_has_loop_transfer(ref IrContext context, usize block) {
    usize node = 0;
    while node < context.syntax.length {
        usize kind = read_record_field(context.syntax_data, node, 0);
        if (kind == 20 || kind == 21) && semantic_node_contains(context.syntax_data, block, node) { return true; }
        node = node + 1;
    }
    return false;
}

unsafe bool acceptance_out_assigned(
    ref IrContext context,
    usize function_node,
    usize parameter_symbol,
    usize before
) {
    usize node = 0;
    while node < context.syntax.length {
        if read_record_field(context.syntax_data, node, 0) == 37 &&
            read_record_field(context.syntax_data, node, 1) < before &&
            semantic_node_contains(context.syntax_data, function_node, node) {
            usize left = ir_left_expression(
                context, node,
                read_record_field(context.syntax_data, node, 3)
            );
            if left < context.syntax.length &&
                ir_resolve_name(context, left) == parameter_symbol {
                bool reaches_return = true;
                usize block = flow_smallest_block_parent(context.syntax_data, context.syntax, node);
                while block < context.syntax.length && block != function_node {
                    usize block_end = read_record_field(context.syntax_data, block, 1) + read_record_field(context.syntax_data, block, 2);
                    if before >= block_end && acceptance_definitely_returns(context, function_node, block) &&
                        !acceptance_block_has_loop_transfer(context, block) { reaches_return = false; break; }
                    usize parent = flow_smallest_block_parent(context.syntax_data, context.syntax, block);
                    if parent == block { break; }
                    block = parent;
                }
                if reaches_return { return true; }
            }
        }
        node = node + 1;
    }
    return false;
}

unsafe bool acceptance_status_failure(
    ref IrContext context,
    usize initializer
) {
    usize field = 0;
    while field < context.syntax.length {
        if ir_initializer_direct_field(context, initializer, field) &&
            span_equals_ascii(
                context.source,
                read_record_field(context.syntax_data, field, 3),
                read_record_field(context.syntax_data, field, 4), "code"
            ) {
            usize value = ir_initializer_field_value(
                context, initializer, field
            );
            ResolutionInteger code = acceptance_integer_value(context, value);
            return code.valid && code.value != 0;
        }
        field = field + 1;
    }
    return false;
}
