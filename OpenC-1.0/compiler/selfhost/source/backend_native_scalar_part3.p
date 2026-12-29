import system.io;
import system.memory;
import system.text;

unsafe bool native_try_load_alias(ref IrContext context, ref NativeFunction function, ptr byte order, usize ordered) {
    if function.script_trace { return false; }
    usize instruction = read_usize(order, ordered * size_of(usize));
    if read_record_field(context.instruction_data, instruction, 2) != ir_op_load() || d_operand_count(context, instruction) != 1 { return false; }
    usize result = read_record_field(context.instruction_data, instruction, 1);
    usize source = d_operand_value(context, instruction, 0);
    if result < function.first_value || source < function.first_value || result >= context.next_value || source >= context.next_value ||
        native_value_read(function, function.value_uses, result) != 1 || native_value_read(function, function.address_values, source) != 0 { return false; }
    usize type_id = native_value_read(function, function.value_types, result);
    if type_id != native_value_read(function, function.value_types, source) || type_id >= context.types.length { return false; }
    usize kind = read_record_field(context.type_data, type_id, 0);
    usize bits = read_record_field(context.type_data, type_id, 3);
    if kind == 5 || kind == 6 { bits = 8; }
    if kind != 13 && !((kind == 2 || kind == 3 || kind == 5 || kind == 6) &&
        (bits == 64 || bits == 0 || bits == 8 || bits == 16 || bits == 32)) { return false; }
    usize block = read_record_field(context.instruction_data, instruction, 0);
    usize following = ordered + 1;
    while following < context.instructions.length && following - ordered <= 32 {
        usize candidate = read_usize(order, following * size_of(usize));
        if read_record_field(context.instruction_data, candidate, 0) != block { return false; }
        usize opcode = read_record_field(context.instruction_data, candidate, 2);
        bool consumer = opcode == ir_op_binary() || opcode == ir_op_unary() || opcode == ir_op_compare() ||
            opcode == ir_op_cast() || opcode == ir_op_reinterpret();
        if opcode == ir_op_call() && read_record_field(context.instruction_detail, candidate, 0) == 3 {
            usize target = read_record_field(context.instruction_detail, candidate, 1);
            if target < context.symbols.length {
                CExternalLinkSpan link = c_external_link_span(context, target);
                if !link.found {
                    usize argument = 0;
                    while argument < d_operand_count(context, candidate) {
                        if d_operand_value(context, candidate, argument) == result {
                            usize parameter = c_call_parameter(context, candidate, argument);
                            consumer = parameter < context.symbols.length && read_record_field(context.detail_data, parameter, 3) == 0 &&
                                !c_type_is_reference(context, read_record_field(context.symbol_data, parameter, 4));
                        }
                        argument = argument + 1;
                    }
                }
            }
        }
        if opcode == ir_op_store() && d_operand_count(context, candidate) == 2 &&
            !d_operand_immediate_is(context, candidate, 0, "deref") && !d_operand_immediate_is(context, candidate, 0, "bind") {
            consumer = d_operand_value(context, candidate, 1) == result;
        }
        if consumer {
            usize argument = 0;
            while argument < d_operand_count(context, candidate) {
                if d_operand_value(context, candidate, argument) == result {
                    native_value_write(function, function.value_slots, result, native_slot(function, source));
                    if kind != 13 && bits != 0 && bits < 64 {
                        usize encoding = 2; if bits == 16 { encoding = 4; } if bits == 32 { encoding = 6; }
                        if kind == 2 { encoding = encoding + 1; }
                        *(function.constant_flags + result - function.first_value) = cast(byte, encoding);
                    }
                    return true;
                }
                argument = argument + 1;
            }
            return false;
        }
        if opcode != ir_op_load() && !native_template_literal_opcode(opcode) { return false; }
        following = following + 1;
    }
    return false;
}

unsafe void native_analyze_constant_uses(ref IrContext context, ref NativeFunction function, usize capacity) {
    usize index = 0;
    while index < capacity { *(function.constant_flags + index) = cast(byte, 0); index = index + 1; }
    if function.script_trace { return; }
    index = 0;
    while index < context.instructions.length {
        usize opcode = read_record_field(context.instruction_data, index, 2);
        usize result = read_record_field(context.instruction_data, index, 1);
        if result >= function.first_value && result < context.next_value &&
            (opcode == ir_op_const_integer() || opcode == ir_op_const_bool()) &&
            native_value_read(function, function.value_uses, result) != 0 {
            usize type_id = native_value_read(function, function.value_types, result);
            usize kind = read_record_field(context.type_data, type_id, 0);
            if kind == 2 || kind == 3 || kind == 5 || kind == 6 { *(function.constant_flags + result - function.first_value) = cast(byte, 1); }
        }
        index = index + 1;
    }
    index = 0;
    while index < context.instructions.length {
        usize opcode = read_record_field(context.instruction_data, index, 2);
        usize operand = 0;
        while operand < d_operand_count(context, index) {
            usize value = d_operand_value(context, index, operand);
            if value >= function.first_value && value < context.next_value && *(function.constant_flags + value - function.first_value) != cast(byte, 0) {
                bool allowed = opcode == ir_op_binary() || opcode == ir_op_compare() || opcode == ir_op_unary() ||
                    opcode == ir_op_branch_conditional() || opcode == ir_op_return() ||
                    opcode == ir_op_aggregate_create() || opcode == ir_op_status_create() || opcode == ir_op_array_create();
                if opcode == ir_op_store() && operand == 1 { allowed = true; }
                if opcode == ir_op_call() {
                    usize parameter = c_call_parameter(context, index, operand);
                    if parameter < context.symbols.length {
                        usize expected = read_record_field(context.symbol_data, parameter, 4);
                        allowed = read_record_field(context.detail_data, parameter, 3) == 0 &&
                            native_scalar_type(context, expected) && !c_type_is_reference(context, expected);
                    } else {
                        allowed = c_builtin_is(context, index, "memory.alloc", "system.memory.alloc") ||
                            c_builtin_is(context, index, "memory.store_usize", "system.memory.store_usize") ||
                            c_builtin_is(context, index, "process.argument", "system.process.argument") ||
                            c_builtin_is(context, index, "text.byte_at_unchecked", "system.text.byte_at_unchecked") ||
                            c_builtin_is(context, index, "io.print", "system.io.print");
                    }
                }
                if !allowed { *(function.constant_flags + value - function.first_value) = cast(byte, 0); }
            }
            operand = operand + 1;
        }
        index = index + 1;
    }
}

unsafe usize native_compact_constant_slots(ref IrContext context, ref NativeFunction function, bool compacted) {
    usize cursor = 1536; if compacted { cursor = 32; } usize index = 0;
    while index < context.instructions.length {
        usize result = read_record_field(context.instruction_data, index, 1);
        if result >= function.first_value && result < context.next_value {
            if *(function.constant_flags + result - function.first_value) == cast(byte, 1) {
                write_usize(function.value_slots, (result - function.first_value) * size_of(usize), 0);
            } else {
                NativeLayout layout = native_layout(context, read_record_field(context.instruction_data, index, 3), 0);
                usize size = 8; usize alignment = 8;
                if layout.valid { if layout.size > size { size = layout.size; } if layout.alignment > alignment { alignment = layout.alignment; } }
                cursor = x64_align_up(cursor, alignment);
                write_usize(function.value_slots, (result - function.first_value) * size_of(usize), cursor); cursor = cursor + size;
            }
        }
        index = index + 1;
    }
    cursor = x64_align_up(cursor, 8);
    write_usize(function.value_slots, (context.next_value - function.first_value) * size_of(usize), cursor); cursor = cursor + 8;
    function.cleanup_result_offset = cursor; function.cleanup_mode_offset = cursor + 8;
    if function.shared_cleanup { cursor = cursor + 16; }
    function.saved_base_offset = cursor; if function.based_frame { cursor = cursor + 8; }
    function.frame_size = x64_align_up(cursor, 16) + 8; return function.frame_size;
}

unsafe bool native_try_compare_branch(ref IrContext context, ref NativeFunction function, ptr byte order, usize ordered) {
    if ordered + 1 >= context.instructions.length { return false; }
    usize instruction = read_usize(order, ordered * size_of(usize));
    usize branch = read_usize(order, (ordered + 1) * size_of(usize));
    usize result = read_record_field(context.instruction_data, instruction, 1);
    usize block = read_record_field(context.instruction_data, instruction, 0);
    if read_record_field(context.instruction_data, instruction, 2) != ir_op_compare() ||
        read_record_field(context.instruction_data, branch, 2) != ir_op_branch_conditional() ||
        read_record_field(context.instruction_data, branch, 0) != block || d_operand_count(context, instruction) != 2 ||
        d_operand_count(context, branch) != 3 || d_operand_value(context, branch, 0) != result ||
        result < function.first_value || result >= context.next_value || native_value_read(function, function.value_uses, result) != 1 { return false; }
    usize left = d_operand_value(context, instruction, 0); usize right = d_operand_value(context, instruction, 1);
    usize type_id = native_value_read(function, function.value_types, left);
    usize kind = read_record_field(context.type_data, type_id, 0);
    if type_id != native_value_read(function, function.value_types, right) || (kind != 2 && kind != 3 && kind != 5 && kind != 6 && kind != 13) { return false; }
    bool signed_value = kind == 2; usize condition = 16;
    if d_instruction_text_is(context, instruction, "==") { condition = 4; }
    if d_instruction_text_is(context, instruction, "!=") { condition = 5; }
    if d_instruction_text_is(context, instruction, "<") { condition = 2; if signed_value { condition = 12; } }
    if d_instruction_text_is(context, instruction, "<=") { condition = 6; if signed_value { condition = 14; } }
    if d_instruction_text_is(context, instruction, ">") { condition = 7; if signed_value { condition = 15; } }
    if d_instruction_text_is(context, instruction, ">=") { condition = 3; if signed_value { condition = 13; } }
    if condition == 16 { return false; }
    native_compare_operands(function, left, right, condition == 4 || condition == 5);
    usize first = d_operand_first(context, branch);
    usize true_block = read_record_field(context.operand_data, first + 1, 2);
    usize false_block = read_record_field(context.operand_data, first + 2, 2);
    bool final_branch = read_usize(function.blocks, (context.blocks.length + 1 + block) * size_of(usize)) == branch;
    if final_branch && true_block == block + 1 { native_branch(function, false_block, condition ^ 1); }
    else { native_branch(function, true_block, condition); if !final_branch || false_block != block + 1 { native_branch(function, false_block, 16); } }
    return true;
}

unsafe void native_forward_scalar_store(ref IrContext context, ref NativeFunction function, usize instruction, usize start) {
    function.forwarded_end = 0;
    usize opcode = read_record_field(context.instruction_data, instruction, 2);
    if opcode != ir_op_const_integer() && opcode != ir_op_const_bool() && opcode != ir_op_const_float() &&
        opcode != ir_op_binary() && opcode != ir_op_unary() && opcode != ir_op_compare() { return; }
    usize result = read_record_field(context.instruction_data, instruction, 1);
    if result < function.first_value || result >= context.next_value || function.pending_store_end <= start ||
        function.pending_store_end != function.code.bytes.length { return; }
    usize slot = native_slot(function, result);
    if slot != function.pending_store_slot || function.pending_store_register > 15 { return; }
    function.forwarded_slot = slot; function.forwarded_register = function.pending_store_register; function.forwarded_end = function.pending_store_end;
}

unsafe void native_coalesce_initializers(ref IrContext context, ref NativeFunction function, usize capacity) {
    if function.script_trace { return; }
    ptr byte definitions = memory.alloc(capacity * size_of(usize));
    if definitions == null { function.code.ok = false; return; }
    scope memory.free(definitions);
    usize index = 0;
    while index < capacity { write_usize(definitions, index * size_of(usize), 0); index = index + 1; }
    index = 0;
    while index < context.instructions.length {
        usize result = read_record_field(context.instruction_data, index, 1);
        if result >= function.first_value && result < context.next_value { native_value_write(function, definitions, result, index + 1); }
        index = index + 1;
    }
    index = 0;
    while index + 1 < context.instructions.length {
        usize opcode = read_record_field(context.instruction_data, index, 2);
        bool producer = native_template_literal_opcode(opcode) || opcode == ir_op_call() || opcode == ir_op_aggregate_create() ||
            opcode == ir_op_status_create() || opcode == ir_op_array_create() || opcode == ir_op_binary() || opcode == ir_op_unary();
        usize stored = index + 1;
        usize source = read_record_field(context.instruction_data, index, 1);
        if producer && source >= function.first_value && source < context.next_value &&
            native_value_read(function, function.value_uses, source) == 1 &&
            read_record_field(context.instruction_data, stored, 2) == ir_op_store() && d_operand_count(context, stored) == 2 &&
            d_operand_value(context, stored, 1) == source && !d_operand_immediate_is(context, stored, 0, "deref") &&
            !d_operand_immediate_is(context, stored, 0, "bind") {
            usize destination = d_operand_value(context, stored, 0);
            usize block = read_record_field(context.instruction_data, index, 0);
            if destination >= function.first_value && destination < context.next_value &&
                read_record_field(context.instruction_data, stored, 0) == block &&
                native_value_read(function, function.value_types, source) == native_value_read(function, function.value_types, destination) {
                usize type_id = native_value_read(function, function.value_types, source);
                usize definition = native_value_read(function, definitions, destination);
                if definition != 0 && read_record_field(context.type_data, type_id, 0) != 12 {
                    definition = definition - 1;
                    bool safe = definition < index && read_record_field(context.instruction_data, definition, 2) == ir_op_local_alloc() &&
                        c_local_parameter(context, definition) >= context.symbols.length;
                    usize scan = definition;
                    while safe && scan <= index {
                        safe = read_record_field(context.instruction_data, scan, 0) == block;
                        usize operand = 0;
                        while safe && operand < d_operand_count(context, scan) {
                            safe = d_operand_value(context, scan, operand) != destination; operand = operand + 1;
                        }
                        scan = scan + 1;
                    }
                    if safe {
                        native_value_write(function, function.value_slots, source, native_slot(function, destination));
                        *(function.constant_flags + source - function.first_value) = cast(byte, 0);
                    }
                }
            }
        }
        index = index + 1;
    }
}

unsafe bool native_try_integer_immediate(
    ref IrContext context, ref NativeFunction function,
    usize constant_instruction, usize binary_instruction,
    usize following_instruction, ptr byte use_counts,
    ref usize instruction_count
) {
    if read_record_field(context.instruction_data, constant_instruction, 2) !=
            ir_op_const_integer() ||
        read_record_field(context.instruction_detail, constant_instruction, 0) != 4 ||
        read_record_field(context.instruction_data, binary_instruction, 2) !=
            ir_op_binary() ||
        d_operand_count(context, binary_instruction) != 2 {
        return false;
    }
    usize constant = read_record_field(
        context.instruction_data, constant_instruction, 1);
    if constant < function.first_value ||
        constant > context.next_value ||
        d_operand_value(context, binary_instruction, 1) != constant ||
        read_usize(use_counts,
            (constant - function.first_value) * size_of(usize)) != 1 {
        return false;
    }
    usize immediate = read_record_field(
        context.instruction_detail, constant_instruction, 1);
    if immediate > 127 { return false; }
    usize type_id = read_record_field(
        context.instruction_data, binary_instruction, 3);
    if type_id >= context.types.length { return false; }
    usize kind = read_record_field(context.type_data, type_id, 0);
    if kind != 2 && kind != 3 { return false; }
    usize left = d_operand_value(context, binary_instruction, 0);
    if left < function.first_value ||
        left > context.next_value ||
        native_value_read(function, function.value_types, left) != type_id {
        return false;
    }
    usize operation = 8;
    if d_instruction_text_is(context, binary_instruction, "+") {
        operation = 0;
    } else if d_instruction_text_is(context, binary_instruction, "-") {
        operation = 5;
    }
    if operation == 8 { return false; }
    usize result = read_record_field(
        context.instruction_data, binary_instruction, 1);
    NativeLayout layout = native_layout(context, type_id, 0);
    instruction_count = 2;
    if result == 0 || !layout.valid { function.code.ok = false; return true; }
    usize store_destination = result;
    if following_instruction < context.instructions.length &&
        read_record_field(context.instruction_data, following_instruction, 2) ==
            ir_op_store() &&
        d_operand_count(context, following_instruction) == 2 &&
        d_operand_value(context, following_instruction, 1) == result &&
        result >= function.first_value && result <= context.next_value &&
        read_usize(use_counts,
            (result - function.first_value) * size_of(usize)) == 1 &&
        !d_operand_immediate_is(context, following_instruction, 0, "deref") &&
        !d_operand_immediate_is(context, following_instruction, 0, "bind") {
        usize destination = d_operand_value(context, following_instruction, 0);
        if destination >= function.first_value &&
            destination <= context.next_value &&
            native_value_read(function, function.value_types, destination) == type_id &&
            native_value_read(function, function.address_values, destination) == 0 {
            store_destination = destination;
            instruction_count = 3;
        }
    }
    native_load(function, left, 0);
    x64_alu_r64_imm8(function.code, operation, 0, immediate);
    usize no_overflow = 3;
    if kind == 2 { no_overflow = 1; }
    native_require(function.code, no_overflow);
    native_check_result(context, function, type_id);
    native_store(function, store_destination, 0);
    return true;
}

unsafe void native_emit_function(
    ref IrContext context, ref DBuffer output, ref BuildTimings timings,
    usize symbol, usize entry_module, usize first, bool script_trace
) {
    if !output.ok { return; }
    // These are compiler-engineering budgets, not language limits. They stop a
    // malformed layout or capacity estimate before it can reserve gigabytes.
    usize maximum_instructions = 65536;
    usize maximum_values = 1048576;
    usize maximum_frame_bytes = 16777216;
    usize maximum_code_bytes = 67108864;
    usize maximum_constant_bytes = 33554432;
    if context.instructions.length > maximum_instructions ||
        context.next_value > maximum_values ||
        context.source.length > 16777088 {
        io.error("error[OPENC-NATIVE-BUDGET]: function ");
        io.error(project_slice(context.source,
            read_record_field(context.symbol_data, symbol, 2),
            read_record_field(context.symbol_data, symbol, 3)));
        io.error(" exceeds native IR budget; instructions=");
        io.print(context.instructions.length); io.error(" values=");
        io.print(context.next_value); io.error(" source-bytes=");
        io.print(context.source.length); io.error("\n");
        output.ok = false;
        return;
    }
    // Lowering publishes monotonically increasing function-local SSA values.
    // Its caller captures the first ID before lowering. Build types, slots,
    // operand-use counts and capacity facts together in creation order; none
    // depends on final block order. The old reference-origin pass wrote into
    // value_slots and was immediately overwritten before any reader.
    if native_try_literal_leaf(context, output, timings, symbol, entry_module, script_trace) { return; }
    usize value_capacity = context.next_value - first + 1;
    ptr byte value_types = memory.alloc(value_capacity * size_of(usize));
    ptr byte value_slots = memory.alloc(value_capacity * size_of(usize));
    ptr byte references = memory.alloc(value_capacity * size_of(usize));
    usize frame_cursor = 1536;
    usize next_result = first;
    usize scope_count = 0;
    usize return_count = 0;
    usize maximum_layout_size = 8;
    bool function_has_call = false;
    bool function_has_cast = false;
    bool function_has_small_integer = false;
    bool scalar_frame = !script_trace;
    usize argument_snapshot_calls = 0;
    usize direct_constant_capacity = 256;
    usize array_template_capacity = 0;
    usize index = 0;
    while index < context.instructions.length {
        NativeLayout instruction_layout = native_layout(context,
            read_record_field(context.instruction_data, index, 3), 0);
        if !native_scalar_type(context, read_record_field(context.instruction_data, index, 3)) { scalar_frame = false; }
        if instruction_layout.valid && instruction_layout.size > maximum_layout_size {
            maximum_layout_size = instruction_layout.size;
        }
        usize result = read_record_field(context.instruction_data, index, 1);
        if result != 0 {
            // Fail before indexing scratch if a future lowerer violates the
            // contiguous-ID handoff, rather than silently changing frame order.
            if result != next_result || result >= context.next_value {
                memory.free(references); memory.free(value_slots);
                memory.free(value_types); output.ok = false; return;
            }
            usize value_size = 8;
            usize value_alignment = 8;
            if instruction_layout.valid {
                if instruction_layout.size > value_size { value_size = instruction_layout.size; }
                if instruction_layout.alignment > value_alignment {
                    value_alignment = instruction_layout.alignment;
                }
            }
            frame_cursor = x64_align_up(frame_cursor, value_alignment);
            write_usize(value_slots, (result - first) * size_of(usize), frame_cursor);
            write_usize(value_types, (result - first) * size_of(usize),
                read_record_field(context.instruction_data, index, 3));
            frame_cursor = frame_cursor + value_size;
            next_result = next_result + 1;
        }
        usize operand_first = read_record_field(context.instruction_detail, index, 3);
        usize operand_count = d_operand_count(context, index);
        usize operand = 0;
        while operand < operand_count {
            usize value = read_record_field(context.operand_data, operand_first + operand, 0);
            if value >= first && value - first < value_capacity {
                usize offset = (value - first) * size_of(usize);
                write_usize(references, offset, read_usize(references, offset) + 1);
            }
            operand = operand + 1;
        }
        usize opcode = read_record_field(
            context.instruction_data, index, 2
        );
        if opcode == ir_op_return() || opcode == ir_op_return_void() { return_count = return_count + 1; }
        if opcode == ir_op_scope_register() && read_record_field(context.instruction_detail, index, 0) != 8 {
            scope_count = scope_count + 1;
        }
        if opcode == ir_op_call() {
            function_has_call = true;
            DCompilerCallSpan call_span = d_compiler_call_span(context,
                read_record_field(context.instruction_detail, index, 0), read_record_field(context.instruction_detail, index, 1), read_record_field(context.instruction_detail, index, 2));
            bool packed_access = native_compiler_span_is(call_span, "read_record_field") || native_compiler_span_is(call_span, "write_record_field") ||
                native_compiler_span_is(call_span, "read_usize") || native_compiler_span_is(call_span, "write_usize");
            if !packed_access { scalar_frame = false; }
            if c_builtin_is(context, index,
                "process.argument", "system.process.argument") ||
                c_builtin_is(context, index,
                "process.argument_count", "system.process.argument_count") {
                argument_snapshot_calls = argument_snapshot_calls + 1;
            }
        }
        if opcode == ir_op_cast() { function_has_cast = true; }
        if opcode == ir_op_const_integer() &&
            read_record_field(context.instruction_detail, index, 0) == 4 &&
            read_record_field(context.instruction_detail, index, 1) <= 127 {
            function_has_small_integer = true;
        }
        if opcode == ir_op_const_text() {
            direct_constant_capacity = direct_constant_capacity +
                read_record_field(context.instruction_detail, index, 2) + 1;
        }
        if opcode == ir_op_array_create() && instruction_layout.valid {
            array_template_capacity = array_template_capacity + instruction_layout.size;
        }
        index = index + 1;
    }
    if next_result != context.next_value {
        memory.free(references); memory.free(value_slots);
        memory.free(value_types); output.ok = false; return;
    }
    bool compacted_frame = scalar_frame && scope_count == 0 && !function_has_cast && maximum_layout_size <= 8 &&
        native_scalar_type(context, read_record_field(context.symbol_data, symbol, 4));
    if compacted_frame {
        usize value_index = 0;
        while value_index < value_capacity - 1 {
            usize slot = read_usize(value_slots, value_index * size_of(usize));
            write_usize(value_slots, value_index * size_of(usize), slot - 1504); value_index = value_index + 1;
        }
        frame_cursor = frame_cursor - 1504;
    }
    // Preserve the historical one-past-last sentinel slot.
    frame_cursor = x64_align_up(frame_cursor, 8);
    write_usize(value_slots, (context.next_value - first) * size_of(usize), frame_cursor);
    frame_cursor = frame_cursor + 8;
    bool shared_cleanup = scope_count != 0 && !script_trace;
    usize cleanup_result_offset = frame_cursor;
    usize cleanup_mode_offset = frame_cursor + 8;
    if shared_cleanup { frame_cursor = frame_cursor + 16; }
    bool based_frame = !compacted_frame;
    usize saved_base_offset = frame_cursor;
    if based_frame { frame_cursor = frame_cursor + 8; }
    ptr byte order = d_instruction_order(context);
    usize frame = x64_align_up(frame_cursor, 16) + 8;
    usize return_bytes = 8; if frame <= 127 { return_bytes = 5; } if based_frame { return_bytes = return_bytes + 4; }
    bool shared_return = scope_count == 0 && !script_trace && return_count > 1 && return_count * (return_bytes - 5) > return_bytes;
    usize code_capacity = context.instructions.length * 1024 +
        maximum_layout_size * 32 + 65536;
    usize relocation_capacity = context.instructions.length * 32 + 32;
    // The lazy argument snapshot includes allocation checks, CAS publication,
    // and loser cleanup. Keep its larger intrinsic expansion in the bounds;
    // the initial allocations below still grow only as actual emission needs.
    code_capacity = code_capacity + argument_snapshot_calls * 2048;
    relocation_capacity = relocation_capacity + argument_snapshot_calls * 128;
    usize constant_capacity = context.source.length * 2 + 256;
    if function_has_call {
        constant_capacity = constant_capacity + sh38_native_constant_budget(context, script_trace);
    }
    constant_capacity = constant_capacity + argument_snapshot_calls * 512;
    // A call-free function cannot enter a runtime intrinsic emitter.  Its
    // constant section contains only decoded source literals, whose encoded
    // IR spans are a conservative exact bound, plus one terminator each.
    if !function_has_call && scope_count == 0 {
        code_capacity = context.instructions.length * 256 +
            maximum_layout_size * 32 + 4096;
        // Non-cast scalar and composite instructions contribute no more than
        // four fault relocations. A checked float-to-integer cast can
        // contribute six, so retain the wider bound for any function that
        // contains a cast. Reserve one final slot for malformed fallthrough.
        relocation_capacity = context.instructions.length * 4 + 2;
        if function_has_cast {
            relocation_capacity = context.instructions.length * 6 + 2;
        }
    }
    if !function_has_call {
        constant_capacity = direct_constant_capacity;
    }
    constant_capacity = constant_capacity + array_template_capacity;
    usize initial_code_capacity = context.instructions.length * 64 + 512;
    if initial_code_capacity > code_capacity {
        initial_code_capacity = code_capacity;
    }
    usize initial_relocation_capacity = context.instructions.length + 8;
    if initial_relocation_capacity > relocation_capacity {
        initial_relocation_capacity = relocation_capacity;
    }
    if frame > maximum_frame_bytes || code_capacity > maximum_code_bytes ||
        constant_capacity > maximum_constant_bytes {
        io.error("error[OPENC-NATIVE-BUDGET]: function ");
        io.error(project_slice(context.source,
            read_record_field(context.symbol_data, symbol, 2),
            read_record_field(context.symbol_data, symbol, 3)));
        io.error(" exceeds native allocation budget; frame-bytes=");
        io.print(frame); io.error(" code-capacity="); io.print(code_capacity);
        io.error(" constant-capacity="); io.print(constant_capacity);
        io.error("\n");
        memory.free(value_slots); memory.free(order);
        memory.free(references); memory.free(value_types);
        output.ok = false;
        return;
    }
    NativeFunction function = NativeFunction{
        code = x64_code_create_bounded(
            initial_code_capacity, code_capacity,
            initial_relocation_capacity, relocation_capacity
        ),
        constants = d_buffer_create(constant_capacity),
        literal_pool = native_literal_pool_create(),
        first_value = first, frame_size = frame, based_frame = based_frame, saved_base_offset = saved_base_offset,
        indirect_return = native_indirect_aggregate(context,
            read_record_field(context.symbol_data, symbol, 4)),
        value_types = ir_pointer_alias(value_types), value_uses = ir_pointer_alias(references),
        value_origins = memory.alloc(value_capacity * size_of(usize)),
        address_values = memory.alloc(value_capacity * size_of(usize)),
        value_slots = ir_pointer_alias(value_slots),
        constant_values = memory.alloc(value_capacity * size_of(usize)),
        constant_flags = memory.alloc(value_capacity),
        blocks = memory.alloc((context.blocks.length + 1) * 2 * size_of(usize)),
        branch_patches = memory.alloc((context.instructions.length * 2 + 1) * record_stride()),
        short_patches = memory.alloc((context.next_value - first + 1) * size_of(usize)),
        branch_count = 0,
        scope_count = scope_count, script_trace = script_trace,
        forwarded_end = 0, forwarded_slot = 0, forwarded_register = 0,
        pending_store_end = 0, pending_store_slot = 0, pending_store_register = 0,
        shared_cleanup = shared_cleanup, shared_return = shared_return, cleanup_result_offset = cleanup_result_offset, cleanup_mode_offset = cleanup_mode_offset
    };
    index = 0;
    while index < value_capacity {
        write_usize(function.value_origins, index * size_of(usize), 0);
        write_usize(function.address_values, index * size_of(usize), 0);
        index = index + 1;
    }
    native_analyze_constant_uses(context, function, value_capacity);
    if !script_trace {
        frame = native_compact_constant_slots(context, function, compacted_frame);
        return_bytes = 8; if frame <= 127 { return_bytes = 5; } if based_frame { return_bytes = return_bytes + 4; }
        function.shared_return = scope_count == 0 && return_count > 1 && return_count * (return_bytes - 5) > return_bytes;
    }
    native_coalesce_initializers(context, function, value_capacity);
    index = 0;
    while index < context.instructions.length {
        usize ordered_instruction = read_usize(order, index * size_of(usize));
        usize ordered_block = read_record_field(context.instruction_data, ordered_instruction, 0);
        if ordered_block < context.blocks.length {
            write_usize(function.blocks, (context.blocks.length + 1 + ordered_block) * size_of(usize), ordered_instruction);
        }
        index = index + 1;
    }
    index = 0;
    while index < context.instructions.length {
        if read_record_field(context.instruction_data, index, 2) == ir_op_local_alloc() {
            usize parameter = c_local_parameter(context, index);
            usize result = read_record_field(context.instruction_data, index, 1);
            if parameter < context.symbols.length && result >= first && result < context.next_value {
                usize type_id = native_value_read(function, function.value_types, result);
                bool borrowed = read_record_field(context.detail_data, parameter, 3) == 1;
                bool owned_aggregate = d_parameter_owned(context, parameter) && !c_type_is_pointer_like(context, type_id);
                if borrowed || (native_scalar_type(context, type_id) && !owned_aggregate) {
                    usize position = 0;
                    while position < ir_parameter_count(context, context.function_symbol) && ir_parameter_at(context, context.function_symbol, position) != parameter { position = position + 1; }
                    if function.indirect_return { position = position + 1; }
                    native_value_write(function, function.value_slots, result, frame + 8 + position * 8);
                }
            }
        }
        index = index + 1;
    }
    native_allocate_stack(function.code, frame);
    usize allocation_prolog = function.code.bytes.length;
    usize saved_base_prolog = allocation_prolog;
    if function.based_frame {
        x64_mov_memory_r64(function.code, 4, function.saved_base_offset, 5);
        saved_base_prolog = function.code.bytes.length;
        x64_emit_rex(function.code, true, 5, 0, 4); x64_emit_u8(function.code, 141); x64_emit_memory_modrm(function.code, 5, 4, x64_frame_slot_bias());
        function.code.frame_slot_limit = function.saved_base_offset;
    }
    usize prolog = function.code.bytes.length;
    usize register_parameters = ir_parameter_count(context, context.function_symbol);
    if function.indirect_return { register_parameters = register_parameters + 1; }
    if register_parameters > 0 { x64_mov_memory_r64(function.code, 4, frame + 8, 1); }
    if register_parameters > 1 { x64_mov_memory_r64(function.code, 4, frame + 16, 2); }
    if register_parameters > 2 { x64_mov_memory_r64(function.code, 4, frame + 24, 8); }
    if register_parameters > 3 { x64_mov_memory_r64(function.code, 4, frame + 32, 9); }
    index = 0;
    while index < ir_parameter_count(context, context.function_symbol) {
        usize position = index; if function.indirect_return { position = position + 1; }
        usize parameter = ir_parameter_at(context, context.function_symbol, index);
        if position < 4 && parameter < context.symbols.length && native_float_type(context,
            read_record_field(context.symbol_data, parameter, 4)) {
            x64_movq_r64_xmm(function.code, 0, position);
            x64_mov_memory_r64(function.code, 4, frame + 8 + position * 8, 0);
        }
        index = index + 1;
    }
    if function.indirect_return { x64_mov_memory_r64(function.code, 4, 240, 1); }
    sh38_native_trace_initialize(function);
    if scope_count > 32 { function.code.ok = false; }
    if scope_count != 0 && function.code.ok { x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); }
    index = 0;
    while index < scope_count && function.code.ok {
        x64_mov_memory_r64(function.code, 4, 1024 + index * 8, 0);
        index = index + 1;
    }
    usize block = 0;
    usize failed_instruction = context.instructions.length;
    index = 0;
    while block < context.blocks.length && function.code.ok {
        function.forwarded_end = 0;
        write_usize(function.blocks, block * size_of(usize), function.code.bytes.length);
        while index < context.instructions.length && read_record_field(
            context.instruction_data, read_usize(order, index * size_of(usize)), 0
        ) == block && function.code.ok {
            usize lowering_instruction = read_usize(order, index * size_of(usize));
            bool immediate_pair = false;
            usize fused_count = 0;
            if !script_trace && native_try_literal_return(context, function, order, index, references) {
                if !function.code.ok { failed_instruction = lowering_instruction; }
                function.forwarded_end = 0; index = index + 2; continue;
            }
            if native_try_compare_branch(context, function, order, index) { function.forwarded_end = 0; index = index + 2; continue; }
            if native_try_load_alias(context, function, order, index) { index = index + 1; continue; }
            if native_try_literal_array(context, function, order, index, fused_count) {
                if !function.code.ok { failed_instruction = lowering_instruction; }
                index = index + fused_count;
                function.forwarded_end = 0;
                continue;
            }
            if function_has_small_integer &&
                index + 1 < context.instructions.length {
                usize next_instruction = read_usize(
                    order, (index + 1) * size_of(usize));
                if read_record_field(context.instruction_data,
                        next_instruction, 0) == block {
                    usize following_instruction = context.instructions.length;
                    if index + 2 < context.instructions.length {
                        usize candidate = read_usize(
                            order, (index + 2) * size_of(usize));
                        if read_record_field(context.instruction_data,
                                candidate, 0) == block {
                            following_instruction = candidate;
                        }
                    }
                    immediate_pair = native_try_integer_immediate(
                        context, function, lowering_instruction,
                        next_instruction, following_instruction,
                        references, fused_count);
                    if immediate_pair {
                        if !function.code.ok {
                            failed_instruction = next_instruction;
                        }
                        index = index + fused_count;
                    }
                }
            }
            if !immediate_pair {
                usize emission_start = function.code.bytes.length;
                native_scalar_instruction(context, function, lowering_instruction);
                native_forward_scalar_store(context, function, lowering_instruction, emission_start);
                if !function.code.ok { failed_instruction = lowering_instruction; }
                index = index + 1;
            }
        }
        block = block + 1;
    }
    // A malformed fallthrough must not enter the next function.
    x64_call_symbol(function.code, cast(usize, 4294967295), 0);
    if function.shared_return {
        write_usize(function.blocks, context.blocks.length * size_of(usize), function.code.bytes.length);
        if function.based_frame { x64_mov_r64_memory(function.code, 5, 4, function.saved_base_offset); }
        x64_add_rsp(function.code, function.frame_size); x64_ret(function.code);
    }
    if function_has_call || function.code.relocations.length != 0 || scope_count != 0 || script_trace {
        native_checked_cleanup_pad(context, function);
    }
    index = 0;
    while index < function.branch_count && function.code.ok {
        usize offset = read_record_field(function.branch_patches, index, 0);
        usize target = read_record_field(function.branch_patches, index, 1);
        usize block_count = context.blocks.length; if function.shared_cleanup || function.shared_return { block_count = block_count + 1; }
        if target >= block_count { function.code.ok = false; }
        else {
            usize destination = read_usize(function.blocks, target * size_of(usize));
            i64 delta = cast(i64, destination) - cast(i64, offset + 4);
            u32 encoded = 0;
            if delta < 0 { encoded = cast(u32, cast(u64, 4294967296) - cast(u64, 0 - delta)); }
            else { encoded = cast(u32, delta); }
            x64_patch_u32(function.code, offset, encoded);
        }
        index = index + 1;
    }
    if function.code.ok && !native_branch_layout(context, function) { function.code.ok = false; }
    X64UnwindBuilder unwind = x64_unwind_create(2);
    x64_unwind_add_allocation(unwind, allocation_prolog, frame);
    if function.based_frame { x64_unwind_add_saved_integer(unwind, saved_base_prolog, 5, function.saved_base_offset); }
    unwind.prolog_size = prolog;
    DBuffer encoded_unwind = x64_unwind_encode(unwind); x64_unwind_destroy(unwind);
    usize unwind_size = 0; if encoded_unwind.ok { unwind_size = encoded_unwind.length; }
    if context.profile_type_queries_enabled && function.code.bytes.length >= 16384 && backend_memory_trace_enabled() {
        usize name_length = read_record_field(context.symbol_data, symbol, 3);
        DBuffer profile = d_buffer_create(name_length + 160);
        d_put(profile, "OPENC-NATIVE-SIZE code="); d_put_usize(profile, function.code.bytes.length);
        d_put(profile, " constants="); d_put_usize(profile, function.constants.length);
        d_put(profile, " instructions="); d_put_usize(profile, context.instructions.length);
        d_put(profile, " function="); d_put(profile, project_slice(context.source,
            read_record_field(context.symbol_data, symbol, 2), name_length)); d_put_byte(profile, 10);
        if profile.ok { io.error(d_buffer_text(profile)); }
        d_buffer_destroy(profile);
    }
    // This compact native stream serializes relocation offset and symbol,
    // not kind or width. Reject an unsupported kind before it can be patched
    // as a relative32 and turn a function pointer into an invalid address.
    index = 0;
    while index < function.code.relocations.length {
        if read_record_field(function.code.relocation_data, index, 1) !=
                x64_relocation_relative32() ||
            read_record_field(function.code.relocation_data, index, 4) != 4 {
            function.code.ok = false;
        }
        index = index + 1;
    }
    if function.code.ok && unwind_size != 0 && function.constants.ok {
        usize serialized_bytes = 24 + function.code.bytes.length + unwind_size + function.code.relocations.length * 8 + function.constants.length;
        if !native_stream_reserve(output, serialized_bytes, timings.native_stream_limit) {
            io.error("error[OPENC-NATIVE-BUDGET]: object stream exceeds its existing project capacity\n");
        }
        pe32_put_u32(output, symbol);
        usize entry = 0; if c_function_is_entry(context, symbol, entry_module) { entry = 1; }
        pe32_put_u32(output, entry);
        pe32_put_u32(output, function.code.bytes.length);
        pe32_put_u32(output, unwind_size);
        pe32_put_u32(output, function.code.relocations.length);
        pe32_put_u32(output, function.constants.length);
        x64_copy_bytes(output, function.code.bytes);
        d_put_raw(output, encoded_unwind.data, encoded_unwind.length);
        index = 0;
        while index < function.code.relocations.length {
            pe32_put_u32(output, read_record_field(function.code.relocation_data, index, 0));
            pe32_put_u32(output, read_record_field(function.code.relocation_data, index, 2));
            index = index + 1;
        }
        x64_copy_bytes(output, function.constants);
    } else {
        io.error("error[OPENC-NATIVE-UNSUPPORTED]: function ");
        io.error(project_slice(context.source,
            read_record_field(context.symbol_data, symbol, 2),
            read_record_field(context.symbol_data, symbol, 3)));
        io.error(" requires native lowering not yet implemented");
        if failed_instruction < context.instructions.length {
            io.error(" at IR instruction "); io.print(failed_instruction);
            io.error(" opcode "); io.print(read_record_field(
                context.instruction_data, failed_instruction, 2));
        }
        io.error(" code-bytes "); io.print(function.code.bytes.length);
        io.error("/"); io.print(function.code.bytes.capacity);
        io.error(" relocations "); io.print(function.code.relocations.length);
        io.error("/"); io.print(function.code.relocations.capacity);
        io.error(" constants "); io.print(function.constants.length);
        io.error("/"); io.print(function.constants.capacity);
        io.error("\n");
        output.ok = false;
    }
    d_buffer_destroy(encoded_unwind);
    timings.native_code_reserved_bytes =
        timings.native_code_reserved_bytes + function.code.bytes.capacity;
    timings.native_code_used_bytes =
        timings.native_code_used_bytes + function.code.bytes.length;
    timings.native_relocation_reserved_records =
        timings.native_relocation_reserved_records +
        function.code.relocations.capacity;
    timings.native_relocation_used_records =
        timings.native_relocation_used_records + function.code.relocations.length;
    timings.native_constant_reserved_bytes =
        timings.native_constant_reserved_bytes + constant_capacity;
    timings.native_constant_used_bytes =
        timings.native_constant_used_bytes + function.constants.length;
    memory.free(order); memory.free(references);
    memory.free(function.branch_patches); memory.free(function.blocks);
    memory.free(function.short_patches);
    memory.free(value_types); x64_code_destroy(function.code);
    memory.free(function.value_origins);
    memory.free(function.constant_flags);
    memory.free(function.constant_values);
    memory.free(function.address_values);
    memory.free(value_slots);
    d_buffer_destroy(function.constants);
    memory.free(function.literal_pool);
}

unsafe bool native_decode_text(ref DBuffer output, text literal) {
    if literal.length < 2 || byte_at_or_zero(literal, 0) != 34 ||
        byte_at_or_zero(literal, literal.length - 1) != 34 { return false; }
    usize index = 1;
    while index + 1 < literal.length {
        u8 octet = byte_at_or_zero(literal, index); index = index + 1;
        if octet != 92 { d_put_byte(output, octet); continue; }
        octet = byte_at_or_zero(literal, index); index = index + 1;
        if octet == 117 {
            if byte_at_or_zero(literal, index) != 123 { return false; }
            index = index + 1;
            usize scalar = 0; usize digits = 0;
            while index + 1 < literal.length && byte_at_or_zero(literal, index) != 125 {
                usize digit = lsp_hex_value(byte_at_or_zero(literal, index));
                if digit >= 16 || digits >= 6 { return false; }
                scalar = scalar * 16 + digit; digits = digits + 1; index = index + 1;
            }
            if digits == 0 || byte_at_or_zero(literal, index) != 125 ||
                (scalar >= 55296 && scalar <= 57343) { return false; }
            if !lsp_put_utf8(output, scalar) { return false; }
            index = index + 1;
        } else {
            if octet == 110 { octet = 10; }
            else if octet == 114 { octet = 13; }
            else if octet == 116 { octet = 9; }
            else if octet == 48 { octet = 0; }
            else if octet != 34 && octet != 92 { return false; }
            d_put_byte(output, octet);
        }
    }
    return output.ok;
}
