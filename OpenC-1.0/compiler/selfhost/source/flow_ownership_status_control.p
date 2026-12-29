import system.memory;
import system.text;

unsafe usize flow_status_branch(ref FlowOwnershipStatus context, usize parent, usize ordinal) {
    if ordinal < 2 {
        usize cached = flow_status_index_get(context, parent, 5 + ordinal);
        if cached != 0 { return cached - 1; }
    }
    usize selected = context.fields.syntax.length;
    usize after = 0;
    usize count = 0;
    usize parent_block = flow_status_parent(context, parent, false);
    while count <= ordinal {
        usize position = cast(usize, 4294967295);
        selected = context.fields.syntax.length;
        usize node = context.node_first;
        while node < context.node_end {
            usize start = read_record_field(context.fields.syntax_data, node, 1);
            usize kind = read_record_field(context.fields.syntax_data, node, 0);
            if (kind == 11 || kind == 14) && node != parent && start >= after && start < position && semantic_node_contains(context.fields.syntax_data, parent, node) {
                bool branch_kind = kind == 11;
                if kind == 14 && flow_status_parent(context, node, false) == parent_block { branch_kind = true; }
                if branch_kind && flow_status_parent(context, node, true) == parent {
                    selected = node; position = start;
                }
            }
            node = node + 1;
        }
        if selected >= context.fields.syntax.length {
            if ordinal < 2 { flow_status_index_set(context, parent, 5 + ordinal, selected + 1); }
            return selected;
        }
        after = position + 1; count = count + 1;
    }
    if ordinal < 2 { flow_status_index_set(context, parent, 5 + ordinal, selected + 1); }
    return selected;
}

unsafe void flow_status_close(ref FlowOwnershipStatus context, ptr byte states, usize block, bool exiting) {
    usize local = 0;
    while local < context.width {
        usize symbol = read_usize(context.state_symbols, local * 8);
        usize flags = flow_status_get(context, states, symbol, 0);
        if (flags & cast(usize, 4)) != 0 && (exiting || flow_status_get(context, states, symbol, 4) == block + 1) {
            flow_status_set(context, states, symbol, 0, (flags & ~cast(usize, 4)) | 8);
            flow_status_invalidate_aliases(context, states, symbol);
            flags = flow_status_get(context, states, symbol, 0);
        }
        usize declaration_kind = read_record_field(context.fields.symbol_data, symbol, 0);
        if context.persistent_block != 0 && declaration_kind == resolution_symbol_variable() &&
            read_usize(context.metadata, flow_status_slot(context, symbol) * 16 + 8) == context.persistent_block { local = local + 1; continue; }
        bool responsible = declaration_kind == resolution_symbol_variable();
        if declaration_kind == resolution_symbol_parameter() {
            responsible = !flow_field_owned_declaration(context.fields, symbol) && read_record_field(context.fields.detail_data, symbol, 3) != 1;
        }
        if flow_status_kind(context, symbol) == 2 && responsible &&
            (exiting || read_usize(context.metadata, flow_status_slot(context, symbol) * 16 + 8) == block + 1) {
            if (flags & cast(usize, 34)) != 0 {
                flow_status_error(context, read_record_field(context.fields.detail_data, symbol, 1), flow_rule_own_exit());
            }
            flow_status_set(context, states, symbol, 0, 8);
        }
        local = local + 1;
    }
}

unsafe usize flow_status_statement(ref FlowOwnershipStatus context, ptr byte states, usize node, usize block, usize depth) {
    if node >= context.fields.syntax.length || depth > 64 { return 0; }
    usize kind = read_record_field(context.fields.syntax_data, node, 0);
    usize start = read_record_field(context.fields.syntax_data, node, 1);
    usize end = start + read_record_field(context.fields.syntax_data, node, 2);
    if kind == 11 { return flow_status_block(context, states, node, depth + 1); }
    if kind == 14 {
        usize first = flow_status_branch(context, node, 0);
        usize second = flow_status_branch(context, node, 1);
        usize condition_end = end;
        if first < context.fields.syntax.length { condition_end = read_record_field(context.fields.syntax_data, first, 1); }
        usize condition = flow_status_expression(context, node, start + 2, condition_end);
        flow_status_eval(context, states, condition, 0, 0);
        ptr byte left = flow_status_clone(context, states); scope memory.free(left);
        ptr byte right = flow_status_clone(context, states); scope memory.free(right);
        bool left_live = flow_status_refine(context, left, condition, true, 0);
        bool right_live = flow_status_refine(context, right, condition, false, 0);
        if left_live && first < context.fields.syntax.length { left_live = flow_status_statement(context, left, first, block, depth + 1) == 0; }
        if right_live && second < context.fields.syntax.length { right_live = flow_status_statement(context, right, second, block, depth + 1) == 0; }
        if left_live { flow_status_copy(context, states, left); if right_live { flow_status_merge(context, states, right); } }
        else if right_live { flow_status_copy(context, states, right); }
        if !left_live && !right_live { return 22; }
        return 0;
    }
    if kind == 15 || kind == 16 {
        usize body = flow_status_branch(context, node, 0);
        if body >= context.fields.syntax.length { return 0; }
        usize condition = flow_status_expression(context, node, start + 2, read_record_field(context.fields.syntax_data, body, 1));
        ptr byte entry = flow_status_clone(context, states); scope memory.free(entry);
        ptr byte breaks = flow_status_clone(context, states); scope memory.free(breaks);
        ptr byte continues = flow_status_clone(context, states); scope memory.free(continues);
        FlowOwnershipStatus loop = context;
        loop.breaks = breaks; loop.continues = continues; loop.has_break = false; loop.has_continue = false;
        loop.break_block = body + 1; loop.continue_block = body + 1;
        usize iteration = 0;
        bool changed = true;
        while changed && iteration <= context.width * 8 + 8 {
            ptr byte incoming = flow_status_clone(loop, entry); scope memory.free(incoming);
            ptr byte before = flow_status_clone(loop, entry); scope memory.free(before);
            flow_status_eval(loop, before, condition, 0, 0);
            ptr byte running = flow_status_clone(loop, before); scope memory.free(running);
            if flow_status_refine(loop, running, condition, true, 0) {
                usize outcome = flow_status_block(loop, running, body, depth + 1);
                if outcome == 0 { flow_status_merge(loop, entry, running); }
                if loop.has_continue { flow_status_merge(loop, entry, continues); }
            }
            changed = false;
            usize word = 0;
            while word < context.width * 6 {
                if read_usize(incoming, word * 8) != read_usize(entry, word * 8) { changed = true; }
                word = word + 1;
            }
            iteration = iteration + 1;
        }
        if changed { flow_status_error(loop, node, flow_rule_own_exit()); }
        flow_status_eval(loop, entry, condition, 0, 0);
        bool exits = flow_status_refine(loop, entry, condition, false, 0);
        if exits { flow_status_copy(context, states, entry); if loop.has_break { flow_status_merge(context, states, breaks); } }
        else if loop.has_break { flow_status_copy(context, states, breaks); }
        context.error_count = loop.error_count;
        if !exits && !loop.has_break { return 22; }
        return 0;
    }
    if kind == 17 {
        usize first_case = end;
        usize scan = context.node_first;
        bool has_default = false;
        while scan < context.node_end {
            usize label = read_record_field(context.fields.syntax_data, scan, 0);
            if (label == 18 || label == 19) && flow_status_parent(context, scan, true) == node {
                usize position = read_record_field(context.fields.syntax_data, scan, 1);
                if position < first_case { first_case = position; }
                if label == 19 { has_default = true; }
            }
            scan = scan + 1;
        }
        flow_status_eval(context, states, flow_status_expression(context, node, start + 6, first_case), 0, 0);
        ptr byte joined = flow_status_clone(context, states); scope memory.free(joined);
        bool reachable = !has_default;
        scan = context.node_first;
        while scan < context.node_end {
            usize label = read_record_field(context.fields.syntax_data, scan, 0);
            if (label == 18 || label == 19) && flow_status_parent(context, scan, true) == node {
                ptr byte branch = flow_status_clone(context, states); scope memory.free(branch);
                usize body = flow_status_branch(context, scan, 0);
                usize outcome = 0;
                FlowOwnershipStatus arm = context;
                ptr byte stopped = flow_status_clone(context, branch); scope memory.free(stopped);
                arm.breaks = stopped; arm.has_break = false; arm.break_block = body + 1;
                if body < context.fields.syntax.length { outcome = flow_status_block(arm, branch, body, depth + 1); }
                context.error_count = arm.error_count;
                if arm.has_break {
                    if reachable { flow_status_merge(context, joined, stopped); }
                    else { flow_status_copy(context, joined, stopped); reachable = true; }
                }
                if outcome == 0 || outcome == 20 {
                    if reachable { flow_status_merge(context, joined, branch); }
                    else { flow_status_copy(context, joined, branch); reachable = true; }
                }
            }
            scan = scan + 1;
        }
        if reachable { flow_status_copy(context, states, joined); return 0; }
        return 22;
    }
    if kind == 24 || kind == 25 {
        usize body = flow_status_branch(context, node, 0);
        if body < context.fields.syntax.length { return flow_status_block(context, states, body, depth + 1); }
        return 0;
    }
    if kind == 12 {
        usize binding = resolution_find_owner_symbol(context.fields.symbol_data, context.fields.detail_data, context.fields.symbols,
            context.fields.source_record, node, resolution_symbol_variable(), 0);
        usize initializer = flow_status_expression(context, node,
            read_record_field(context.fields.syntax_data, node, 3) + read_record_field(context.fields.syntax_data, node, 4), end);
        if binding != 0 {
            usize symbol = binding - 1;
            flow_status_set(context, states, symbol, 0, 1);
            flow_status_set(context, states, symbol, 1, 0);
            flow_status_set(context, states, symbol, 2, 0);
            flow_status_set(context, states, symbol, 3, 0);
            flow_status_set(context, states, symbol, 5, 0);
            usize lineage = flow_status_eval(context, states, initializer, 0, 0);
            if initializer < context.fields.syntax.length {
                flow_status_set(context, states, symbol, 0, 2);
                flow_status_set(context, states, symbol, 2, lineage);
                if flow_status_kind(context, symbol) == 2 && read_record_field(context.fields.syntax_data, initializer, 0) == 27 { flow_status_consume(context, states, initializer, 0); }
                if flow_status_kind(context, symbol) == 3 {
                    usize root = flow_status_root(context, initializer);
                    if flow_status_kind(context, root) != 0 { flow_status_set(context, states, symbol, 3, root + 1); }
                }
            }
        }
        return 0;
    }
    usize expression = flow_status_expression(context, node, start, end);
    if kind == 23 { flow_status_eval(context, states, expression, block + 1, 0); return 0; }
    flow_status_eval(context, states, expression, 0, 0);
    if kind == 22 {
        usize function_type = read_record_field(context.fields.symbol_data, context.fields.function_owner - 1, 4);
        if semantic_type_resource(context.fields.type_data, function_type) && expression < context.fields.syntax.length && read_record_field(context.fields.syntax_data, expression, 0) == 27 { flow_status_consume(context, states, expression, 0); }
        flow_status_close(context, states, block, true);
        return 22;
    }
    if kind == 20 || kind == 21 {
        usize target = context.break_block;
        if kind == 21 { target = context.continue_block; }
        usize current = block;
        while current < context.fields.syntax.length {
            flow_status_close(context, states, current, false);
            if target == 0 || current + 1 == target { break; }
            current = flow_status_parent(context, current, false);
        }
        if kind == 20 && context.breaks != null {
            if context.has_break { flow_status_merge(context, context.breaks, states); }
            else { flow_status_copy(context, context.breaks, states); context.has_break = true; }
        }
        if kind == 21 && context.continues != null {
            if context.has_continue { flow_status_merge(context, context.continues, states); }
            else { flow_status_copy(context, context.continues, states); context.has_continue = true; }
        }
        return kind;
    }
    return 0;
}

unsafe usize flow_status_block(ref FlowOwnershipStatus context, ptr byte states, usize block, usize depth) {
    if depth > 64 { flow_status_error(context, block, flow_rule_own_exit()); return 22; }
    usize previous = context.fields.syntax.length;
    while true {
        usize statement = flow_status_next(context, block, previous);
        if statement >= context.fields.syntax.length { break; }
        usize outcome = flow_status_statement(context, states, statement, block, depth + 1);
        if outcome != 0 { return outcome; }
        previous = statement;
    }
    flow_status_close(context, states, block, false);
    return 0;
}

unsafe void flow_ownership_status_analyze(ref FlowFieldContext fields, usize function_node, ptr byte proofs,
    bool checking, ptr byte error_data, ref PackedBuffer errors, bool persistent_entry) {
    usize width = 0;
    usize state_first = fields.symbol_end;
    usize state_end = fields.symbol_first;
    usize symbol = fields.symbol_first;
    while symbol < fields.symbol_end {
        usize kind = read_record_field(fields.symbol_data, symbol, 0);
        if read_record_field(fields.detail_data, symbol, 2) == fields.function_owner &&
            (kind == resolution_symbol_variable() || kind == resolution_symbol_parameter()) {
            if state_first > symbol { state_first = symbol; }
            state_end = symbol + 1; width = width + 1;
        }
        symbol = symbol + 1;
    }
    if width == 0 { return; }
    usize node_first = fields.syntax.length;
    usize node_end = 0;
    usize node = 0;
    while node < fields.syntax.length {
        if semantic_node_contains(fields.syntax_data, function_node, node) {
            if node_first > node { node_first = node; }
            node_end = node + 1;
        }
        node = node + 1;
    }
    ptr byte locals = memory.alloc(width * 8); scope memory.free(locals);
    ptr byte metadata = memory.alloc(width * 16); scope memory.free(metadata);
    ptr byte states = memory.alloc(width * 48); scope memory.free(states);
    ptr byte node_index = memory.alloc((node_end - node_first) * 128); scope memory.free(node_index);
    usize offset = 0;
    while offset < (node_end - node_first) * 16 { write_usize(node_index, offset * 8, 0); offset = offset + 1; }
    FlowOwnershipStatus context = FlowOwnershipStatus{fields = fields, function_node = function_node, width = width,
        state_first = state_first, state_end = state_end, state_symbols = ir_pointer_alias(locals),
        node_first = node_first, node_end = node_end, node_index = ir_pointer_alias(node_index),
        metadata = ir_pointer_alias(metadata), proofs = ir_pointer_alias(proofs), errors = ir_pointer_alias(error_data),
        error_count = errors, checking = checking, breaks = null, continues = null, has_break = false, has_continue = false, break_block = 0, continue_block = 0, persistent_block = 0};
    usize local = 0;
    symbol = state_first;
    while symbol < state_end {
        usize declaration_kind = read_record_field(fields.symbol_data, symbol, 0);
        if read_record_field(fields.detail_data, symbol, 2) == fields.function_owner &&
            (declaration_kind == resolution_symbol_variable() || declaration_kind == resolution_symbol_parameter()) {
            write_usize(locals, local * 8, symbol);
            local = local + 1;
        }
        symbol = symbol + 1;
    }
    local = 0;
    while local < width {
        symbol = read_usize(locals, local * 8);
        usize kind = 1;
        usize type_id = read_record_field(fields.symbol_data, symbol, 4);
        if flow_symbol_resource_type(fields.type_data, fields.symbol_data, symbol) || flow_field_owned_declaration(fields, symbol) { kind = 2; }
        else if read_record_field(fields.type_data, type_id, 0) == 12 && semantic_type_resource(fields.type_data, read_record_field(fields.type_data, type_id, 1)) { kind = 3; }
        usize block = flow_status_parent(context, read_record_field(fields.detail_data, symbol, 1), false);
        write_usize(metadata, local * 16, kind);
        write_usize(metadata, local * 16 + 8, block + 1);
        usize field = 0;
        while field < 6 { flow_status_set(context, states, symbol, field, 0); field = field + 1; }
        usize flags = 1;
        if read_record_field(fields.symbol_data, symbol, 0) == resolution_symbol_parameter() && read_record_field(fields.detail_data, symbol, 3) != 1 { flags = 2; }
        flow_status_set(context, states, symbol, 0, flags);
        local = local + 1;
    }
    usize body = flow_largest_direct_block(fields.syntax_data, fields.syntax, function_node);
    if body < fields.syntax.length {
        if persistent_entry { context.persistent_block = body + 1; }
        if flow_status_block(context, states, body, 0) == 0 { flow_status_close(context, states, body, true); }
    }
    errors = context.error_count;
}

unsafe void flow_ownership_status_initialization(text project_source, text project_root, ptr byte module_data, ref PackedBuffer modules,
    ptr byte source_data, ptr byte type_data, ptr byte symbol_data, ptr byte detail_data, ref PackedBuffer symbols,
    ptr byte token_data, ref PackedBuffer tokens,
    ptr byte syntax_data, ref PackedBuffer syntax, usize module_index, usize source_record, usize function_node,
    usize function_owner, usize symbol_first, usize symbol_end, text source, ptr byte proofs) {
    bool has_output = false;
    usize output_node = 0;
    while output_node < syntax.length && !has_output {
        has_output = read_record_field(syntax_data, output_node, 0) == 51 && semantic_node_contains(syntax_data, function_node, output_node);
        output_node = output_node + 1;
    }
    if !has_output { return; }
    ptr byte member_first = memory.alloc((symbols.length + 1) * 8); scope memory.free(member_first);
    ptr byte member_next = memory.alloc((symbols.length + 1) * 8); scope memory.free(member_next);
    ptr byte declaration_modes = memory.alloc((symbols.length + 1) * 8); scope memory.free(declaration_modes);
    ptr byte call_selections = memory.alloc((syntax.length + 1) * 8); scope memory.free(call_selections);
    ptr byte name_nodes = memory.alloc((tokens.length + 1) * 8); scope memory.free(name_nodes);
    ptr byte name_next = memory.alloc((syntax.length + 1) * 8); scope memory.free(name_next);
    FlowFieldContext fields = FlowFieldContext{project_source = project_source, project_root = project_root, source = source,
        module_data = ir_pointer_alias(module_data), modules = modules, source_data = ir_pointer_alias(source_data),
        type_data = ir_pointer_alias(type_data), symbol_data = ir_pointer_alias(symbol_data), detail_data = ir_pointer_alias(detail_data), symbols = symbols,
        token_data = ir_pointer_alias(token_data), tokens = tokens, syntax_data = ir_pointer_alias(syntax_data), syntax = syntax,
        module_index = module_index, source_record = source_record, function_owner = function_owner,
        symbol_first = symbol_first, symbol_end = symbol_end, member_first = ir_pointer_alias(member_first), member_next = ir_pointer_alias(member_next),
        declaration_modes = ir_pointer_alias(declaration_modes), call_selections = ir_pointer_alias(call_selections), name_nodes = ir_pointer_alias(name_nodes),
        name_next = ir_pointer_alias(name_next), owner_states = null, owner = symbols.length, slots = null, slot_count = 0, slot_capacity = 0,
        actions = null, action_count = 0, action_capacity = 0, active = false};
    flow_field_index(fields);
    PackedBuffer errors = PackedBuffer{length = 0, capacity = 0};
    flow_ownership_status_analyze(fields, function_node, proofs, false, null, errors, false);
}
