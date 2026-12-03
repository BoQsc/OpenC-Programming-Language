import system.memory;
import system.text;

unsafe bool sh28_forward_write_reaches(ref IrContext context, usize function_node, usize assignment, usize call) {
    usize block = resolution_smallest_parent(context.syntax_data, context.syntax, assignment, 11, 999, 998);
    while block < context.syntax.length {
        if semantic_node_contains(context.syntax_data, block, call) { return true; }
        usize conditional = resolution_smallest_parent(context.syntax_data, context.syntax, block, 14, 999, 998);
        usize parent = resolution_smallest_parent(context.syntax_data, context.syntax, block, 11, 14, 998);
        if parent == conditional && conditional < context.syntax.length &&
            semantic_node_contains(context.syntax_data, conditional, call) { return false; }
        if acceptance_definitely_returns(context, function_node, block) { return false; }
        block = resolution_smallest_parent(context.syntax_data, context.syntax, block, 11, 999, 998);
    }
    return true;
}

unsafe bool sh28_forward_previously_assigned(ref IrContext context, usize function_node, usize target, usize call) {
    usize before = read_record_field(context.syntax_data, call, 1);
    usize node = 0;
    while node < context.syntax.length {
        if read_record_field(context.syntax_data, node, 0) == 37 &&
            read_record_field(context.syntax_data, node, 1) < before &&
            semantic_node_contains(context.syntax_data, function_node, node) {
            usize left = ir_left_expression(context, node, read_record_field(context.syntax_data, node, 3));
            if left < context.syntax.length && ir_resolve_name(context, left) == target &&
                sh28_forward_write_reaches(context, function_node, node, call) { return true; }
        }
        node = node + 1;
    }
    return false;
}

// Core OPENC-OUT-FORWARD-001: a direct returned out-call must forward every
// current output exactly once, with matching type and ownership mode.
unsafe bool sh28_flow_exact_out_forward(
    text project_source, text project_root, ptr byte module_data, ref PackedBuffer modules,
    ptr byte source_data, ptr byte type_data, ptr byte symbol_data, ptr byte detail_data,
    ref PackedBuffer symbols, ptr byte token_data, ref PackedBuffer tokens,
    ptr byte syntax_data, ref PackedBuffer syntax, usize module_index, usize source_record,
    usize function_node, usize function_owner, usize call, usize selected, text source
) {
    if function_owner == 0 || selected >= symbols.length ||
        read_record_field(symbol_data, function_owner - 1, 4) != semantic_type_status() ||
        read_record_field(symbol_data, selected, 4) != semantic_type_status() { return false; }
    usize returned = resolution_smallest_parent(syntax_data, syntax, call, 22, 999, 998);
    if returned >= syntax.length || flow_root_expression(syntax_data, syntax, returned) != call { return false; }
    usize output_count = 0; usize symbol = 0;
    while symbol < symbols.length {
        if read_record_field(symbol_data, symbol, 0) == resolution_symbol_parameter() &&
            read_record_field(detail_data, symbol, 2) == function_owner &&
            read_record_field(detail_data, symbol, 3) == 1 { output_count = output_count + 1; }
        symbol = symbol + 1;
    }
    if output_count == 0 { return false; }
    ptr byte seen = memory.alloc((output_count + 1) * size_of(usize));
    if seen == null { return false; } scope memory.free(seen);
    usize clear = 0; while clear <= output_count { write_usize(seen, clear * size_of(usize), 0); clear = clear + 1; }
    PackedBuffer empty = PackedBuffer{length = 0, capacity = 0};
    PackedBuffer module_view = PackedBuffer{length = modules.length, capacity = modules.capacity};
    PackedBuffer symbol_view = PackedBuffer{length = symbols.length, capacity = symbols.capacity};
    IrContext context = backend_base_context(project_source, project_root, module_data, module_view,
        source_data, type_data, empty, symbol_data, detail_data, symbol_view, 1);
    context.source = source; context.source_record = source_record; context.module_index = module_index;
    context.function_node = function_node; context.function_symbol = function_owner - 1;
    context.token_data = token_data;
    context.tokens = PackedBuffer{length = tokens.length, capacity = tokens.capacity};
    context.syntax_data = syntax_data;
    context.syntax = PackedBuffer{length = syntax.length, capacity = syntax.capacity};
    ir_select_function_locals(context, function_owner - 1);
    usize parameter = 0; usize ordinal = 0; usize forwarded = 0;
    while parameter < symbols.length {
        if read_record_field(symbol_data, parameter, 0) != resolution_symbol_parameter() ||
            read_record_field(detail_data, parameter, 2) != selected + 1 {
            parameter = parameter + 1; continue;
        }
        IrBounds bounds = ir_argument_bounds(context, call, ordinal);
        if !bounds.valid { return false; }
        if read_record_field(detail_data, parameter, 3) == 1 {
            usize argument = 0; usize out_node = syntax.length;
            while argument < syntax.length {
                if read_record_field(syntax_data, argument, 0) == 51 &&
                    read_record_field(syntax_data, argument, 1) >= bounds.start &&
                    read_record_field(syntax_data, argument, 1) + read_record_field(syntax_data, argument, 2) <= bounds.end &&
                    resolution_smallest_parent(syntax_data, syntax, argument, 38, 999, 998) == call {
                    out_node = argument; break;
                }
                argument = argument + 1;
            }
            if out_node >= syntax.length { return false; }
            usize target = flow_name_symbol(project_source, project_root, module_data, modules,
                source_data, symbol_data, detail_data, symbols, syntax_data, syntax,
                module_index, source_record, out_node, source);
            if target >= symbols.length || read_record_field(symbol_data, target, 0) != resolution_symbol_parameter() ||
                read_record_field(detail_data, target, 2) != function_owner ||
                read_record_field(detail_data, target, 3) != 1 ||
                read_record_field(symbol_data, target, 4) != read_record_field(symbol_data, parameter, 4) ||
                flow_parameter_own(project_source, project_root, source_data, symbol_data, detail_data, target) !=
                    flow_parameter_own(project_source, project_root, source_data, symbol_data, detail_data, parameter) { return false; }
            if sh28_forward_previously_assigned(context, function_node, target, call) { return false; }
            usize index = 0; usize current = 0;
            while current < target {
                if read_record_field(symbol_data, current, 0) == resolution_symbol_parameter() &&
                    read_record_field(detail_data, current, 2) == function_owner &&
                    read_record_field(detail_data, current, 3) == 1 { index = index + 1; }
                current = current + 1;
            }
            if index >= output_count || read_usize(seen, index * size_of(usize)) != 0 { return false; }
            write_usize(seen, index * size_of(usize), 1); forwarded = forwarded + 1;
        } else {
            // An uninitialized caller output cannot also be read or borrowed
            // through an ordinary argument of the forwarding call.
            usize name = 0;
            while name < syntax.length {
                if read_record_field(syntax_data, name, 0) == 27 &&
                    read_record_field(syntax_data, name, 1) >= bounds.start &&
                    read_record_field(syntax_data, name, 1) + read_record_field(syntax_data, name, 2) <= bounds.end {
                    usize used = flow_name_symbol(project_source, project_root, module_data, modules,
                        source_data, symbol_data, detail_data, symbols, syntax_data, syntax,
                        module_index, source_record, name, source);
                    if used < symbols.length && read_record_field(symbol_data, used, 0) == resolution_symbol_parameter() &&
                        read_record_field(detail_data, used, 2) == function_owner && read_record_field(detail_data, used, 3) == 1 { return false; }
                }
                name = name + 1;
            }
        }
        ordinal = ordinal + 1; parameter = parameter + 1;
    }
    return forwarded == output_count && ordinal == read_record_field(syntax_data, call, 4);
}
