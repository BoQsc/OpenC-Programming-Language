import system.io;
import system.memory;
import system.text;

unsafe usize sh38_call_operation(ref IrContext context, usize call) {
    usize callee = read_record_field(context.syntax_data, call, 3);
    if callee >= context.syntax.length { return 0; }
    usize start = read_record_field(context.syntax_data, callee, 1);
    usize length = read_record_field(context.syntax_data, callee, 2);
    if span_equals_ascii(context.source, start, length, "text") { return 1; }
    usize declaration = ir_resolve_name(context, callee);
    if declaration >= context.symbols.length || read_record_field(context.symbol_data, declaration, 0) != resolution_symbol_function() { return 0; }
    usize module_index = read_record_field(context.detail_data, declaration, 0);
    if !project_module_is(context.project_source, context.module_data, module_index, "system.script") { return 0; }
    usize source_record = read_record_field(context.symbol_data, declaration, 1);
    text canonical_path = sh28_content_module_path("system.script");
    if project_source_record_path(context.project_source, context.project_root, context.source_data, source_record) != canonical_path {
        text actual_source;
        status actual = project_read_source_record(context.project_source, context.project_root, context.source_data, source_record, out actual_source);
        if !actual.ok { return 0; }
        text canonical_source;
        status canonical = sh28_content_read(canonical_path, out canonical_source);
        if !canonical.ok { return 0; }
        if actual_source != canonical_source { return 0; }
    }
    if d_symbol_name_is(context, declaration, "print") { return 2; }
    if d_symbol_name_is(context, declaration, "println") { return 3; }
    if d_symbol_name_is(context, declaration, "write") {
        if read_record_field(context.syntax_data, call, 4) == 2 {
            usize argument = sh38_call_argument(context, call, 1);
            if !sh38_text_part_type(context, ir_node_type(context, argument, semantic_type_error())) { return 0; }
        }
        return 4;
    }
    if d_symbol_name_is(context, declaration, "append") { return 5; }
    if d_symbol_name_is(context, declaration, "fail") { return 6; }
    return 0;
}

unsafe bool sh38_text_part_type(ref IrContext context, usize type_id) {
    if type_id >= context.types.length { return false; }
    type_id = native_representation_type(context, type_id);
    if read_record_field(context.type_data, type_id, 0) == 12 {
        type_id = native_representation_type(context, read_record_field(context.type_data, type_id, 1));
    }
    usize kind = read_record_field(context.type_data, type_id, 0);
    return kind >= 2 && kind <= 7 && kind != 0;
}

unsafe bool sh38_text_type(ref IrContext context, usize type_id) {
    if type_id >= context.types.length { return false; }
    type_id = native_representation_type(context, type_id);
    if read_record_field(context.type_data, type_id, 0) == 12 {
        type_id = native_representation_type(context, read_record_field(context.type_data, type_id, 1));
    }
    return read_record_field(context.type_data, type_id, 0) == 7;
}

unsafe usize sh38_call_argument(ref IrContext context, usize call, usize index) {
    ir_index_call_arguments(context, call);
    usize argument = ir_call_argument_node(context, call, index);
    if argument < context.syntax.length { return argument; }
    IrBounds bounds = ir_argument_bounds(context, call, index);
    if bounds.valid { return ir_root_in_bounds(context, bounds.start, bounds.end); }
    return context.syntax.length;
}

unsafe usize sh38_validate_call(ref IrContext context, usize call) {
    usize operation = sh38_call_operation(context, call);
    usize count = read_record_field(context.syntax_data, call, 4);
    usize maximum = 256;
    if operation == 4 || operation == 5 { maximum = 257; }
    if count > maximum { acceptance_report_node(context, "calls", "text_part_limit", call); return 1; }
    if (operation == 4 || operation == 5) && count < 1 {
        acceptance_report_node(context, "calls", "arity", call); return 1;
    }
    if operation == 6 && count != 1 { acceptance_report_node(context, "calls", "arity", call); return 1; }
    usize errors = 0;
    usize index = 0;
    while index < count {
        usize argument = sh38_call_argument(context, call, index);
        if acceptance_large_literal(context, argument) {
            acceptance_report_node(context, "calls", "large_literal", argument); errors = errors + 1;
        }
        if ((operation == 4 || operation == 5) && index == 0) || operation == 6 {
            if !sh38_text_type(context, ir_node_type(context, argument, semantic_type_error())) {
                acceptance_report_node(context, "calls", "argument_type", argument); errors = errors + 1;
            }
            index = index + 1;
            continue;
        }
        if argument >= context.syntax.length || read_record_field(context.syntax_data, argument, 0) == 51 ||
            !sh38_text_part_type(context, ir_node_type(context, argument, semantic_type_error())) {
            acceptance_report_node(context, "calls", "text_part_type", argument);
            errors = errors + 1;
        }
        index = index + 1;
    }
    return errors;
}

unsafe usize sh38_lower_call(ref IrContext context, usize call, usize operation) {
    usize count = read_record_field(context.syntax_data, call, 4);
    ptr byte values = memory.alloc((count + 1) * size_of(usize));
    if values == null { context.types.capacity = 0; return 0; }
    usize index = 0;
    while index < count {
        usize argument = sh38_call_argument(context, call, index);
        usize expected = ir_node_type(context, argument, semantic_type_error());
        if expected < context.types.length && read_record_field(context.type_data, expected, 0) == 12 {
            expected = read_record_field(context.type_data, expected, 1);
        }
        usize value = ir_lower_node(context, argument, expected, 0);
        write_usize(values, index * size_of(usize), value);
        index = index + 1;
    }
    usize first = context.operands.length;
    index = 0;
    if operation == 4 || operation == 5 { index = 1; }
    while index < count {
        ir_operand_empty(context, read_usize(values, index * size_of(usize)));
        index = index + 1;
    }
    if operation == 4 || operation == 5 {
        usize combined = ir_emit_value(context, ir_op_call(), semantic_type_text(), call, 9, 1, 0, first, count - 1);
        first = context.operands.length;
        ir_operand_empty(context, read_usize(values, 0));
        ir_operand_empty(context, combined);
        usize callee = read_record_field(context.syntax_data, call, 3);
        usize target = ir_resolve_name(context, callee);
        memory.free(values);
        return ir_emit_value(context, ir_op_call(), semantic_type_void(), call, 3, target, 0, first, 2);
    }
    memory.free(values);
    usize result_type = semantic_type_void();
    if operation == 1 { result_type = semantic_type_text(); }
    return ir_emit_value(context, ir_op_call(), result_type, call, 9, operation, 0, first, count);
}

unsafe bool sh38_eval_call(ref Sh28Session session, ref IrContext context, usize instruction, ptr byte destination) {
    usize operation = read_record_field(context.instruction_detail, instruction, 1);
    usize count = d_operand_count(context, instruction);
    if count > 256 || operation < 1 || (operation > 3 && operation != 6) { return false; }
    if operation == 6 {
        sh28_error(session, "error[OPENC-SCRIPT-FAILURE-001]: ");
        d_put(session.diagnostic, sh28_text(sh28_value(session, d_operand_value(context, instruction, 0))));
        session.valid = false;
        return false;
    }
    usize capacity = 1;
    usize measured = 0;
    while measured < count {
        ptr byte value = sh28_deref(sh28_value(session, d_operand_value(context, instruction, measured)));
        usize type_id = native_representation_type(context, read_record_field(value, 0, 2));
        usize amount = 32;
        if read_record_field(context.type_data, type_id, 0) == 7 { amount = text.byte_length(sh28_text(value)); }
        if amount > 1048576 || capacity > 1056769 - amount { sh28_error(session, "error[OPENC-TEXT-LIMIT-001]: constructed text exceeds 1 MiB"); return false; }
        capacity = capacity + amount;
        measured = measured + 1;
    }
    if operation == 3 { capacity = capacity + 1; }
    DBuffer combined = d_buffer_create(capacity);
    ptr byte owner = reinterpret(ptr byte, &combined);
    scope d_buffer_destroy_owner(owner);
    usize index = 0;
    while index < count {
        ptr byte value = sh28_value(session, d_operand_value(context, instruction, index));
        sh28_format(session, value, combined);
        index = index + 1;
    }
    if operation == 3 { d_put(combined, "\n"); }
    if !combined.ok || combined.length > 1048576 { sh28_error(session, "error[OPENC-TEXT-LIMIT-001]: constructed text exceeds 1 MiB"); return false; }
    if operation == 1 { sh28_set_text(session, destination, d_buffer_text(combined)); return session.valid; }
    if session.stream_output {
        if combined.length > 1048576 - session.streamed_output_bytes { return false; }
        io.print(d_buffer_text(combined));
        session.streamed_output_bytes = session.streamed_output_bytes + combined.length;
    } else { d_put(session.output, d_buffer_text(combined)); }
    return session.output.ok;
}

unsafe void sh38_diagnostic_excerpt(ref DBuffer output, text source, usize start, usize length) {
    if start > text.byte_length(source) { return; }
    usize begin = start;
    while begin > 0 && byte_at_or_zero(source, begin - 1) != 10 { begin = begin - 1; }
    usize end = start;
    while end < text.byte_length(source) && byte_at_or_zero(source, end) != 10 && end - begin < 240 { end = end + 1; }
    if end > begin && byte_at_or_zero(source, end - 1) == 13 { end = end - 1; }
    d_put(output, "\n  | ");
    usize cursor = begin;
    while cursor < end {
        u8 character = byte_at_or_zero(source, cursor);
        if character == 9 { d_put(output, "    "); }
        else if character < 32 || character == 127 { d_put(output, "?"); }
        else { d_put_byte(output, character); }
        cursor = cursor + 1;
    }
    d_put(output, "\n  | ");
    cursor = begin;
    while cursor < start && cursor < end {
        u8 character = byte_at_or_zero(source, cursor);
        if character == 9 { d_put(output, "    "); }
        else if (character & 192) != 128 { d_put(output, " "); }
        cursor = cursor + 1;
    }
    d_put(output, "^");
    usize extent = length;
    if extent > 48 { extent = 48; }
    usize marked = 1;
    while marked < extent && start + marked < end {
        if (byte_at_or_zero(source, start + marked) & 192) != 128 { d_put(output, "~"); }
        marked = marked + 1;
    }
}

unsafe bool sh38_preflight_calls(ref Sh28Session session, ref IrContext context,
    ptr byte visited, ptr byte queue, ref usize queued) {
    usize instruction = 0;
    while instruction < context.instructions.length {
        usize opcode = read_record_field(context.instruction_data, instruction, 2);
        usize kind = read_record_field(context.instruction_detail, instruction, 0);
        if (opcode == ir_op_call() || opcode == ir_op_scope_register()) && kind == 3 {
            usize target = read_record_field(context.instruction_detail, instruction, 1);
            if !sh28_external_preflight(session, context, target, d_operand_count(context, instruction)) {
                usize span = read_record_field(context.instruction_data, instruction, 4);
                sh28_eval_diagnostic_position(session, context, context.source_record,
                    resolution_span_start(span), resolution_span_length(span));
                return false;
            }
            if target < context.symbols.length && *(visited + target) == cast(byte, 0) {
                CExternalLinkSpan link = c_external_link_span(context, target);
                *(visited + target) = cast(byte, 1);
                if !link.found {
                    usize queue_index = queued;
                    if queue_index >= context.symbols.length { sh28_error(session, "error[OPENC-CAPABILITY-LIMIT-001]: function dependency queue is full"); return false; }
                    write_usize(queue, queue_index * size_of(usize), target); queued = queue_index + 1;
                }
            }
        }
        instruction = instruction + 1;
    }
    return true;
}

unsafe bool sh38_preflight_function(ref Sh28Session session, ref IrContext base,
    usize target, ptr byte visited, ptr byte queue, ref usize queued) {
    IrContext cached = sh28_context_clone(base);
    if sh38_vm_cache_get(session, base, target, cached) {
        bool cached_valid = sh38_preflight_calls(session, cached, visited, queue, queued);
        base.types = cached.types;
        return cached_valid;
    }
    usize source_record = read_record_field(base.symbol_data, target, 1);
    IrContext source = sh28_eval_modules_context(session, base, source_record);
    if source.syntax_data == null { return false; }
    IrContext function = sh28_context_clone(source);
    function.next_value = 1;
    function.blocks = PackedBuffer{length = 0, capacity = source.syntax.length + 32};
    function.instructions = PackedBuffer{length = 0, capacity = source.syntax.length * 3 + 64};
    function.operands = PackedBuffer{length = 0, capacity = source.syntax.length * 4 + 64};
    function.block_data = memory.alloc(function.blocks.capacity * record_stride());
    function.instruction_data = memory.alloc(function.instructions.capacity * record_stride());
    function.instruction_detail = memory.alloc(function.instructions.capacity * record_stride());
    function.operand_data = memory.alloc(function.operands.capacity * record_stride());
    function.local_values = memory.alloc((base.symbols.length + 1) * size_of(usize));
    bool valid = function.block_data != null && function.instruction_data != null &&
        function.instruction_detail != null && function.operand_data != null && function.local_values != null;
    if valid {
        ir_initialize_local_values(function);
        ir_lower_function(function, read_record_field(base.detail_data, target, 1), target);
        valid = function.types.capacity != 0 && sh38_preflight_calls(session, function, visited, queue, queued);
        base.types = function.types;
    } else { sh28_error(session, "error[OPENC-CAPABILITY-MEMORY-001]: cannot prepare function capability checks"); }
    memory.free(function.local_values); memory.free(function.operand_data);
    memory.free(function.instruction_detail); memory.free(function.instruction_data); memory.free(function.block_data);
    c_release_source_context(source, null);
    return valid;
}

unsafe bool sh38_preflight(ref Sh28Session session, ref IrContext context) {
    ptr byte visited = memory.alloc(context.symbols.length + 1);
    ptr byte queue = memory.alloc((context.symbols.length + 1) * size_of(usize));
    if visited == null || queue == null {
        memory.free(visited); memory.free(queue);
        sh28_error(session, "error[OPENC-CAPABILITY-MEMORY-001]: cannot prepare capability dependency queue"); return false;
    }
    scope memory.free(visited); scope memory.free(queue);
    usize index = 0;
    while index <= context.symbols.length { *(visited + index) = cast(byte, 0); index = index + 1; }
    usize queued = 0;
    bool valid = sh38_preflight_calls(session, context, visited, queue, queued);
    index = 0;
    while valid && index < queued {
        valid = sh38_preflight_function(session, context, read_usize(queue, index * size_of(usize)), visited, queue, queued);
        index = index + 1;
    }
    return valid;
}
