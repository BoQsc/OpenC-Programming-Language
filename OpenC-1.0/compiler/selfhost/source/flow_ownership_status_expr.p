import system.memory;
import system.text;

unsafe usize flow_status_member(ref FlowOwnershipStatus context, usize node, text member) {
    if node >= context.fields.syntax.length || read_record_field(context.fields.syntax_data, node, 0) != 27 { return context.fields.symbols.length; }
    usize symbol = flow_status_root(context, node);
    if symbol >= context.fields.symbols.length || read_record_field(context.fields.symbol_data, symbol, 4) != semantic_type_status() { return context.fields.symbols.length; }
    usize token = flow_field_token(context.fields, read_record_field(context.fields.syntax_data, node, 1));
    usize end = read_record_field(context.fields.syntax_data, node, 1) + read_record_field(context.fields.syntax_data, node, 2);
    if token + 2 >= context.fields.tokens.length { return context.fields.symbols.length; }
    if !span_equals_ascii(context.fields.source, read_record_field(context.fields.token_data, token + 1, 1), read_record_field(context.fields.token_data, token + 1, 2), ".") ||
        !span_equals_ascii(context.fields.source, read_record_field(context.fields.token_data, token + 2, 1), read_record_field(context.fields.token_data, token + 2, 2), member) ||
        read_record_field(context.fields.token_data, token + 2, 1) + read_record_field(context.fields.token_data, token + 2, 2) != end { return context.fields.symbols.length; }
    return symbol;
}

unsafe bool flow_status_refine(ref FlowOwnershipStatus context, ptr byte states, usize node, bool success, usize depth) {
    if node >= context.fields.syntax.length || depth > 64 { return true; }
    usize kind = read_record_field(context.fields.syntax_data, node, 0);
    usize start = read_record_field(context.fields.syntax_data, node, 1);
    usize end = start + read_record_field(context.fields.syntax_data, node, 2);
    if kind == 32 { return span_equals_ascii(context.fields.source, start, end - start, "true") == success; }
    if kind == 35 && flow_node_operator(context.fields.source, context.fields.syntax_data, node, "!") {
        return flow_status_refine(context, states, flow_status_expression(context, node, start + 1, end), !success, depth + 1);
    }
    if kind == 36 {
        usize operator_start = read_record_field(context.fields.syntax_data, node, 3);
        usize operator_end = operator_start + read_record_field(context.fields.syntax_data, node, 4);
        usize left = flow_status_expression(context, node, start, operator_start);
        usize right = flow_status_expression(context, node, operator_end, end);
        bool conjunction = flow_node_operator(context.fields.source, context.fields.syntax_data, node, "&&");
        bool disjunction = flow_node_operator(context.fields.source, context.fields.syntax_data, node, "||");
        if conjunction || disjunction {
            if success == conjunction {
                return flow_status_refine(context, states, left, success, depth + 1) && flow_status_refine(context, states, right, success, depth + 1);
            }
            ptr byte alternate = flow_status_clone(context, states); scope memory.free(alternate);
            bool first = flow_status_refine(context, states, left, success, depth + 1);
            bool second = flow_status_refine(context, alternate, left, !success, depth + 1) && flow_status_refine(context, alternate, right, success, depth + 1);
            if first && second { flow_status_merge(context, states, alternate); }
            else if second { flow_status_copy(context, states, alternate); }
            return first || second;
        }
        bool equal = flow_node_operator(context.fields.source, context.fields.syntax_data, node, "==");
        bool unequal = flow_node_operator(context.fields.source, context.fields.syntax_data, node, "!=");
        if equal || unequal {
            usize carrier = flow_status_member(context, left, "code");
            usize literal_node = right;
            if carrier >= context.fields.symbols.length { carrier = flow_status_member(context, right, "code"); literal_node = left; }
            if carrier < context.fields.symbols.length && literal_node < context.fields.syntax.length {
                ResolutionInteger number = resolution_parse_integer(context.fields.source,
                    read_record_field(context.fields.syntax_data, literal_node, 1), read_record_field(context.fields.syntax_data, literal_node, 2));
                if number.valid {
                    if number.value == 0 { return flow_status_refine_carrier(context, states, carrier, success == equal); }
                    if success == equal { return flow_status_refine_carrier(context, states, carrier, false); }
                }
            }
        }
        if (equal || unequal) && right < context.fields.syntax.length && read_record_field(context.fields.syntax_data, right, 0) == 32 {
            bool literal = span_equals_ascii(context.fields.source, read_record_field(context.fields.syntax_data, right, 1), read_record_field(context.fields.syntax_data, right, 2), "true");
            bool wanted = success == equal;
            if !literal { wanted = !wanted; }
            return flow_status_refine(context, states, left, wanted, depth + 1);
        }
    }
    return flow_status_refine_carrier(context, states, flow_status_member(context, node, "ok"), success);
}

unsafe bool flow_status_refine_carrier(ref FlowOwnershipStatus context, ptr byte states, usize carrier, bool success) {
    if carrier >= context.fields.symbols.length { return true; }
    usize known = flow_status_get(context, states, carrier, 5);
    usize truth = 2;
    if success { truth = 1; }
    if known != 0 && known != truth { return false; }
    usize lineage = flow_status_get(context, states, carrier, 2);
    flow_status_set(context, states, carrier, 5, truth);
    if lineage == 0 { return true; }
    usize local = 0;
    while local < context.width {
        usize symbol = read_usize(context.state_symbols, local * 8);
        if flow_status_get(context, states, symbol, 2) == lineage { flow_status_set(context, states, symbol, 5, truth); }
        if flow_status_get(context, states, symbol, 1) == lineage {
            usize before = flow_status_get(context, states, symbol, 0);
            usize flags = 1;
            if success {
                flags = before & ~cast(usize, 33);
                if (before & cast(usize, 32)) != 0 { flags = flags | 2; }
            } else if (before & cast(usize, 33)) == 0 { return false; }
            if flags == 0 { return false; }
            flow_status_set(context, states, symbol, 0, flags);
        }
        local = local + 1;
    }
    return true;
}

unsafe usize flow_status_intrinsic_outputs(ref FlowOwnershipStatus context, usize node) {
    usize callee = read_record_field(context.fields.syntax_data, node, 3);
    if callee >= context.fields.syntax.length || flow_status_root(context, callee) < context.fields.symbols.length { return 0; }
    if !flow_call_is_status_builtin(context.fields.syntax_data, context.fields.syntax, node, context.fields.source) { return 0; }
    usize start = read_record_field(context.fields.syntax_data, callee, 1);
    usize length = read_record_field(context.fields.syntax_data, callee, 2);
    usize count = read_record_field(context.fields.syntax_data, node, 4);
    text name = project_slice(context.fields.source, start, length);
    if count == 3 && (name == "text.scalar_at" || name == "system.text.scalar_at" || name == "text.byte_at" || name == "system.text.byte_at") { return 4; }
    if count == 4 && (name == "text.slice" || name == "system.text.slice") { return 8; }
    if count == 3 && (name == "process.run" || name == "system.process.run" || name == "file.read_bytes_raw" || name == "system.file.read_bytes_raw") { return 6; }
    if count == 2 && (name == "file.read_text" || name == "system.file.read_text" || name == "file.read_text_cached" || name == "system.file.read_text_cached" || name == "file.read_bytes" || name == "system.file.read_bytes") { return 2; }
    return 0;
}

unsafe usize flow_status_call(ref FlowOwnershipStatus context, ptr byte states, usize node, usize cleanup, usize depth) {
    usize selected = flow_field_call_selection(context.fields, node);
    usize count = read_record_field(context.fields.syntax_data, node, 4);
    usize linked = 0;
    if selected < context.fields.symbols.length { linked = read_usize(context.fields.member_first, (selected + 1) * 8); }
    usize intrinsic_outputs = 0;
    if selected >= context.fields.symbols.length { intrinsic_outputs = flow_status_intrinsic_outputs(context, node); }
    bool status_result = intrinsic_outputs != 0 || (selected < context.fields.symbols.length && read_record_field(context.fields.symbol_data, selected, 4) == semantic_type_status());
    bool has_output = false;
    usize ordinal = 0;
    while ordinal < count {
        usize argument = flow_status_argument(context, node, ordinal);
        usize parameter = context.fields.symbols.length;
        if linked != 0 { parameter = linked - 1; linked = read_usize(context.fields.member_next, parameter * 8); }
        if argument < context.fields.syntax.length {
            usize kind = read_record_field(context.fields.syntax_data, argument, 0);
            bool output_parameter = parameter < context.fields.symbols.length && read_record_field(context.fields.detail_data, parameter, 3) == 1;
            if ordinal < 8 && (intrinsic_outputs & (cast(usize, 1) << cast(u32, ordinal))) != 0 { output_parameter = true; }
            if kind == 51 && status_result && output_parameter {
                usize output = flow_status_root(context, argument);
                if flow_status_kind(context, output) != 0 {
                    usize flags = flow_status_get(context, states, output, 0);
                    if flow_status_kind(context, output) == 2 && (flags & cast(usize, 38)) != 0 { flow_status_error(context, argument, flow_rule_own_overwrite()); }
                    flow_status_set(context, states, output, 0, 32);
                    flow_status_set(context, states, output, 1, node + 1);
                    flow_status_set(context, states, output, 3, 0);
                    has_output = true;
                }
            } else {
                flow_status_eval(context, states, argument, 0, depth + 1);
                if parameter < context.fields.symbols.length && flow_field_owned_declaration(context.fields, parameter) {
                    flow_status_consume(context, states, argument, cleanup);
                }
            }
        }
        ordinal = ordinal + 1;
    }
    if has_output { return node + 1; }
    return 0;
}

unsafe usize flow_status_eval(ref FlowOwnershipStatus context, ptr byte states, usize node, usize cleanup, usize depth) {
    if node >= context.fields.syntax.length || depth > 64 { return 0; }
    usize kind = read_record_field(context.fields.syntax_data, node, 0);
    usize start = read_record_field(context.fields.syntax_data, node, 1);
    usize end = start + read_record_field(context.fields.syntax_data, node, 2);
    if kind == 27 {
        flow_status_read(context, states, node);
        usize symbol = flow_status_root(context, node);
        if symbol < context.fields.symbols.length && read_record_field(context.fields.symbol_data, symbol, 4) == semantic_type_status() { return flow_status_get(context, states, symbol, 2); }
        return 0;
    }
    if kind == 38 { return flow_status_call(context, states, node, cleanup, depth + 1); }
    if kind == 51 || kind == 46 { return 0; }
    if kind == 37 {
        usize operation = read_record_field(context.fields.syntax_data, node, 3);
        usize right = flow_status_expression(context, node, operation + read_record_field(context.fields.syntax_data, node, 4), end);
        usize left = flow_status_expression(context, node, start, operation);
        usize lineage = flow_status_eval(context, states, right, 0, depth + 1);
        usize destination = flow_status_root(context, left);
        bool simple = destination < context.fields.symbols.length && left < context.fields.syntax.length && read_record_field(context.fields.syntax_data, left, 2) == read_record_field(context.fields.symbol_data, destination, 3);
        if flow_status_kind(context, destination) != 0 && simple {
            if flow_status_kind(context, destination) == 2 {
                if (flow_status_get(context, states, destination, 0) & cast(usize, 38)) != 0 { flow_status_error(context, left, flow_rule_own_overwrite()); }
                if right < context.fields.syntax.length && read_record_field(context.fields.syntax_data, right, 0) == 27 { flow_status_consume(context, states, right, 0); }
            }
            flow_status_set(context, states, destination, 0, 2);
            flow_status_set(context, states, destination, 1, 0);
            flow_status_set(context, states, destination, 2, lineage);
            flow_status_set(context, states, destination, 5, 0);
        } else { flow_status_eval(context, states, left, 0, depth + 1); }
        return lineage;
    }
    if kind == 36 {
        usize operation = read_record_field(context.fields.syntax_data, node, 3);
        usize left = flow_status_expression(context, node, start, operation);
        usize right = flow_status_expression(context, node, operation + read_record_field(context.fields.syntax_data, node, 4), end);
        flow_status_eval(context, states, left, 0, depth + 1);
        bool conjunction = flow_node_operator(context.fields.source, context.fields.syntax_data, node, "&&");
        bool disjunction = flow_node_operator(context.fields.source, context.fields.syntax_data, node, "||");
        if conjunction || disjunction {
            ptr byte evaluated = flow_status_clone(context, states); scope memory.free(evaluated);
            bool evaluate = flow_status_refine(context, evaluated, left, conjunction, depth + 1);
            bool skipped = flow_status_refine(context, states, left, !conjunction, depth + 1);
            if evaluate { flow_status_eval(context, evaluated, right, 0, depth + 1); }
            if evaluate && skipped { flow_status_merge(context, states, evaluated); }
            else if evaluate { flow_status_copy(context, states, evaluated); }
        } else { flow_status_eval(context, states, right, 0, depth + 1); }
        return 0;
    }
    if kind == 45 {
        usize value = flow_status_expression(context, node, start + 7, end - 1);
        flow_status_eval(context, states, value, 0, depth + 1);
        usize symbol = flow_status_root(context, value);
        if flow_status_kind(context, symbol) != 0 {
            usize flags = flow_status_get(context, states, symbol, 0);
            if (flags & cast(usize, 4)) != 0 { flow_status_error(context, node, flow_rule_own_double_discharge()); }
            if cleanup != 0 {
                flow_status_set(context, states, symbol, 0, 4);
                flow_status_set(context, states, symbol, 4, cleanup);
            } else { flow_status_set(context, states, symbol, 0, 16); }
        }
        return 0;
    }
    if kind == 48 {
        usize field = context.node_first;
        while field < context.node_end {
            if read_record_field(context.fields.syntax_data, field, 0) == 49 && semantic_node_contains(context.fields.syntax_data, node, field) &&
                flow_status_aggregate_parent(context, field) == node {
                usize value = flow_status_expression(context, field, read_record_field(context.fields.syntax_data, field, 1), read_record_field(context.fields.syntax_data, field, 1) + read_record_field(context.fields.syntax_data, field, 2));
                flow_status_eval(context, states, value, 0, depth + 1);
                usize position = read_record_field(context.fields.syntax_data, field, 1);
                usize token = flow_field_token(context.fields, position);
                if token > 0 && span_equals_ascii(context.fields.source, read_record_field(context.fields.token_data, token - 1, 1), read_record_field(context.fields.token_data, token - 1, 2), "own") { flow_status_consume(context, states, value, 0); }
            }
            field = field + 1;
        }
        return 0;
    }
    usize cursor = start;
    while cursor < end {
        usize child = flow_status_first_expression(context, node, cursor, end);
        if child >= context.fields.syntax.length { break; }
        flow_status_eval(context, states, child, 0, depth + 1);
        cursor = read_record_field(context.fields.syntax_data, child, 1) + read_record_field(context.fields.syntax_data, child, 2);
    }
    return 0;
}
