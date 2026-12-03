import system.memory;
import system.text;

// Registration holds a borrow until this lexical block exits. Keep paths as
// symbol sequences: equal field spellings on different objects never alias,
// siblings are disjoint, and prefixes overlap their descendants.
struct CleanupBorrowContext {
    text project_source; text project_root; text source;
    ptr byte module_data; PackedBuffer modules; ptr byte source_data;
    ptr byte type_data; ptr byte symbol_data; ptr byte detail_data; PackedBuffer symbols;
    ptr byte token_data; PackedBuffer tokens; ptr byte syntax_data; PackedBuffer syntax;
    usize module_index; usize source_record; usize function_owner;
    usize symbol_first; usize symbol_end;
}

usize flow_rule_cleanup_ref() { return 28; }

unsafe void cleanup_borrow_error(ref CleanupBorrowContext c, usize node,
    ptr byte error_data, ref PackedBuffer errors) {
    flow_record_error(error_data, errors, c.source_record,
        read_record_field(c.syntax_data, node, 1), read_record_field(c.syntax_data, node, 2),
        flow_phase_borrow(), flow_rule_cleanup_ref());
}

// Locate one whole argument, never a name inside a nested argument expression.
unsafe usize cleanup_borrow_argument(ref CleanupBorrowContext c, usize call, usize ordinal) {
    usize callee = read_record_field(c.syntax_data, call, 3);
    if callee >= c.syntax.length { return c.syntax.length; }
    usize at = semantic_token_at_or_after(c.token_data, c.tokens,
        read_record_field(c.syntax_data, callee, 1) + read_record_field(c.syntax_data, callee, 2));
    if at < c.tokens.length { at = at + 1; }
    usize first = at; usize depth = 0; usize argument = 0;
    usize end = read_record_field(c.syntax_data, call, 1) + read_record_field(c.syntax_data, call, 2);
    while at < c.tokens.length && read_record_field(c.token_data, at, 1) < end {
        usize start = read_record_field(c.token_data, at, 1); usize length = read_record_field(c.token_data, at, 2);
        bool close = span_equals_ascii(c.source, start, length, ")") ||
            span_equals_ascii(c.source, start, length, "]") || span_equals_ascii(c.source, start, length, "}");
        if depth == 0 && (close || span_equals_ascii(c.source, start, length, ",")) {
            if argument == ordinal && first < at {
                usize begin = read_record_field(c.token_data, first, 1);
                usize last = read_record_field(c.token_data, at - 1, 1) + read_record_field(c.token_data, at - 1, 2);
                // out is a parameter mode at the call site, not part of its path.
                if span_equals_ascii(c.source, begin, read_record_field(c.token_data, first, 2), "out") && first + 1 < at {
                    begin = read_record_field(c.token_data, first + 1, 1);
                }
                usize node = 0;
                while node < c.syntax.length {
                    if read_record_field(c.syntax_data, node, 0) == 27 && read_record_field(c.syntax_data, node, 1) == begin &&
                        read_record_field(c.syntax_data, node, 2) == last - begin { return node; }
                    node = node + 1;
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

unsafe usize cleanup_borrow_path(ref CleanupBorrowContext c, usize name, ptr byte path, usize depth) {
    if name >= c.syntax.length || read_record_field(c.syntax_data, name, 0) != 27 || depth > c.symbols.length { return 0; }
    usize start = read_record_field(c.syntax_data, name, 1);
    usize end = start + read_record_field(c.syntax_data, name, 2);
    usize token = semantic_token_at_or_after(c.token_data, c.tokens, start);
    if token >= c.tokens.length { return 0; }
    usize root = resolution_find_local(c.project_source, c.project_root, c.source_data,
        c.symbol_data, c.detail_data, c.symbols, c.symbol_first, c.symbol_end,
        c.syntax_data, c.syntax, c.source_record, c.function_owner, c.source,
        read_record_field(c.token_data, token, 1), read_record_field(c.token_data, token, 2), start);
    if root >= c.symbols.length { return 0; }
    usize count = 1; write_usize(path, 0, root);
    usize type_id = read_record_field(c.symbol_data, root, 4);
    // A reference binding denotes its referent, including chains of aliases.
    if read_record_field(c.type_data, type_id, 0) == 12 &&
        read_record_field(c.symbol_data, root, 0) == resolution_symbol_variable() {
        usize declaration = read_record_field(c.detail_data, root, 1);
        usize value = flow_local_initializer_root(c.syntax_data, c.syntax, declaration);
        if value < c.syntax.length && read_record_field(c.syntax_data, value, 0) == 27 {
            count = cleanup_borrow_path(c, value, path, depth + 1);
            if count == 0 { return 0; }
        }
    }
    token = token + 1;
    while token < c.tokens.length && read_record_field(c.token_data, token, 1) < end {
        if !span_equals_ascii(c.source, read_record_field(c.token_data, token, 1), read_record_field(c.token_data, token, 2), ".") { return 0; }
        token = token + 1;
        if token >= c.tokens.length { return 0; }
        if read_record_field(c.type_data, type_id, 0) == 12 { type_id = read_record_field(c.type_data, type_id, 1); }
        usize aggregate = resolution_find_aggregate_for_type(c.symbol_data, c.symbols, type_id);
        if aggregate >= c.symbols.length { return 0; }
        usize field = resolution_find_member(c.project_source, c.project_root, c.source_data,
            c.symbol_data, c.detail_data, c.symbols, aggregate + 1, resolution_symbol_field(),
            c.source, read_record_field(c.token_data, token, 1), read_record_field(c.token_data, token, 2));
        if field >= c.symbols.length { return 0; }
        write_usize(path, count * size_of(usize), field); count = count + 1;
        type_id = read_record_field(c.symbol_data, field, 4); token = token + 1;
    }
    return count;
}

unsafe bool cleanup_borrow_overlap(ptr byte first, usize first_count, ptr byte second, usize second_count) {
    if first_count == 0 || second_count == 0 { return false; }
    usize at = 0;
    while at < first_count && at < second_count {
        if read_usize(first, at * size_of(usize)) != read_usize(second, at * size_of(usize)) { return false; }
        at = at + 1;
    }
    return true;
}

unsafe bool cleanup_borrow_mutating_parameter(ref CleanupBorrowContext c, usize parameter) {
    usize type_id = read_record_field(c.symbol_data, parameter, 4);
    return read_record_field(c.detail_data, parameter, 3) == 1 ||
        (read_record_field(c.type_data, type_id, 0) == 12 && read_record_field(c.type_data, type_id, 4) % 2 == 0) ||
        flow_field_declaration_owned(c.project_source, c.project_root, c.source_data, c.symbol_data, c.detail_data, parameter);
}

unsafe usize cleanup_borrow_select(ref CleanupBorrowContext c, usize call) {
    usize selected = flow_call_selection(c.project_source, c.project_root, c.module_data, c.modules, c.source_data,
        c.type_data, c.symbol_data, c.detail_data, c.symbols, c.token_data, c.tokens, c.syntax_data, c.syntax,
        c.module_index, c.source_record, call, c.source);
    if selected < c.symbols.length { return selected; }
    // As in resource-field checking, a unique declaration can supply modes
    // when the spelling typer cannot type a reference-rooted nested path.
    // Never choose between overloads without successful overload resolution.
    usize declared = flow_call_declared_target(c.project_source, c.project_root, c.module_data, c.modules, c.source_data,
        c.symbol_data, c.detail_data, c.symbols, c.syntax_data, c.syntax, c.module_index, c.source_record, call, c.source);
    if declared >= c.symbols.length { return c.symbols.length; }
    text declaration_source;
    status loaded = project_read_source_record(c.project_source, c.project_root, c.source_data,
        read_record_field(c.symbol_data, declared, 1), out declaration_source);
    if !loaded.ok { return c.symbols.length; }
    usize matches = 0; usize candidate = 0;
    while candidate < c.symbols.length {
        if read_record_field(c.symbol_data, candidate, 0) == resolution_symbol_function() &&
            read_record_field(c.detail_data, candidate, 0) == read_record_field(c.detail_data, declared, 0) &&
            resolution_symbol_name_equals(c.project_source, c.project_root, c.source_data, c.symbol_data, candidate,
                declaration_source, read_record_field(c.symbol_data, declared, 2), read_record_field(c.symbol_data, declared, 3)) &&
            resolution_parameter_count(c.symbol_data, c.detail_data, c.symbols, candidate) == read_record_field(c.syntax_data, call, 4) {
            selected = candidate; matches = matches + 1;
        }
        candidate = candidate + 1;
    }
    if matches == 1 { return selected; }
    return c.symbols.length;
}

unsafe void cleanup_borrow_check_path(ref CleanupBorrowContext c, usize scope_node, usize argument,
    ptr byte error_data, ref PackedBuffer errors) {
    ptr byte borrowed = memory.alloc((c.tokens.length + 1) * size_of(usize)); scope memory.free(borrowed);
    ptr byte changed = memory.alloc((c.tokens.length + 1) * size_of(usize)); scope memory.free(changed);
    usize count = cleanup_borrow_path(c, argument, borrowed, 0);
    if count == 0 { return; }
    usize block = flow_smallest_block_parent(c.syntax_data, c.syntax, scope_node);
    if block >= c.syntax.length { return; }
    usize root = read_usize(borrowed, 0);
    usize declaration = read_record_field(c.detail_data, root, 1);
    if read_record_field(c.symbol_data, root, 0) == resolution_symbol_variable() {
        usize lifetime = flow_smallest_block_parent(c.syntax_data, c.syntax, declaration);
        if lifetime < c.syntax.length && !semantic_node_contains(c.syntax_data, lifetime, block) && lifetime != block {
            cleanup_borrow_error(c, argument, error_data, errors); return;
        }
    }
    usize registration_end = read_record_field(c.syntax_data, scope_node, 1) + read_record_field(c.syntax_data, scope_node, 2);
    usize node = 0;
    while node < c.syntax.length {
        usize kind = read_record_field(c.syntax_data, node, 0);
        if read_record_field(c.syntax_data, node, 1) >= registration_end && semantic_node_contains(c.syntax_data, block, node) {
            usize target = c.syntax.length;
            if kind == 37 {
                usize first = flow_event_first_name(c.syntax_data, c.syntax, node);
                // Writing through a pointer does not overwrite that pointer.
                if first < c.syntax.length && read_record_field(c.syntax_data, first, 1) == read_record_field(c.syntax_data, node, 1) { target = first; }
            } else if kind == 44 || kind == 45 {
                target = flow_event_first_name(c.syntax_data, c.syntax, node);
            } else if kind == 49 {
                usize token = semantic_token_at_or_after(c.token_data, c.tokens, read_record_field(c.syntax_data, node, 1));
                if token != 0 && span_equals_ascii(c.source, read_record_field(c.token_data, token - 1, 1),
                    read_record_field(c.token_data, token - 1, 2), "own") {
                    target = flow_event_first_name(c.syntax_data, c.syntax, node);
                }
            } else if kind == 22 || kind == 12 {
                if kind == 22 { target = flow_root_expression(c.syntax_data, c.syntax, node); }
                else { target = flow_local_initializer_root(c.syntax_data, c.syntax, node); }
                usize moved_count = cleanup_borrow_path(c, target, changed, 0);
                if moved_count != 0 {
                    usize moved = read_usize(changed, (moved_count - 1) * size_of(usize));
                    if !flow_symbol_resource_type(c.type_data, c.symbol_data, moved) &&
                        !flow_field_declaration_owned(c.project_source, c.project_root, c.source_data, c.symbol_data, c.detail_data, moved) { target = c.syntax.length; }
                    // A local reference initializer creates a borrow, not a move.
                    if kind == 12 {
                        usize binding = resolution_find_owner_symbol(c.symbol_data, c.detail_data, c.symbols, c.source_record, node, resolution_symbol_variable(), 0);
                        if binding != 0 && read_record_field(c.type_data, read_record_field(c.symbol_data, binding - 1, 4), 0) == 12 { target = c.syntax.length; }
                    }
                }
            } else if kind == 38 {
                usize selected = cleanup_borrow_select(c, node);
                if selected >= c.symbols.length && flow_call_is_memory_free(c.syntax_data, c.syntax, node, c.source) {
                    target = cleanup_borrow_argument(c, node, 0);
                }
                if selected < c.symbols.length {
                    usize ordinal = 0; usize parameter = 0;
                    while parameter < c.symbols.length {
                        if read_record_field(c.symbol_data, parameter, 0) == resolution_symbol_parameter() &&
                            read_record_field(c.detail_data, parameter, 2) == selected + 1 {
                            if cleanup_borrow_mutating_parameter(c, parameter) {
                                usize value = cleanup_borrow_argument(c, node, ordinal);
                                usize changed_count = cleanup_borrow_path(c, value, changed, 0);
                                if cleanup_borrow_overlap(borrowed, count, changed, changed_count) { cleanup_borrow_error(c, value, error_data, errors); }
                            }
                            ordinal = ordinal + 1;
                        }
                        parameter = parameter + 1;
                    }
                }
            }
            if target < c.syntax.length {
                usize changed_count = cleanup_borrow_path(c, target, changed, 0);
                if cleanup_borrow_overlap(borrowed, count, changed, changed_count) { cleanup_borrow_error(c, target, error_data, errors); }
            }
        }
        node = node + 1;
    }
}

unsafe void flow_cleanup_borrows(text project_source, text project_root,
    ptr byte module_data, ref PackedBuffer modules, ptr byte source_data, ptr byte type_data,
    ptr byte symbol_data, ptr byte detail_data, ref PackedBuffer symbols,
    ptr byte token_data, ref PackedBuffer tokens, ptr byte syntax_data, ref PackedBuffer syntax,
    usize module_index, usize source_record, usize function_node, usize scope_node, usize action, usize selected,
    text source, ptr byte error_data, ref PackedBuffer errors) {
    usize parameter = 0; usize ordinal = 0;
    bool has_reference = false;
    while parameter < symbols.length {
        if read_record_field(symbol_data, parameter, 0) == resolution_symbol_parameter() &&
            read_record_field(detail_data, parameter, 2) == selected + 1 &&
            read_record_field(type_data, read_record_field(symbol_data, parameter, 4), 0) == 12 { has_reference = true; break; }
        parameter = parameter + 1;
    }
    if !has_reference { return; }
    usize function_owner = resolution_find_owner_symbol(symbol_data, detail_data, symbols, source_record, function_node, resolution_symbol_function(), 0);
    usize first = 0;
    while first < symbols.length && read_record_field(symbol_data, first, 1) != source_record { first = first + 1; }
    usize end = first;
    while end < symbols.length && read_record_field(symbol_data, end, 1) == source_record { end = end + 1; }
    CleanupBorrowContext c = CleanupBorrowContext{project_source=project_source, project_root=project_root, source=source,
        module_data=ir_pointer_alias(module_data), modules=modules, source_data=ir_pointer_alias(source_data), type_data=ir_pointer_alias(type_data),
        symbol_data=ir_pointer_alias(symbol_data), detail_data=ir_pointer_alias(detail_data), symbols=symbols,
        token_data=ir_pointer_alias(token_data), tokens=tokens, syntax_data=ir_pointer_alias(syntax_data), syntax=syntax,
        module_index=module_index, source_record=source_record, function_owner=function_owner, symbol_first=first, symbol_end=end};
    parameter = 0;
    while parameter < symbols.length {
        if read_record_field(symbol_data, parameter, 0) == resolution_symbol_parameter() && read_record_field(detail_data, parameter, 2) == selected + 1 {
            if read_record_field(type_data, read_record_field(symbol_data, parameter, 4), 0) == 12 {
                usize argument = cleanup_borrow_argument(c, action, ordinal);
                if argument < syntax.length { cleanup_borrow_check_path(c, scope_node, argument, error_data, errors); }
            }
            ordinal = ordinal + 1;
        }
        parameter = parameter + 1;
    }
}
