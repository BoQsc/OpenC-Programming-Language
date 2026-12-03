import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

// Slot IDs describe a path of field symbols, not just its final field. Two
// occurrences of the same nested resource type therefore keep distinct slots.
struct FlowFieldContext {
    text project_source; text project_root; text source;
    ptr byte module_data; PackedBuffer modules; ptr byte source_data;
    ptr byte type_data; ptr byte symbol_data; ptr byte detail_data;
    PackedBuffer symbols; ptr byte token_data; PackedBuffer tokens;
    ptr byte syntax_data; PackedBuffer syntax;
    usize module_index; usize source_record; usize function_owner;
    usize symbol_first; usize symbol_end;
    ptr byte member_first; ptr byte member_next; ptr byte declaration_modes;
    ptr byte call_selections; ptr byte name_nodes; ptr byte name_next; ptr byte owner_states;
    usize owner; ptr byte slots; usize slot_count; usize slot_capacity;
    ptr byte actions; usize action_count; usize action_capacity;
    bool active;
}

struct FlowFieldPath { bool found; bool owned; usize owner; usize slot; }

// These indexes are private to one function analysis, hence to one flow worker.
// Zero links are sentinels; symbol links store symbol + 1 and retain source order.
unsafe void flow_field_index(ref FlowFieldContext c) {
    usize at = 0;
    while at <= c.symbols.length {
        write_usize(c.member_first, at * size_of(usize), 0);
        write_usize(c.declaration_modes, at * size_of(usize), 0);
        at = at + 1;
    }
    at = c.symbols.length;
    while at != 0 {
        at = at - 1;
        usize kind = read_record_field(c.symbol_data, at, 0);
        if kind == resolution_symbol_parameter() || kind == resolution_symbol_field() {
            usize owner = read_record_field(c.detail_data, at, 2);
            if owner <= c.symbols.length {
                write_usize(c.member_next, at * size_of(usize), read_usize(c.member_first, owner * size_of(usize)));
                write_usize(c.member_first, owner * size_of(usize), at + 1);
            }
        }
    }
    at = 0;
    while at < c.syntax.length {
        write_usize(c.call_selections, at * size_of(usize), 0); at = at + 1;
    }
    at = 0;
    while at <= c.tokens.length {
        write_usize(c.name_nodes, at * size_of(usize), 0); at = at + 1;
    }
    at = c.syntax.length;
    while at != 0 {
        at = at - 1;
        if read_record_field(c.syntax_data, at, 0) == 27 {
            usize token = flow_field_token(c, read_record_field(c.syntax_data, at, 1));
            if token < c.tokens.length {
                write_usize(c.name_next, at * size_of(usize), read_usize(c.name_nodes, token * size_of(usize)));
                write_usize(c.name_nodes, token * size_of(usize), at + 1);
            }
        }
    }
}

unsafe usize flow_field_token(ref FlowFieldContext c, usize start) {
    usize first = 0; usize end = c.tokens.length;
    while first < end {
        usize middle = first + (end - first) / 2;
        if read_record_field(c.token_data, middle, 1) < start { first = middle + 1; }
        else { end = middle; }
    }
    return first;
}

unsafe bool flow_field_owned_declaration(ref FlowFieldContext c, usize symbol) {
    usize mode = read_usize(c.declaration_modes, symbol * size_of(usize));
    if mode == 0 {
        mode = 1;
        if flow_field_declaration_owned(c.project_source, c.project_root, c.source_data,
            c.symbol_data, c.detail_data, symbol) { mode = 2; }
        write_usize(c.declaration_modes, symbol * size_of(usize), mode);
    }
    return mode == 2;
}

unsafe bool flow_field_declaration_owned(text project_source, text project_root,
    ptr byte source_data, ptr byte symbol_data, ptr byte detail_data, usize symbol) {
    text source;
    status loaded = project_read_source_record(project_source, project_root, source_data,
        read_record_field(symbol_data, symbol, 1), out source);
    if !loaded.ok { return false; }
    usize start = resolution_span_start(read_record_field(detail_data, symbol, 4));
    usize end = read_record_field(symbol_data, symbol, 2);
    if end <= start { return false; }
    // A negative byte prefilter cannot hide a keyword. Positive matches still
    // go through the lexer, so comments and identifiers confer no authority.
    usize scan = start;
    while scan + 3 <= end && !starts_with_ascii(source, scan, "own") { scan = scan + 1; }
    if scan + 3 > end { return false; }
    text prefix = project_slice(source, start, end - start);
    PackedBuffer tokens = PackedBuffer{length=0, capacity=end-start+2};
    PackedBuffer diagnostics = PackedBuffer{length=0, capacity=(end-start)*4+8};
    ptr byte token_data = memory.alloc(tokens.capacity * record_stride()); scope memory.free(token_data);
    ptr byte diagnostic_data = memory.alloc(diagnostics.capacity * record_stride()); scope memory.free(diagnostic_data);
    lex_source(prefix, token_data, tokens, diagnostic_data, diagnostics);
    usize token = 0;
    while token < tokens.length {
        if span_equals_ascii(prefix, read_record_field(token_data, token, 1),
            read_record_field(token_data, token, 2), "own") { return true; }
        token = token + 1;
    }
    return false;
}

unsafe bool flow_field_owns(ref FlowFieldContext c, usize field) {
    return flow_symbol_resource_type(c.type_data, c.symbol_data, field) ||
        flow_field_owned_declaration(c, field);
}

unsafe usize flow_field_call_selection(ref FlowFieldContext c, usize call) {
    usize cached = read_usize(c.call_selections, call * size_of(usize));
    if cached != 0 { return cached - 1; }
    usize selected = c.symbols.length;
    // Only stable name arguments can affect this pass. Dotted names always
    // remain relevant, including borrowed or non-owning roots that must reject.
    bool relevant = false; usize ordinal = 0;
    while ordinal < read_record_field(c.syntax_data, call, 4) && !relevant {
        usize argument = flow_field_argument(c, call, ordinal);
        if argument < c.syntax.length {
            usize start = read_record_field(c.syntax_data, argument, 1);
            usize length = read_record_field(c.syntax_data, argument, 2);
            relevant = flow_span_has_byte(c.source, start, length, 46);
            if !relevant {
                usize owner = resolution_find_local(c.project_source, c.project_root, c.source_data,
                    c.symbol_data, c.detail_data, c.symbols, c.symbol_first, c.symbol_end,
                    c.syntax_data, c.syntax, c.source_record, c.function_owner, c.source, start, length, start);
                relevant = owner < c.symbols.length && flow_state_get(c.owner_states, owner) != 0;
            }
        }
        ordinal = ordinal + 1;
    }
    if relevant { selected = flow_field_resolve_call(c, call); }
    write_usize(c.call_selections, call * size_of(usize), selected + 1);
    return selected;
}

unsafe usize flow_field_resolve_call(ref FlowFieldContext c, usize call) {
    usize selected = flow_call_selection(c.project_source, c.project_root, c.module_data, c.modules,
        c.source_data, c.type_data, c.symbol_data, c.detail_data, c.symbols,
        c.token_data, c.tokens, c.syntax_data, c.syntax, c.module_index, c.source_record, call, c.source);
    if selected < c.symbols.length { return selected; }
    // The spelling resolver cannot type a multi-component field path or a
    // field rooted in a reference. A unique declaration with matching arity
    // still supplies its ownership modes; ordinary acceptance checks retain
    // responsibility for argument types. Never guess between overloads.
    usize declared = flow_call_declared_target(c.project_source, c.project_root, c.module_data, c.modules,
        c.source_data, c.symbol_data, c.detail_data, c.symbols, c.syntax_data, c.syntax,
        c.module_index, c.source_record, call, c.source);
    if declared >= c.symbols.length { return declared; }
    text declaration_source;
    status loaded = project_read_source_record(c.project_source, c.project_root, c.source_data,
        read_record_field(c.symbol_data, declared, 1), out declaration_source);
    if !loaded.ok { return c.symbols.length; }
    usize matches = 0; usize candidate = 0;
    while candidate < c.symbols.length {
        if read_record_field(c.symbol_data, candidate, 0) == resolution_symbol_function() &&
            read_record_field(c.detail_data, candidate, 0) == read_record_field(c.detail_data, declared, 0) &&
            resolution_symbol_name_equals(c.project_source, c.project_root, c.source_data, c.symbol_data, candidate,
                declaration_source, read_record_field(c.symbol_data, declared, 2), read_record_field(c.symbol_data, declared, 3)) {
            usize count = 0; usize parameter = read_usize(c.member_first, (candidate + 1) * size_of(usize));
            while parameter != 0 { count = count + 1; parameter = read_usize(c.member_next, (parameter - 1) * size_of(usize)); }
            if count == read_record_field(c.syntax_data, call, 4) { selected = candidate; matches = matches + 1; }
        }
        candidate = candidate + 1;
    }
    if matches == 1 { return selected; }
    return c.symbols.length;
}

// Select the actual argument expression by commas at the call's own depth.
// A name nested in another call is not a stable argument of the outer call.
unsafe usize flow_field_argument(ref FlowFieldContext c, usize call, usize ordinal) {
    usize callee = read_record_field(c.syntax_data, call, 3);
    if callee >= c.syntax.length { return c.syntax.length; }
    usize end = read_record_field(c.syntax_data, call, 1) + read_record_field(c.syntax_data, call, 2);
    usize at = flow_field_token(c,
        read_record_field(c.syntax_data, callee, 1) + read_record_field(c.syntax_data, callee, 2));
    if at < c.tokens.length { at = at + 1; }
    usize first = at; usize depth = 0; usize argument = 0;
    while at < c.tokens.length && read_record_field(c.token_data, at, 1) < end {
        usize start = read_record_field(c.token_data, at, 1);
        usize length = read_record_field(c.token_data, at, 2);
        bool close = span_equals_ascii(c.source, start, length, ")") ||
            span_equals_ascii(c.source, start, length, "]") || span_equals_ascii(c.source, start, length, "}");
        bool split = depth == 0 && (close || span_equals_ascii(c.source, start, length, ","));
        if split {
            if argument == ordinal && first < at {
                usize begin = read_record_field(c.token_data, first, 1);
                usize last = read_record_field(c.token_data, at - 1, 1) + read_record_field(c.token_data, at - 1, 2);
                usize linked = read_usize(c.name_nodes, first * size_of(usize));
                while linked != 0 {
                    usize node = linked - 1;
                    if read_record_field(c.syntax_data, node, 1) == begin &&
                        read_record_field(c.syntax_data, node, 2) == last - begin { return node; }
                    linked = read_usize(c.name_next, node * size_of(usize));
                }
                return c.syntax.length;
            }
            if close { break; }
            argument = argument + 1; first = at + 1;
        }
        if span_equals_ascii(c.source, start, length, "(") || span_equals_ascii(c.source, start, length, "[") ||
            span_equals_ascii(c.source, start, length, "{") { depth = depth + 1; }
        else if close && depth != 0 { depth = depth - 1; }
        at = at + 1;
    }
    return c.syntax.length;
}

unsafe FlowFieldPath flow_field_path(ref FlowFieldContext c, usize node, bool catalog) {
    FlowFieldPath result = FlowFieldPath{found=false, owned=false, owner=c.symbols.length, slot=0};
    if node >= c.syntax.length || read_record_field(c.syntax_data, node, 0) != 27 { return result; }
    usize start = read_record_field(c.syntax_data, node, 1);
    usize end = start + read_record_field(c.syntax_data, node, 2);
    usize token = flow_field_token(c, start);
    if token >= c.tokens.length { return result; }
    usize root = resolution_find_local(c.project_source, c.project_root, c.source_data,
        c.symbol_data, c.detail_data, c.symbols, c.symbol_first, c.symbol_end,
        c.syntax_data, c.syntax, c.source_record, c.function_owner, c.source,
        read_record_field(c.token_data, token, 1), read_record_field(c.token_data, token, 2), start);
    if root >= c.symbols.length || (c.owner < c.symbols.length && root != c.owner) ||
        read_record_field(c.symbol_data, root, 0) != resolution_symbol_parameter() ||
        read_record_field(c.detail_data, root, 2) != c.function_owner ||
        !flow_symbol_resource_type(c.type_data, c.symbol_data, root) ||
        !flow_field_owned_declaration(c, root) {
        return result;
    }
    result.found = true; result.owner = root;
    usize type_id = read_record_field(c.symbol_data, root, 4);
    token = token + 1;
    while token < c.tokens.length && read_record_field(c.token_data, token, 1) < end {
        if !span_equals_ascii(c.source, read_record_field(c.token_data, token, 1),
            read_record_field(c.token_data, token, 2), ".") { result.found = false; return result; }
        token = token + 1;
        if token >= c.tokens.length { result.found = false; return result; }
        usize aggregate = resolution_find_aggregate_for_type(c.symbol_data, c.symbols, type_id);
        usize field = c.symbols.length;
        if aggregate < c.symbols.length {
            field = resolution_find_member(c.project_source, c.project_root, c.source_data,
                c.symbol_data, c.detail_data, c.symbols, aggregate + 1, resolution_symbol_field(),
                c.source, read_record_field(c.token_data, token, 1), read_record_field(c.token_data, token, 2));
        }
        if field >= c.symbols.length { result.found = false; return result; }
        bool owned = flow_field_owns(c, field);
        if owned && catalog {
            usize slot = 0;
            while slot < c.slot_count && !(read_record_field(c.slots, slot, 0) == result.slot &&
                read_record_field(c.slots, slot, 1) == field) { slot = slot + 1; }
            if slot == c.slot_count {
                if slot >= c.slot_capacity { result.found = false; return result; }
                write_record_field(c.slots, slot, 0, result.slot); write_record_field(c.slots, slot, 1, field);
                c.slot_count = c.slot_count + 1;
            }
            result.slot = slot + 1;
        }
        result.owned = owned;
        type_id = read_record_field(c.symbol_data, field, 4);
        token = token + 1;
    }
    return result;
}

unsafe void flow_field_action(ref FlowFieldContext c, usize site, usize slot, usize kind, usize argument) {
    if c.action_count >= c.action_capacity { return; }
    usize at = c.action_count;
    usize end = read_record_field(c.syntax_data, site, 1) + read_record_field(c.syntax_data, site, 2);
    while at != 0 {
        usize previous = read_record_field(c.actions, at - 1, 0);
        usize previous_end = read_record_field(c.syntax_data, previous, 1) + read_record_field(c.syntax_data, previous, 2);
        if previous_end <= end { break; }
        usize field = 0;
        while field < 4 { write_record_field(c.actions, at, field, read_record_field(c.actions, at - 1, field)); field = field + 1; }
        at = at - 1;
    }
    write_record_field(c.actions, at, 0, site); write_record_field(c.actions, at, 1, slot);
    write_record_field(c.actions, at, 2, kind); write_record_field(c.actions, at, 3, argument);
    c.action_count = c.action_count + 1;
}

unsafe void flow_field_error(ref FlowFieldContext c, usize site, usize rule,
    ptr byte error_data, ref PackedBuffer errors) {
    flow_record_error(error_data, errors, c.source_record,
        read_record_field(c.syntax_data, site, 1), read_record_field(c.syntax_data, site, 2),
        flow_phase_ownership(), rule);
}

// State bits: 1 complete/live, 2 transferred, 4 dismantled. Joining branches
// ORs the bits; a maybe-live slot can never be consumed or treated as complete.
unsafe void flow_field_apply(ref FlowFieldContext c, ptr byte states, usize start, usize end,
    ptr byte error_data, ref PackedBuffer errors) {
    usize action = 0;
    while action < c.action_count {
        usize site = read_record_field(c.actions, action, 0);
        usize site_start = read_record_field(c.syntax_data, site, 1);
        usize site_end = site_start + read_record_field(c.syntax_data, site, 2);
        if site_start >= start && site_end <= end {
            usize slot = read_record_field(c.actions, action, 1);
            usize kind = read_record_field(c.actions, action, 2);
            bool valid = true;
            usize parent = slot;
            while true {
                usize state = read_usize(states, parent * size_of(usize));
                if state != 1 && state != 4 { valid = false; }
                if parent == 0 { break; }
                parent = read_record_field(c.slots, parent - 1, 0);
            }
            if kind == 4 { valid = false; }
            if kind != 3 && read_usize(states, slot * size_of(usize)) != 1 { valid = false; }
            if !valid {
                flow_field_error(c, read_record_field(c.actions, action, 3),
                    flow_rule_own_use_move(), error_data, errors);
            } else if kind == 1 {
                write_usize(states, slot * size_of(usize), 2);
                while slot != 0 {
                    slot = read_record_field(c.slots, slot - 1, 0);
                    write_usize(states, slot * size_of(usize), 4);
                }
            }
        }
        action = action + 1;
    }
}

unsafe bool flow_field_complete(ref FlowFieldContext c, ptr byte states, usize type_id, usize parent, usize depth) {
    usize state = read_usize(states, parent * size_of(usize));
    if state == 2 { return true; }
    if (state != 1 && state != 4) || depth > 32 { return false; }
    usize aggregate = resolution_find_aggregate_for_type(c.symbol_data, c.symbols, type_id);
    if aggregate >= c.symbols.length { return false; }
    usize linked_field = read_usize(c.member_first, (aggregate + 1) * size_of(usize));
    while linked_field != 0 {
        usize field = linked_field - 1;
        if read_record_field(c.symbol_data, field, 0) == resolution_symbol_field() &&
            read_record_field(c.detail_data, field, 2) == aggregate + 1 && flow_field_owns(c, field) {
            usize slot = 0;
            while slot < c.slot_count && !(read_record_field(c.slots, slot, 0) == parent &&
                read_record_field(c.slots, slot, 1) == field) { slot = slot + 1; }
            if slot == c.slot_count { return false; }
            usize child_state = read_usize(states, (slot + 1) * size_of(usize));
            if child_state != 2 {
                if child_state != 4 || !flow_symbol_resource_type(c.type_data, c.symbol_data, field) ||
                    !flow_field_complete(c, states, read_record_field(c.symbol_data, field, 4), slot + 1, depth + 1) { return false; }
            }
        }
        linked_field = read_usize(c.member_next, field * size_of(usize));
    }
    return true;
}

unsafe void flow_field_copy(ref FlowFieldContext c, ptr byte destination, ptr byte source) {
    usize at = 0;
    while at <= c.slot_count { write_usize(destination, at * size_of(usize), read_usize(source, at * size_of(usize))); at = at + 1; }
}

unsafe void flow_field_exit(ref FlowFieldContext c, ptr byte states, usize site,
    ptr byte error_data, ref PackedBuffer errors) {
    if !flow_field_complete(c, states, read_record_field(c.symbol_data, c.owner, 4), 0, 0) {
        flow_field_error(c, site, flow_rule_own_exit(), error_data, errors);
    }
}

unsafe bool flow_field_block(ref FlowFieldContext c, ptr byte states, usize block,
    ptr byte error_data, ref PackedBuffer errors, usize depth) {
    if depth > 64 { flow_field_error(c, block, flow_rule_own_exit(), error_data, errors); return false; }
    usize after = 0; usize previous = 0;
    while true {
        usize statement = flow_next_direct_statement(c.syntax_data, c.syntax, block, after, previous);
        if statement >= c.syntax.length { return true; }
        usize kind = read_record_field(c.syntax_data, statement, 0);
        usize start = read_record_field(c.syntax_data, statement, 1);
        usize end = start + read_record_field(c.syntax_data, statement, 2);
        if kind == 11 {
            if !flow_field_block(c, states, statement, error_data, errors, depth + 1) { return false; }
        } else if kind == 14 {
            usize first = c.syntax.length; usize second = c.syntax.length; usize node = 0;
            while node < c.syntax.length {
                if read_record_field(c.syntax_data, node, 0) == 11 && semantic_node_contains(c.syntax_data, statement, node) &&
                    flow_control_parent(c.syntax_data, c.syntax, node) == statement {
                    if first >= c.syntax.length || read_record_field(c.syntax_data, node, 1) < read_record_field(c.syntax_data, first, 1) {
                        second = first; first = node;
                    } else if second >= c.syntax.length || read_record_field(c.syntax_data, node, 1) < read_record_field(c.syntax_data, second, 1) { second = node; }
                }
                node = node + 1;
            }
            if first < c.syntax.length {
                flow_field_apply(c, states, start, read_record_field(c.syntax_data, first, 1), error_data, errors);
                ptr byte left = memory.alloc((c.slot_count + 1) * size_of(usize)); scope memory.free(left);
                ptr byte right = memory.alloc((c.slot_count + 1) * size_of(usize)); scope memory.free(right);
                flow_field_copy(c, left, states); flow_field_copy(c, right, states);
                bool left_live = flow_field_block(c, left, first, error_data, errors, depth + 1);
                bool right_live = true;
                if second < c.syntax.length { right_live = flow_field_block(c, right, second, error_data, errors, depth + 1); }
                if !left_live && !right_live { return false; }
                usize slot = 0;
                while slot <= c.slot_count {
                    usize value = read_usize(left, slot * size_of(usize));
                    if !left_live { value = read_usize(right, slot * size_of(usize)); }
                    else if right_live { value = value | read_usize(right, slot * size_of(usize)); }
                    write_usize(states, slot * size_of(usize), value); slot = slot + 1;
                }
            }
        } else if kind == 15 || kind == 16 || kind == 17 {
            // A back edge or non-exhaustive switch cannot establish one
            // definite transfer. Keep both incoming and body outcomes.
            ptr byte body_states = memory.alloc((c.slot_count + 1) * size_of(usize)); scope memory.free(body_states);
            flow_field_copy(c, body_states, states);
            usize body = flow_largest_direct_block(c.syntax_data, c.syntax, statement);
            if body < c.syntax.length {
                flow_field_apply(c, body_states, start, read_record_field(c.syntax_data, body, 1), error_data, errors);
                flow_field_block(c, body_states, body, error_data, errors, depth + 1);
            }
            usize slot = 0;
            while slot <= c.slot_count {
                write_usize(states, slot * size_of(usize), read_usize(states, slot * size_of(usize)) | read_usize(body_states, slot * size_of(usize)));
                slot = slot + 1;
            }
        } else if kind == 24 || kind == 25 {
            usize body = flow_largest_direct_block(c.syntax_data, c.syntax, statement);
            if body < c.syntax.length && !flow_field_block(c, states, body, error_data, errors, depth + 1) { return false; }
        } else {
            flow_field_apply(c, states, start, end, error_data, errors);
            if kind == 22 { flow_field_exit(c, states, statement, error_data, errors); return false; }
            if kind == 20 || kind == 21 { return false; }
        }
        after = start; previous = statement;
    }
    return true;
}

unsafe void flow_field_collect(ref FlowFieldContext c, usize function_node) {
    usize node = 0;
    while node < c.syntax.length {
        if !semantic_node_contains(c.syntax_data, function_node, node) { node = node + 1; continue; }
        usize kind = read_record_field(c.syntax_data, node, 0);
        if kind == 27 && !resolution_name_excluded(c.syntax_data, c.syntax, node) {
            FlowFieldPath path = flow_field_path(c, node, true);
            if path.found {
                usize action = 3;
                if path.owned || !flow_span_has_byte(c.source,
                    read_record_field(c.syntax_data, node, 1), read_record_field(c.syntax_data, node, 2), 46) { action = 2; }
                flow_field_action(c, node, path.slot, action, node);
            }
        } else if kind == 38 && !flow_inside_kind(c.syntax_data, c.syntax, node, 23) {
            usize selected = flow_field_call_selection(c, node);
            if selected < c.symbols.length {
                usize ordinal = 0;
                usize linked_parameter = read_usize(c.member_first, (selected + 1) * size_of(usize));
                while linked_parameter != 0 {
                    usize parameter = linked_parameter - 1;
                    if read_record_field(c.symbol_data, parameter, 0) == resolution_symbol_parameter() &&
                        read_record_field(c.detail_data, parameter, 2) == selected + 1 {
                        usize argument = flow_field_argument(c, node, ordinal);
                        FlowFieldPath path = flow_field_path(c, argument, true);
                        if path.found && flow_field_owned_declaration(c, parameter) {
                            if path.slot == 0 || path.owned {
                                flow_field_action(c, node, path.slot, 1, argument);
                                if path.slot != 0 { c.active = true; }
                            }
                        }
                        ordinal = ordinal + 1;
                    }
                    linked_parameter = read_usize(c.member_next, parameter * size_of(usize));
                }
            }
        } else if kind == 22 || kind == 12 {
            usize value = flow_root_expression(c.syntax_data, c.syntax, node);
            if kind == 12 { value = flow_local_initializer_root(c.syntax_data, c.syntax, node); }
            FlowFieldPath path = flow_field_path(c, value, true);
            bool consume = kind == 22;
            if kind == 12 {
                usize binding = resolution_find_owner_symbol(c.symbol_data, c.detail_data, c.symbols,
                    c.source_record, node, resolution_symbol_variable(), 0);
                if binding != 0 { consume = flow_symbol_resource_type(c.type_data, c.symbol_data, binding - 1) ||
                    flow_field_owned_declaration(c, binding - 1); }
            }
            if path.found && consume && (path.slot == 0 || path.owned) {
                flow_field_action(c, node, path.slot, 1, value);
                if path.slot != 0 { c.active = true; }
            }
        } else if kind == 37 {
            usize name = flow_event_first_name(c.syntax_data, c.syntax, node);
            FlowFieldPath path = flow_field_path(c, name, true);
            if path.found && path.slot != 0 && path.owned {
                flow_field_action(c, node, path.slot, 4, name); c.active = true;
            }
        }
        node = node + 1;
    }
}

unsafe void flow_field_analyze(ref FlowFieldContext c, usize function_node,
    ptr byte error_data, ref PackedBuffer errors) {
    usize linked_owner = read_usize(c.member_first, c.function_owner * size_of(usize));
    while linked_owner != 0 {
        usize owner = linked_owner - 1;
        if read_record_field(c.symbol_data, owner, 0) == resolution_symbol_parameter() &&
            read_record_field(c.detail_data, owner, 2) == c.function_owner &&
            flow_symbol_resource_type(c.type_data, c.symbol_data, owner) &&
            flow_field_owned_declaration(c, owner) {
            c.owner = owner; c.slot_count = 0; c.action_count = 0; c.active = false;
            c.slot_capacity = c.tokens.length + 1; c.action_capacity = c.syntax.length * 2 + 1;
            ptr byte slots = memory.alloc(c.slot_capacity * record_stride()); scope memory.free(slots);
            ptr byte actions = memory.alloc(c.action_capacity * record_stride()); scope memory.free(actions);
            c.slots = ir_pointer_alias(slots); c.actions = ir_pointer_alias(actions);
            flow_field_collect(c, function_node);
            if c.active {
                ptr byte states = memory.alloc((c.slot_count + 1) * size_of(usize)); scope memory.free(states);
                usize slot = 0;
                while slot <= c.slot_count { write_usize(states, slot * size_of(usize), 1); slot = slot + 1; }
                usize body = flow_largest_direct_block(c.syntax_data, c.syntax, function_node);
                if body < c.syntax.length && flow_field_block(c, states, body, error_data, errors, 0) {
                    flow_field_exit(c, states, body, error_data, errors);
                }
            }
        }
        linked_owner = read_usize(c.member_next, owner * size_of(usize));
    }
    c.owner = c.symbols.length;
}

unsafe void flow_analyze_ownership(
    text project_source,
    text project_root,
    ptr byte module_data,
    ref PackedBuffer modules,
    ptr byte source_data,
    ptr byte type_data,
    ptr byte symbol_data,
    ptr byte detail_data,
    ref PackedBuffer symbols,
    ptr byte token_data,
    ref PackedBuffer tokens,
    ptr byte syntax_data,
    ref PackedBuffer syntax,
    usize module_index,
    usize source_record,
    usize function_node,
    usize known_function_owner,
    usize source_symbol_first,
    usize source_symbol_end,
    ptr byte ownership_relevant_data,
    text source,
    ptr byte error_data,
    ref PackedBuffer errors
) {
    usize function_owner = known_function_owner;
    if function_owner == 0 {
        function_owner = resolution_find_owner_symbol(
            symbol_data, detail_data, symbols,
            source_record, function_node,
            resolution_symbol_function(), 0
        );
    }
    if function_owner == 0 { return; }
    bool has_own_word = flow_function_has_word(
        source, syntax_data, function_node, "own"
    );
    bool ownership_relevant = flow_function_has_word(
        source, syntax_data, function_node, "destroy"
    );
    if ownership_relevant_data != null {
        ownership_relevant = ownership_relevant || read_usize(
            ownership_relevant_data,
            function_owner * size_of(usize)
        ) != 0;
    } else {
        usize relevant_symbol = source_symbol_first;
        while relevant_symbol < source_symbol_end && !ownership_relevant {
            if read_record_field(detail_data, relevant_symbol, 2) ==
                    function_owner {
                usize relevant_kind = read_record_field(
                    symbol_data, relevant_symbol, 0
                );
                if relevant_kind == resolution_symbol_variable() &&
                    flow_symbol_resource_type(
                        type_data, symbol_data, relevant_symbol
                    ) {
                    ownership_relevant = true;
                } else if relevant_kind == resolution_symbol_parameter() &&
                    (flow_symbol_resource_type(
                        type_data, symbol_data, relevant_symbol
                    ) || (has_own_word && flow_field_declaration_owned(
                        project_source, project_root, source_data,
                        symbol_data, detail_data, relevant_symbol
                    ))) {
                    ownership_relevant = true;
                }
            }
            relevant_symbol = relevant_symbol + 1;
        }
    }
    // A borrowed resource is not itself an owner, but trying to disassemble
    // one must still reach the own-argument checks below.
    usize borrowed = source_symbol_first;
    while borrowed < source_symbol_end && !ownership_relevant {
        if read_record_field(symbol_data, borrowed, 0) == resolution_symbol_parameter() &&
            read_record_field(detail_data, borrowed, 2) == function_owner {
            usize borrowed_type = read_record_field(symbol_data, borrowed, 4);
            if read_record_field(type_data, borrowed_type, 0) == 12 &&
                semantic_type_resource(type_data, read_record_field(type_data, borrowed_type, 1)) {
                ownership_relevant = true;
            }
        }
        borrowed = borrowed + 1;
    }
    if !ownership_relevant { return; }
    ptr byte member_first = memory.alloc((symbols.length + 1) * size_of(usize)); scope memory.free(member_first);
    ptr byte member_next = memory.alloc((symbols.length + 1) * size_of(usize)); scope memory.free(member_next);
    ptr byte declaration_modes = memory.alloc((symbols.length + 1) * size_of(usize)); scope memory.free(declaration_modes);
    ptr byte call_selections = memory.alloc((syntax.length + 1) * size_of(usize)); scope memory.free(call_selections);
    ptr byte name_nodes = memory.alloc((tokens.length + 1) * size_of(usize)); scope memory.free(name_nodes);
    ptr byte name_next = memory.alloc((syntax.length + 1) * size_of(usize)); scope memory.free(name_next);
    FlowFieldContext field_context = FlowFieldContext{
        project_source=project_source, project_root=project_root, source=source,
        module_data=ir_pointer_alias(module_data), modules=modules, source_data=ir_pointer_alias(source_data),
        type_data=ir_pointer_alias(type_data), symbol_data=ir_pointer_alias(symbol_data), detail_data=ir_pointer_alias(detail_data),
        symbols=symbols, token_data=ir_pointer_alias(token_data), tokens=tokens,
        syntax_data=ir_pointer_alias(syntax_data), syntax=syntax, module_index=module_index,
        source_record=source_record, function_owner=function_owner, owner=symbols.length,
        symbol_first=source_symbol_first, symbol_end=source_symbol_end,
        member_first=ir_pointer_alias(member_first), member_next=ir_pointer_alias(member_next),
        declaration_modes=ir_pointer_alias(declaration_modes), call_selections=ir_pointer_alias(call_selections),
        name_nodes=ir_pointer_alias(name_nodes), name_next=ir_pointer_alias(name_next), owner_states=null,
        slots=null, slot_count=0, slot_capacity=0, actions=null, action_count=0, action_capacity=0, active=false
    };
    flow_field_index(field_context);
    ptr byte state_data = memory.alloc(
        (symbols.length + 1) * size_of(usize)
    );
    scope memory.free(state_data);
    field_context.owner_states = ir_pointer_alias(state_data);
    usize symbol = source_symbol_first;
    while symbol < source_symbol_end {
        flow_state_set(state_data, symbol, 0);
        if read_record_field(symbol_data, symbol, 0) ==
                resolution_symbol_parameter() &&
            read_record_field(detail_data, symbol, 2) == function_owner &&
            (flow_symbol_resource_type(type_data, symbol_data, symbol) ||
             flow_field_owned_declaration(field_context, symbol)) {
            if read_record_field(detail_data, symbol, 3) != 1 {
                flow_state_set(state_data, symbol, 1);
            }
        }
        symbol = symbol + 1;
    }

    ptr byte event_data = memory.alloc(
        (syntax.length + 1) * size_of(usize)
    );
    scope memory.free(event_data);
    usize event_count = flow_collect_events(
        syntax_data, syntax, function_node, event_data
    );
    usize event_index = 0;
    while event_index < event_count {
        usize event = read_usize(
            event_data, event_index * size_of(usize)
        );
        usize kind = read_record_field(syntax_data, event, 0);
        if kind == 38 && !flow_inside_kind(
            syntax_data, syntax, event, 23
        ) {
            usize selected = flow_field_call_selection(field_context, event);
            if selected < symbols.length {
                usize linked_parameter = read_usize(member_first, (selected + 1) * size_of(usize));
                usize argument_ordinal = 0;
                while linked_parameter != 0 {
                    usize parameter = linked_parameter - 1;
                    if read_record_field(symbol_data, parameter, 0) ==
                            resolution_symbol_parameter() &&
                        read_record_field(detail_data, parameter, 2) ==
                            selected + 1 {
                      if flow_field_owned_declaration(field_context, parameter) {
                        usize argument = flow_field_argument(field_context, event, argument_ordinal);
                        if argument < syntax.length {
                            if flow_span_has_byte(
                                source,
                                read_record_field(
                                    syntax_data, argument, 1
                                ),
                                read_record_field(
                                    syntax_data, argument, 2
                                ), 46
                            ) {
                                FlowFieldPath path = flow_field_path(field_context, argument, false);
                                if !path.found || !path.owned || flow_state_get(state_data, path.owner) != 1 {
                                  flow_record_error(
                                    error_data, errors, source_record,
                                    read_record_field(
                                        syntax_data, argument, 1
                                    ),
                                    read_record_field(
                                        syntax_data, argument, 2
                                    ),
                                    flow_phase_ownership(),
                                    flow_rule_own_use_move()
                                  );
                                }
                            } else {
                                usize owner = flow_name_symbol(
                                    project_source, project_root,
                                    module_data, modules, source_data,
                                    symbol_data, detail_data, symbols,
                                    syntax_data, syntax,
                                    module_index, source_record,
                                    argument, source
                                );
                                if owner < symbols.length &&
                                    flow_state_get(state_data, owner) != 0 {
                                    flow_move_owner(
                                        state_data, owner, source_record,
                                        argument, syntax_data,
                                        error_data, errors
                                    );
                                }
                            }
                        }
                      }
                      argument_ordinal = argument_ordinal + 1;
                    }
                    linked_parameter = read_usize(member_next, parameter * size_of(usize));
                }
            }
        } else if kind == 12 {
            usize local = resolution_find_owner_symbol(
                symbol_data, detail_data, symbols,
                source_record, event,
                resolution_symbol_variable(), 0
            );
            if local != 0 && flow_symbol_resource_type(
                type_data, symbol_data, local - 1
            ) && flow_span_has_byte(
                source,
                read_record_field(syntax_data, event, 1),
                read_record_field(syntax_data, event, 2), 61
            ) {
                flow_state_set(state_data, local - 1, 1);
            }
            flow_move_initializer_owners(
                project_source, project_root,
                module_data, modules, source_data,
                symbol_data, detail_data, symbols,
                syntax_data, syntax, module_index, source_record,
                event, source, state_data, error_data, errors
            );
        } else if kind == 23 {
            usize action = flow_root_expression(
                syntax_data, syntax, event
            );
            usize argument = syntax.length;
            bool destroy_action = false;
            if action < syntax.length &&
                read_record_field(syntax_data, action, 0) == 45 {
                destroy_action = true;
                argument = flow_event_first_name(
                    syntax_data, syntax, action
                );
            } else if action < syntax.length &&
                read_record_field(syntax_data, action, 0) == 38 {
                argument = flow_call_argument_name(
                    syntax_data, syntax, action, 0
                );
            }
            if argument < syntax.length {
                usize owner = flow_name_symbol(
                    project_source, project_root,
                    module_data, modules, source_data,
                    symbol_data, detail_data, symbols,
                    syntax_data, syntax,
                    module_index, source_record, argument, source
                );
                if owner < symbols.length {
                    usize owner_state = flow_state_get(
                        state_data, owner
                    );
                    if destroy_action && owner_state == 0 {
                        flow_state_set(state_data, owner, 2);
                    } else if owner_state != 0 && owner_state != 1 {
                        flow_record_error(
                            error_data, errors, source_record,
                            read_record_field(syntax_data, argument, 1),
                            read_record_field(syntax_data, argument, 2),
                            flow_phase_ownership(), flow_rule_scope_owner_state()
                        );
                    } else if owner_state == 1 {
                        flow_state_set(state_data, owner, 2);
                    }
                }
            }
        } else if kind == 45 && !flow_inside_kind(
            syntax_data, syntax, event, 23
        ) {
            usize name = flow_event_first_name(
                syntax_data, syntax, event
            );
            if name < syntax.length {
                usize owner = flow_name_symbol(
                    project_source, project_root,
                    module_data, modules, source_data,
                    symbol_data, detail_data, symbols,
                    syntax_data, syntax,
                    module_index, source_record, name, source
                );
                if owner < symbols.length &&
                    flow_state_get(state_data, owner) == 2 {
                    flow_record_error(
                        error_data, errors, source_record,
                        read_record_field(syntax_data, event, 1),
                        read_record_field(syntax_data, event, 2),
                        flow_phase_ownership(), flow_rule_own_double_discharge()
                    );
                } else if owner < symbols.length &&
                    flow_state_get(state_data, owner) != 0 {
                    flow_state_set(state_data, owner, 4);
                }
            }
        } else if kind == 22 {
            usize returned_name = flow_event_first_name(
                syntax_data, syntax, event
            );
            if returned_name < syntax.length {
                usize returned_symbol = flow_name_symbol(
                    project_source, project_root,
                    module_data, modules, source_data,
                    symbol_data, detail_data, symbols,
                    syntax_data, syntax,
                    module_index, source_record, returned_name, source
                );
                if returned_symbol < symbols.length &&
                    flow_state_get(state_data, returned_symbol) != 0 {
                    flow_move_owner(
                        state_data, returned_symbol, source_record,
                        returned_name, syntax_data, error_data, errors
                    );
                }
            }
        } else if kind == 37 {
            usize destination = flow_event_name_symbol(
                project_source, project_root,
                module_data, modules, source_data,
                symbol_data, detail_data, symbols,
                syntax_data, syntax, module_index, source_record,
                event, source
            );
            if destination < symbols.length &&
                flow_state_get(state_data, destination) != 0 {
                usize state = flow_state_get(state_data, destination);
                if state == 1 || state == 2 {
                    usize site = flow_event_first_name(
                        syntax_data, syntax, event
                    );
                    flow_record_error(
                        error_data, errors, source_record,
                        read_record_field(syntax_data, site, 1),
                        read_record_field(syntax_data, site, 2),
                        flow_phase_ownership(), flow_rule_own_overwrite()
                    );
                }
                flow_state_set(state_data, destination, 1);
            }
        }
        event_index = event_index + 1;
    }
    flow_field_analyze(field_context, function_node, error_data, errors);

    symbol = source_symbol_first;
    while symbol < source_symbol_end {
        if flow_state_get(state_data, symbol) == 1 &&
            read_record_field(detail_data, symbol, 2) == function_owner {
            usize kind = read_record_field(symbol_data, symbol, 0);
            bool exempt = false;
            if kind == resolution_symbol_parameter() {
                exempt = flow_field_owned_declaration(field_context, symbol) ||
                    read_record_field(detail_data, symbol, 3) == 1;
            }
            if !exempt {
                usize packed = read_record_field(detail_data, symbol, 4);
                flow_record_error(
                    error_data, errors, source_record,
                    resolution_span_start(packed),
                    resolution_span_length(packed),
                    flow_phase_ownership(), flow_rule_own_exit()
                );
            }
        }
        symbol = symbol + 1;
    }
}
