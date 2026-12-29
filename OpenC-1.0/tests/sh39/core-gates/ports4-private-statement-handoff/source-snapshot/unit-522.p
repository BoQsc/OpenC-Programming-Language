import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void sh28_frame_initialize(ptr byte frame, usize count) {
    usize index = 0;
    while index < count {
        sh28_zero(frame + index * record_stride(), semantic_type_error());
        index = index + 1;
    }
}

unsafe void sh28_frame_release(ref Sh28Session session, ref IrContext context, ptr byte frame, usize count) {
    usize index = 0;
    while index < count {
        sh28_release_owned_value(session, context, frame + index * record_stride(), 0);
        index = index + 1;
    }
}

unsafe bool sh28_invoke(ref Sh28Session session, ref IrContext context, usize target,
    ptr byte arguments, usize count, ptr byte destination) {
    if target >= context.symbols.length || count != ir_parameter_count(context, target) || session.depth >= 128 { return false; }
    IrContext function = sh28_context_clone(context);
    bool cached = sh38_vm_cache_get(session, context, target, function);
    usize target_source = read_record_field(context.symbol_data, target, 1);
    if !cached && target_source != context.source_record {
        IrContext imported = sh28_context_clone(context);
        bool borrowed = sh38_vm_cache_context(session, context, target_source, imported);
        if !borrowed { imported = sh28_eval_modules_context(session, context, target_source); }
        if imported.syntax_data == null { return false; }
        bool imported_ok = sh28_invoke(session, imported, target, arguments, count, destination);
        if imported.types.length > context.types.length { context.types = imported.types; }
        if !borrowed { c_release_source_context(imported, null); }
        return imported_ok;
    }
    if !cached {
        usize node = read_record_field(context.detail_data, target, 1);
        usize body = ir_largest_direct_block(context, node);
        if body >= context.syntax.length || byte_at_or_zero(context.source, read_record_field(context.syntax_data, body, 1)) != 123 {
            return sh28_eval_external(session, context, target, arguments, count, destination);
        }
        function = sh28_context_clone(context);
        function.next_value = 1;
        function.blocks = PackedBuffer{ length = 0, capacity = context.syntax.length + 32 };
        function.instructions = PackedBuffer{ length = 0, capacity = context.syntax.length * 3 + 64 };
        function.operands = PackedBuffer{ length = 0, capacity = context.syntax.length * 4 + 64 };
        function.block_data = memory.alloc(function.blocks.capacity * record_stride());
        function.instruction_data = memory.alloc(function.instructions.capacity * record_stride());
        function.instruction_detail = memory.alloc(function.instructions.capacity * record_stride());
        function.operand_data = memory.alloc(function.operands.capacity * record_stride());
        function.local_values = memory.alloc((context.symbols.length + 1) * size_of(usize));
        if function.block_data == null || function.instruction_data == null || function.instruction_detail == null || function.operand_data == null || function.local_values == null {
            memory.free(function.block_data); memory.free(function.instruction_data); memory.free(function.instruction_detail);
            memory.free(function.operand_data); memory.free(function.local_values); return false;
        }
        ir_initialize_local_values(function);
        ir_lower_function(function, node, target);
    }
    ptr byte frame = memory.alloc((function.next_value + 1) * record_stride());
    if frame == null {
        if !cached {
            memory.free(function.block_data); memory.free(function.instruction_data); memory.free(function.instruction_detail);
            memory.free(function.operand_data); memory.free(function.local_values);
        }
        return false;
    }
    sh28_frame_initialize(frame, function.next_value + 1);
    usize instruction = 0;
    while instruction < function.instructions.length {
        if read_record_field(function.instruction_data, instruction, 2) == ir_op_local_alloc() {
            usize parameter = c_local_parameter(function, instruction);
            if parameter < function.symbols.length {
                usize index = 0;
                while index < count && ir_parameter_at(function, target, index) != parameter { index = index + 1; }
                if index < count {
                    usize result = read_record_field(function.instruction_data, instruction, 1);
                    ptr byte argument = arguments + index * record_stride();
                    usize expected = read_record_field(function.instruction_data, instruction, 3);
                    usize expected_kind = read_record_field(function.type_data, native_representation_type(function, expected), 0);
                    if expected_kind != 12 && expected_kind != 13 { argument = sh28_deref(argument); }
                    sh28_clone_value(session, function, frame + result * record_stride(), argument, 0);
                    write_record_field(frame + result * record_stride(), 0, 2, expected);
                }
            }
        }
        instruction = instruction + 1;
    }
    ptr byte frame_origins = memory.alloc((function.next_value + 1) * size_of(usize));
    if frame_origins == null || !session.valid {
        sh28_frame_release(session, function, frame, function.next_value + 1);
        memory.free(frame_origins); memory.free(frame);
        if !cached {
            memory.free(function.block_data); memory.free(function.instruction_data); memory.free(function.instruction_detail);
            memory.free(function.operand_data); memory.free(function.local_values);
        }
        return false;
    }
    ptr byte caller_origins = session.origins; session.origins = ir_pointer_alias(frame_origins);
    ptr byte caller_values = session.values; usize caller_capacity = session.value_capacity;
    session.values = ir_pointer_alias(frame); session.value_capacity = function.next_value + 1;
    session.depth = session.depth + 1; usize cleanup_first = session.cleanup_count;
    bool ok = sh28_eval_ir(session, function, 0, destination);
    sh28_session_cleanup(session, cleanup_first);
    sh28_frame_release(session, function, frame, function.next_value + 1);
    session.depth = session.depth - 1;
    session.values = caller_values; session.value_capacity = caller_capacity; session.origins = caller_origins;
    memory.free(frame_origins); memory.free(frame);
    if !cached {
        memory.free(function.block_data); memory.free(function.instruction_data);
        memory.free(function.instruction_detail); memory.free(function.operand_data); memory.free(function.local_values);
    }
    if function.types.length > context.types.length { context.types = function.types; }
    return ok;
}
unsafe bool sh28_call_function(ref Sh28Session session, ref IrContext context,
    usize instruction, ptr byte destination) {
    usize count = d_operand_count(context, instruction);
    if count > 128 { return false; }
    ptr byte arguments = memory.alloc((count + 1) * record_stride());
    if arguments == null { return false; } scope memory.free(arguments);
    usize index = 0;
    while index < count {
        ptr byte original = sh28_value(session, d_operand_value(context, instruction, index));
        ptr byte argument = arguments + index * record_stride();
        sh28_copy(argument, original);
        usize target = read_record_field(context.instruction_detail, instruction, 1);
        usize parameter = ir_parameter_at(context, target, index);
        if parameter < context.symbols.length {
            usize expected = read_record_field(context.symbol_data, parameter, 4);
            usize actual = read_record_field(original, 0, 2);
            if read_record_field(context.type_data, expected, 0) == 11 && read_record_field(context.type_data, actual, 0) == 10 {
                usize origin = read_usize(session.origins, d_operand_value(context, instruction, index) * size_of(usize));
                if origin != 0 { sh28_copy(argument, resolution_pointer_decode(origin)); }
                write_record_field(argument, 0, 2, expected);
            }
            bool reference = read_record_field(context.detail_data, parameter, 3) == 1 || read_record_field(context.type_data, expected, 0) == 12;
            if reference && read_record_field(argument, 0, 3) == 0 {
                write_record_field(argument, 0, 0, resolution_pointer_encode(original));
                write_record_field(argument, 0, 3, resolution_pointer_encode(original));
            }
        }
        index = index + 1;
    }
    return sh28_invoke(session, context, read_record_field(context.instruction_detail, instruction, 1), arguments, count, destination);
}
unsafe bool sh28_register_cleanup(ref Sh28Session session, ref IrContext context, usize instruction) {
    if read_record_field(context.instruction_detail, instruction, 0) == 8 {
        usize block = read_record_field(context.instruction_detail, instruction, 1);
        if block >= context.syntax.length { return false; }
        if session.depth == 0 && block == ir_largest_direct_block(context, context.function_node) { return true; }
        usize start = read_record_field(context.syntax_data, block, 1);
        usize length = read_record_field(context.syntax_data, block, 2);
        usize first = session.cleanup_count;
        while first != 0 {
            usize cleanup_record = first - 1;
            usize position = read_record_field(session.cleanup_scopes, cleanup_record, 0);
            if read_record_field(session.cleanup_scopes, cleanup_record, 1) != session.depth ||
                read_record_field(session.cleanup_scopes, cleanup_record, 2) != context.source_record ||
                (session.depth == 0 && read_record_field(session.cleanup_scopes, cleanup_record, 3) != session.cell_fragment_count) ||
                position < start || position - start >= length { break; }
            first = first - 1;
        }
        sh28_session_cleanup(session, first);
        return session.valid;
    }
    if session.cleanup_count >= 1024 { return false; }
    usize count = d_operand_count(context, instruction);
    ptr byte args = sh28_allocate(session, (count + 1) * record_stride()); if args == null { return false; }
    sh28_frame_initialize(args, count + 1);
    usize index = 0;
    while index < count {
        usize value_id = d_operand_value(context, instruction, index);
        ptr byte original = sh28_value(session, value_id); ptr byte argument = args + index * record_stride();
        usize expected = read_record_field(original, 0, 2);
        bool borrowed = false;
        if read_record_field(context.instruction_detail, instruction, 0) == 3 {
            usize selected = read_record_field(context.instruction_detail, instruction, 1);
            usize parameter = ir_parameter_at(context, selected, index);
            if parameter < context.symbols.length {
                expected = read_record_field(context.symbol_data, parameter, 4);
                borrowed = read_record_field(context.detail_data, parameter, 3) == 1;
            }
        }
        usize expected_kind = read_record_field(context.type_data, native_representation_type(context, expected), 0);
        if borrowed || expected_kind == 12 {
            sh28_copy(argument, original);
            if read_record_field(argument, 0, 3) == 0 {
                usize origin = read_usize(session.origins, value_id * size_of(usize));
                if origin == 0 { origin = resolution_pointer_encode(original); }
                write_record_field(argument, 0, 0, origin); write_record_field(argument, 0, 3, origin); write_record_field(argument, 0, 2, expected);
            }
        } else {
            ptr byte source = original;
            if expected_kind != 13 { source = sh28_deref(original); }
            sh28_clone_value(session, context, argument, source, 0);
        }
        index = index + 1;
    }
    if !session.valid {
        sh28_frame_release(session, context, args, count + 1);
        if !sh28_release_allocation(session, resolution_pointer_encode(args)) { session.valid = false; }
        return false;
    }
    DCompilerCallSpan call = native_runtime_call_span(context,
        read_record_field(context.instruction_detail, instruction, 0),
        read_record_field(context.instruction_detail, instruction, 1),
        read_record_field(context.instruction_detail, instruction, 2));
    text name = project_slice(call.source, call.start, call.length);
    ptr byte name_data = sh28_allocate(session, text.byte_length(name));
    if name_data == null {
        sh28_frame_release(session, context, args, count + 1);
        if !sh28_release_allocation(session, resolution_pointer_encode(args)) { session.valid = false; }
        return false;
    }
    text.copy_utf8_unchecked(name_data, name);
    usize record = session.cleanup_count;
    write_record_field(session.cleanups, record, 0, resolution_pointer_encode(name_data));
    write_record_field(session.cleanups, record, 1, text.byte_length(name));
    write_record_field(session.cleanups, record, 2, resolution_pointer_encode(args));
    write_record_field(session.cleanups, record, 3, count);
    usize target = ~cast(usize, 0);
    if read_record_field(context.instruction_detail, instruction, 0) == 3 {
        target = read_record_field(context.instruction_detail, instruction, 1);
    }
    write_record_field(session.cleanups, record, 4, target);
    write_record_field(session.cleanup_scopes, record, 0, resolution_span_start(read_record_field(context.instruction_data, instruction, 4)));
    write_record_field(session.cleanup_scopes, record, 1, session.depth);
    write_record_field(session.cleanup_scopes, record, 2, context.source_record);
    write_record_field(session.cleanup_scopes, record, 3, session.cell_fragment_count);
    session.cleanup_count = record + 1; return true;
}
unsafe void sh28_session_cleanup(ref Sh28Session session, usize first) {
    usize result_value = session.result_value; usize result_type = session.result_type;
    bool valid = session.valid; bool cleanup_ok = true; session.valid = true;
    while session.cleanup_count > first {
        session.cleanup_count = session.cleanup_count - 1;
        usize record = session.cleanup_count;
        usize name_address = read_record_field(session.cleanups, record, 0);
        text name = text.from_utf8(resolution_pointer_decode(name_address), read_record_field(session.cleanups, record, 1));
        ptr byte args = resolution_pointer_decode(read_record_field(session.cleanups, record, 2));
        usize count = read_record_field(session.cleanups, record, 3);
        usize target = read_record_field(session.cleanups, record, 4);
        if name == "memory.free" || name == "system.memory.free" { if !sh28_release_allocation(session, sh28_word(args)) { cleanup_ok = false; } }
        else if name != "destroy" && target < session.context.symbols.length {
            ptr byte result = memory.alloc(record_stride());
            if result != null {
                sh28_zero(result, semantic_type_void());
                if !sh28_invoke(session, session.context, target, args, count, result) { cleanup_ok = false; }
                memory.free(result);
            } else { cleanup_ok = false; }
        }
        sh28_frame_release(session, session.context, args, count + 1);
        if !sh28_release_allocation(session, resolution_pointer_encode(args)) { cleanup_ok = false; }
        if !sh28_release_allocation(session, name_address) { cleanup_ok = false; }
        if !session.valid { cleanup_ok = false; session.valid = true; }
    }
    session.valid = valid && cleanup_ok;
    session.result_value = result_value; session.result_type = result_type;
    if !cleanup_ok && session.diagnostic.length == 0 { sh28_error(session, "error[SH28-CLEANUP]: cleanup failed; reset required"); }
}
unsafe bool sh28_release_allocation(ref Sh28Session session, usize address) {
    if address == 0 { return true; }
    usize index = 0;
    while index < session.allocation_count {
        if read_usize(session.allocation_views, index * size_of(usize)) == address {
            usize size = read_usize(session.allocation_sizes, index * size_of(usize));
            memory.free(resolution_pointer_decode(read_usize(session.allocations, index * size_of(usize))));
            usize last = session.allocation_count - 1;
            if index != last {
                write_usize(session.allocations, index * size_of(usize), read_usize(session.allocations, last * size_of(usize)));
                write_usize(session.allocation_views, index * size_of(usize), read_usize(session.allocation_views, last * size_of(usize)));
                write_usize(session.allocation_sizes, index * size_of(usize), read_usize(session.allocation_sizes, last * size_of(usize)));
            }
            write_usize(session.allocations, last * size_of(usize), 0);
            write_usize(session.allocation_views, last * size_of(usize), 0);
            write_usize(session.allocation_sizes, last * size_of(usize), 0);
            session.allocation_count = last;
            session.allocation_bytes = session.allocation_bytes - size;
            return true;
        }
        index = index + 1;
    }
    return false;
}
unsafe IrContext sh28_context_clone(ref IrContext base) {
    return IrContext{
        project_source = base.project_source,
        project_root = base.project_root,
        source = base.source,
        module_data = base.module_data,
        modules = base.modules,
        source_data = base.source_data,
        type_data = base.type_data,
        types = base.types,
        symbol_data = base.symbol_data,
        detail_data = base.detail_data,
        symbols = base.symbols,
        token_data = base.token_data,
        tokens = base.tokens,
        syntax_data = base.syntax_data,
        syntax = base.syntax,
        module_index = base.module_index,
        source_record = base.source_record,
        function_node = base.function_node,
        function_symbol = base.function_symbol,
        function_alloc_probe_node = base.function_alloc_probe_node,
        function_alloc_probe_state = base.function_alloc_probe_state,
        native_compact_updates = base.native_compact_updates,
        function_result = base.function_result,
        function_local_first = base.function_local_first,
        function_local_end = base.function_local_end,
        name_cache = base.name_cache,
        spelling_cache = base.spelling_cache,
        spelling_cache_capacity = base.spelling_cache_capacity,
        call_cache = base.call_cache,
        call_argument_first = base.call_argument_first,
        call_argument_last = base.call_argument_last,
        argument_next = base.argument_next,
        type_cache = base.type_cache,
        resolved_type_ref_cache = base.resolved_type_ref_cache,
        left_expression_cache = base.left_expression_cache,
        right_expression_cache = base.right_expression_cache,
        block_parent_cache = base.block_parent_cache,
        control_parent_cache = base.control_parent_cache,
        statement_nodes = base.statement_nodes,
        statement_count = base.statement_count,
        block_statement_first = base.block_statement_first,
        statement_next = base.statement_next,
        control_block_first = base.control_block_first,
        block_next = base.block_next,
        control_child_first = base.control_child_first,
        control_child_next = base.control_child_next,
        initializer_field_first = base.initializer_field_first,
        initializer_field_next = base.initializer_field_next,
        initializer_field_owner = base.initializer_field_owner,
        array_element_first = base.array_element_first,
        array_element_next = base.array_element_next,
        block_nodes = base.block_nodes,
        block_count = base.block_count,
        control_nodes = base.control_nodes,
        control_count = base.control_count,
        expression_nodes = base.expression_nodes,
        expression_count = base.expression_count,
        call_nodes = base.call_nodes,
        call_count = base.call_count,
        expression_start_heads = base.expression_start_heads,
        expression_start_capacity = base.expression_start_capacity,
        expression_start_next = base.expression_start_next,
        expression_next_start = base.expression_next_start,
        function_at_position = base.function_at_position,
        name_nodes = base.name_nodes,
        name_count = base.name_count,
        type_ref_nodes = base.type_ref_nodes,
        type_ref_count = base.type_ref_count,
        declaration_symbol_cache = base.declaration_symbol_cache,
        top_symbols = base.top_symbols,
        top_symbol_count = base.top_symbol_count,
        function_bucket_heads = base.function_bucket_heads,
        function_bucket_capacity = base.function_bucket_capacity,
        function_bucket_next = base.function_bucket_next,
        function_parameter_first = base.function_parameter_first,
        function_parameter_count = base.function_parameter_count,
        parameter_next = base.parameter_next,
        function_local_range_first = base.function_local_range_first,
        function_local_range_end = base.function_local_range_end,
        type_aggregate_symbols = base.type_aggregate_symbols,
        aggregate_field_first = base.aggregate_field_first,
        field_next = base.field_next,
        enum_item_value = base.enum_item_value,
        symbol_export_cache = base.symbol_export_cache,
        native_layout_size_cache = base.native_layout_size_cache,
        native_layout_alignment_cache = base.native_layout_alignment_cache,
        native_layout_state_cache = base.native_layout_state_cache,
        local_values = base.local_values,
        block_data = base.block_data,
        blocks = base.blocks,
        instruction_data = base.instruction_data,
        instruction_detail = base.instruction_detail,
        instructions = base.instructions,
        operand_data = base.operand_data,
        operands = base.operands,
        break_data = base.break_data,
        break_depth = base.break_depth,
        continue_data = base.continue_data,
        continue_depth = base.continue_depth,
        current_block = base.current_block,
        next_value = base.next_value,
        profile_statement_candidates = base.profile_statement_candidates,
        profile_parent_candidates = base.profile_parent_candidates,
        profile_expression_positions = base.profile_expression_positions,
        profile_syntax_candidates = base.profile_syntax_candidates,
        profile_symbol_candidates = base.profile_symbol_candidates,
        profile_type_queries_enabled = base.profile_type_queries_enabled,
        profile_type_seen = base.profile_type_seen,
        profile_type_queries = base.profile_type_queries,
        profile_type_cache_hits = base.profile_type_cache_hits,
        profile_type_uncached = base.profile_type_uncached,
        profile_type_distinct_uncached = base.profile_type_distinct_uncached,
        profile_type_repeated_uncached = base.profile_type_repeated_uncached,
        profile_type_failures = base.profile_type_failures,
        profile_type_name_uncached = base.profile_type_name_uncached,
        profile_type_literal_uncached = base.profile_type_literal_uncached,
        profile_type_unary_uncached = base.profile_type_unary_uncached,
        profile_type_binary_uncached = base.profile_type_binary_uncached,
        profile_type_assignment_uncached = base.profile_type_assignment_uncached,
        profile_type_call_uncached = base.profile_type_call_uncached,
        profile_type_other_uncached = base.profile_type_other_uncached,
        suppress_acceptance_diagnostics = base.suppress_acceptance_diagnostics,
        acceptance_diagnostic_sink = ir_pointer_alias(base.acceptance_diagnostic_sink), tooling_entry_symbol = base.tooling_entry_symbol
    };
}
