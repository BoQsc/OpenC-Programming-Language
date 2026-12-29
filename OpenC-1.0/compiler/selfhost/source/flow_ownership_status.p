import system.memory;
import system.text;

struct FlowOwnershipStatus {
    FlowFieldContext fields;
    usize function_node;
    usize width;
    usize state_first;
    usize state_end;
    ptr byte state_symbols;
    usize node_first;
    usize node_end;
    ptr byte node_index;
    ptr byte metadata;
    ptr byte proofs;
    ptr byte errors;
    PackedBuffer error_count;
    bool checking;
    ptr byte breaks;
    ptr byte continues;
    bool has_break;
    bool has_continue;
    usize break_block;
    usize continue_block;
    usize persistent_block;
}

unsafe usize flow_status_slot(ref FlowOwnershipStatus context, usize symbol) {
    if symbol < context.state_first || symbol >= context.state_end { return context.width; }
    if context.state_end - context.state_first == context.width { return symbol - context.state_first; }
    usize first = 0; usize end = context.width;
    while first < end {
        usize middle = first + (end - first) / 2;
        usize candidate = read_usize(context.state_symbols, middle * 8);
        if candidate < symbol { first = middle + 1; } else { end = middle; }
    }
    if first < context.width && read_usize(context.state_symbols, first * 8) == symbol { return first; }
    return context.width;
}

unsafe usize flow_status_get(ref FlowOwnershipStatus context, ptr byte states, usize symbol, usize field) {
    usize slot = flow_status_slot(context, symbol);
    if slot == context.width { return 0; }
    return read_usize(states, (slot * 6 + field) * 8);
}

unsafe void flow_status_set(ref FlowOwnershipStatus context, ptr byte states, usize symbol, usize field, usize value) {
    usize slot = flow_status_slot(context, symbol);
    if slot == context.width { return; }
    write_usize(states, (slot * 6 + field) * 8, value);
}

unsafe usize flow_status_kind(ref FlowOwnershipStatus context, usize symbol) {
    usize slot = flow_status_slot(context, symbol);
    if slot == context.width { return 0; }
    return read_usize(context.metadata, slot * 16);
}

unsafe usize flow_status_index_get(ref FlowOwnershipStatus context, usize node, usize field) {
    if node < context.node_first || node >= context.node_end { return 0; }
    return read_usize(context.node_index, ((node - context.node_first) * 16 + field) * 8);
}

unsafe void flow_status_index_set(ref FlowOwnershipStatus context, usize node, usize field, usize value) {
    if node < context.node_first || node >= context.node_end { return; }
    write_usize(context.node_index, ((node - context.node_first) * 16 + field) * 8, value);
}

unsafe usize flow_status_parent(ref FlowOwnershipStatus context, usize child, bool control) {
    usize cache_field = 0;
    if control { cache_field = 1; }
    usize cached = flow_status_index_get(context, child, cache_field);
    if cached != 0 { return cached - 1; }
    usize selected = context.fields.syntax.length;
    usize length = cast(usize, 4294967295);
    usize node = context.node_first;
    while node < context.node_end {
        usize kind = read_record_field(context.fields.syntax_data, node, 0);
        bool eligible = kind == 11;
        if control { eligible = (kind >= 14 && kind <= 19) || kind == 24 || kind == 25; }
        if eligible && node != child && semantic_node_contains(context.fields.syntax_data, node, child) {
            usize candidate = read_record_field(context.fields.syntax_data, node, 2);
            if candidate < length { selected = node; length = candidate; }
        }
        node = node + 1;
    }
    flow_status_index_set(context, child, cache_field, selected + 1);
    return selected;
}

unsafe usize flow_status_next(ref FlowOwnershipStatus context, usize block, usize previous) {
    if flow_status_index_get(context, block, 4) == 0 {
        flow_status_index_set(context, block, 4, 1);
        usize node = context.node_first;
        while node < context.node_end {
            if node != block && flow_statement_kind(read_record_field(context.fields.syntax_data, node, 0)) && flow_status_parent(context, node, false) == block {
                usize control = flow_status_parent(context, node, true);
                if control >= context.fields.syntax.length || flow_status_parent(context, control, false) != block {
                    usize before = context.fields.syntax.length;
                    usize linked = flow_status_index_get(context, block, 2);
                    usize start = read_record_field(context.fields.syntax_data, node, 1);
                    while linked != 0 {
                        usize current = linked - 1;
                        usize position = read_record_field(context.fields.syntax_data, current, 1);
                        if position > start || (position == start && current > node) { break; }
                        before = current; linked = flow_status_index_get(context, current, 3);
                    }
                    flow_status_index_set(context, node, 3, linked);
                    if before >= context.fields.syntax.length { flow_status_index_set(context, block, 2, node + 1); }
                    else { flow_status_index_set(context, before, 3, node + 1); }
                }
            }
            node = node + 1;
        }
    }
    usize following = flow_status_index_get(context, block, 2);
    if previous < context.fields.syntax.length { following = flow_status_index_get(context, previous, 3); }
    if following == 0 { return context.fields.syntax.length; }
    return following - 1;
}

unsafe usize flow_status_root(ref FlowOwnershipStatus context, usize node) {
    if node >= context.fields.syntax.length { return context.fields.symbols.length; }
    usize cached = flow_status_index_get(context, node, 7);
    if cached != 0 { return cached - 1; }
    usize token = flow_field_token(context.fields, read_record_field(context.fields.syntax_data, node, 1));
    if token >= context.fields.tokens.length { return context.fields.symbols.length; }
    usize symbol = resolution_find_local(context.fields.project_source, context.fields.project_root,
        context.fields.source_data, context.fields.symbol_data, context.fields.detail_data,
        context.fields.symbols, context.fields.symbol_first, context.fields.symbol_end,
        context.fields.syntax_data, context.fields.syntax, context.fields.source_record,
        context.fields.function_owner, context.fields.source,
        read_record_field(context.fields.token_data, token, 1),
        read_record_field(context.fields.token_data, token, 2),
        read_record_field(context.fields.syntax_data, node, 1));
    flow_status_index_set(context, node, 7, symbol + 1);
    return symbol;
}

unsafe usize flow_status_expression(ref FlowOwnershipStatus context, usize parent, usize start, usize end) {
    usize cache = 8;
    while cache <= 11 {
        usize value = flow_status_index_get(context, parent, cache + 2);
        if value != 0 && flow_status_index_get(context, parent, cache) == start && flow_status_index_get(context, parent, cache + 1) == end { return value - 1; }
        cache = cache + 3;
    }
    usize selected = context.fields.syntax.length;
    usize longest = 0;
    usize node = context.node_first;
    while node < context.node_end {
        usize length = read_record_field(context.fields.syntax_data, node, 2);
        usize position = read_record_field(context.fields.syntax_data, node, 1);
        if node != parent && flow_expression_kind(read_record_field(context.fields.syntax_data, node, 0)) &&
            position >= start && position + length <= end &&
            (selected == context.fields.syntax.length || length > longest || (length == longest && node > selected)) {
            selected = node; longest = length;
        }
        node = node + 1;
    }
    cache = 8;
    if flow_status_index_get(context, parent, 10) != 0 { cache = 11; }
    flow_status_index_set(context, parent, cache, start);
    flow_status_index_set(context, parent, cache + 1, end);
    flow_status_index_set(context, parent, cache + 2, selected + 1);
    return selected;
}

unsafe usize flow_status_aggregate_parent(ref FlowOwnershipStatus context, usize child) {
    usize cached = flow_status_index_get(context, child, 14);
    if cached != 0 { return cached - 1; }
    usize selected = context.fields.syntax.length;
    usize length = cast(usize, 4294967295);
    usize node = context.node_first;
    while node < context.node_end {
        if node != child && read_record_field(context.fields.syntax_data, node, 0) == 48 && semantic_node_contains(context.fields.syntax_data, node, child) {
            usize candidate = read_record_field(context.fields.syntax_data, node, 2);
            if candidate < length { selected = node; length = candidate; }
        }
        node = node + 1;
    }
    flow_status_index_set(context, child, 14, selected + 1);
    return selected;
}

unsafe usize flow_status_first_expression(ref FlowOwnershipStatus context, usize parent, usize start, usize end) {
    usize selected = context.fields.syntax.length;
    usize position = end;
    usize longest = 0;
    usize node = context.node_first;
    while node < context.node_end {
        usize length = read_record_field(context.fields.syntax_data, node, 2);
        usize candidate = read_record_field(context.fields.syntax_data, node, 1);
        if node != parent && flow_expression_kind(read_record_field(context.fields.syntax_data, node, 0)) &&
            candidate >= start && candidate + length <= end &&
            (candidate < position || (candidate == position && length > longest)) {
            selected = node; position = candidate; longest = length;
        }
        node = node + 1;
    }
    return selected;
}

unsafe usize flow_status_argument(ref FlowOwnershipStatus context, usize call, usize ordinal) {
    usize callee = read_record_field(context.fields.syntax_data, call, 3);
    usize finish = read_record_field(context.fields.syntax_data, call, 1) + read_record_field(context.fields.syntax_data, call, 2);
    usize token = flow_field_token(context.fields, read_record_field(context.fields.syntax_data, callee, 1) + read_record_field(context.fields.syntax_data, callee, 2));
    if token < context.fields.tokens.length { token = token + 1; }
    usize beginning = token;
    usize nesting = 0;
    usize argument = 0;
    while token < context.fields.tokens.length {
        usize position = read_record_field(context.fields.token_data, token, 1);
        usize length = read_record_field(context.fields.token_data, token, 2);
        if position >= finish { break; }
        bool closing = span_equals_ascii(context.fields.source, position, length, ")") || span_equals_ascii(context.fields.source, position, length, "]") || span_equals_ascii(context.fields.source, position, length, "}");
        if nesting == 0 && (closing || span_equals_ascii(context.fields.source, position, length, ",")) {
            if argument == ordinal && beginning < token {
                return flow_status_expression(context, call,
                    read_record_field(context.fields.token_data, beginning, 1), position);
            }
            if closing { break; }
            argument = argument + 1; beginning = token + 1;
        }
        if span_equals_ascii(context.fields.source, position, length, "(") || span_equals_ascii(context.fields.source, position, length, "[") || span_equals_ascii(context.fields.source, position, length, "{") { nesting = nesting + 1; }
        else if closing && nesting > 0 { nesting = nesting - 1; }
        token = token + 1;
    }
    return context.fields.syntax.length;
}

unsafe void flow_status_error(ref FlowOwnershipStatus context, usize node, usize rule) {
    if !context.checking || node >= context.fields.syntax.length { return; }
    usize phase = flow_phase_ownership();
    if rule == flow_rule_safe_init() { phase = flow_phase_flow(); }
    flow_record_error(context.errors, context.error_count, context.fields.source_record,
        read_record_field(context.fields.syntax_data, node, 1), read_record_field(context.fields.syntax_data, node, 2), phase, rule);
}

unsafe usize flow_status_alias(ref FlowOwnershipStatus context, ptr byte states, usize symbol) {
    usize current = symbol;
    usize depth = 0;
    while depth < 32 {
        usize alias = flow_status_get(context, states, current, 3);
        if alias == 0 { return current; }
        current = alias - 1; depth = depth + 1;
    }
    return context.fields.symbols.length;
}

unsafe bool flow_status_read(ref FlowOwnershipStatus context, ptr byte states, usize node) {
    usize symbol = flow_status_root(context, node);
    if flow_status_kind(context, symbol) == 0 { return true; }
    if (flow_status_get(context, states, symbol, 0) & cast(usize, 64)) != 0 {
        flow_status_error(context, node, flow_rule_own_use_move());
        if context.proofs != null { write_usize(context.proofs, node * 8, 2); }
        return false;
    }
    usize root = flow_status_alias(context, states, symbol);
    usize flags = flow_status_get(context, states, root, 0);
    bool valid = flags == 2 || flags == 4;
    if context.proofs != null {
        if !valid { write_usize(context.proofs, node * 8, 2); }
        else if read_usize(context.proofs, node * 8) == 0 { write_usize(context.proofs, node * 8, 1); }
    }
    if !valid && flow_status_kind(context, root) == 2 {
        usize rule = flow_rule_own_use_move();
        if (flags & cast(usize, 16)) != 0 { rule = flow_rule_own_use_destroy(); }
        if (flags & cast(usize, 33)) != 0 { rule = flow_rule_safe_init(); }
        flow_status_error(context, node, rule);
    }
    return valid;
}

unsafe void flow_status_consume(ref FlowOwnershipStatus context, ptr byte states, usize node, usize cleanup) {
    usize token = flow_field_token(context.fields, read_record_field(context.fields.syntax_data, node, 1));
    usize end = read_record_field(context.fields.syntax_data, node, 1) + read_record_field(context.fields.syntax_data, node, 2);
    bool field = read_record_field(context.fields.syntax_data, node, 0) == 27 && token + 1 < context.fields.tokens.length &&
        read_record_field(context.fields.token_data, token + 1, 1) < end && span_equals_ascii(context.fields.source,
            read_record_field(context.fields.token_data, token + 1, 1), read_record_field(context.fields.token_data, token + 1, 2), ".");
    if field {
        FlowFieldPath path = flow_field_path(context.fields, node, false);
        if !path.found || !path.owned { flow_status_error(context, node, flow_rule_own_use_move()); }
        return;
    }
    usize symbol = flow_status_root(context, node);
    if flow_status_kind(context, symbol) == 0 { return; }
    if flow_status_kind(context, symbol) == 3 { flow_status_error(context, node, flow_rule_own_use_move()); return; }
    usize root = flow_status_alias(context, states, symbol);
    usize kind = flow_status_kind(context, root);
    if kind != 2 {
        if kind == 3 { flow_status_error(context, node, flow_rule_own_use_move()); }
        return;
    }
    usize flags = flow_status_get(context, states, root, 0);
    if flags != 2 {
        usize rule = flow_rule_own_use_move();
        if (flags & cast(usize, 4)) != 0 { rule = flow_rule_own_cleanup_reserved(); }
        if (flags & cast(usize, 33)) != 0 { rule = flow_rule_safe_init(); }
        flow_status_error(context, node, rule); return;
    }
    usize next = 8;
    if cleanup != 0 { next = 4; }
    flow_status_set(context, states, root, 0, next);
    flow_status_set(context, states, root, 4, cleanup);
    if cleanup == 0 { flow_status_invalidate_aliases(context, states, root); }
}

unsafe void flow_status_invalidate_aliases(ref FlowOwnershipStatus context, ptr byte states, usize owner) {
    usize local = 0;
    while local < context.width {
        usize symbol = read_usize(context.state_symbols, local * 8);
        if flow_status_get(context, states, symbol, 3) != 0 && flow_status_alias(context, states, symbol) == owner {
            flow_status_set(context, states, symbol, 0, 64);
        }
        local = local + 1;
    }
}

unsafe ptr byte flow_status_clone(ref FlowOwnershipStatus context, ptr byte source) {
    ptr byte result = memory.alloc(context.width * 48);
    usize index = 0;
    while index < context.width * 6 { write_usize(result, index * 8, read_usize(source, index * 8)); index = index + 1; }
    return result;
}

unsafe void flow_status_copy(ref FlowOwnershipStatus context, ptr byte destination, ptr byte source) {
    usize index = 0;
    while index < context.width * 6 { write_usize(destination, index * 8, read_usize(source, index * 8)); index = index + 1; }
}

unsafe void flow_status_merge(ref FlowOwnershipStatus context, ptr byte destination, ptr byte other) {
    usize local = 0;
    while local < context.width {
        usize symbol = read_usize(context.state_symbols, local * 8);
        flow_status_set(context, destination, symbol, 0, flow_status_get(context, destination, symbol, 0) | flow_status_get(context, other, symbol, 0));
        usize field = 1;
        while field < 6 {
            if flow_status_get(context, destination, symbol, field) != flow_status_get(context, other, symbol, field) { flow_status_set(context, destination, symbol, field, 0); }
            field = field + 1;
        }
        local = local + 1;
    }
}
