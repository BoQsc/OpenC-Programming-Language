import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void native_check_result(
    ref IrContext context, ref NativeFunction function, usize type_id
) {
    usize kind = read_record_field(context.type_data, type_id, 0);
    usize bits = read_record_field(context.type_data, type_id, 3);
    if kind == 6 { bits = 8; }
    if bits == 0 || bits >= 64 { return; }
    if kind == 2 {
        u64 limit = (cast(u64, 1) << (bits - 1)) - cast(u64, 1);
        x64_mov_r64_imm64(function.code, 10, limit);
        x64_cmp_r64_r64(function.code, 0, 10);
        native_require(function.code, 14);
        x64_mov_r64_imm64(function.code, 10, ~limit);
        x64_cmp_r64_r64(function.code, 0, 10);
        native_require(function.code, 13);
    } else if kind == 3 || kind == 6 {
        x64_mov_r64_imm64(function.code, 10,
            (cast(u64, 1) << bits) - cast(u64, 1));
        x64_cmp_r64_r64(function.code, 0, 10);
        native_require(function.code, 6);
    }
}

unsafe void native_branch(
    ref NativeFunction function, usize target, usize condition
) {
    if condition == 16 { x64_emit_u8(function.code, 233); }
    else { x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 128 + condition); }
    usize patch = function.code.bytes.length;
    x64_emit_u32(function.code, 0);
    write_record_field(function.branch_patches, function.branch_count, 0, patch);
    write_record_field(function.branch_patches, function.branch_count, 1, target);
    function.branch_count = function.branch_count + 1;
}

unsafe usize native_scope_ordinal(ref IrContext context, usize instruction) {
    usize ordinal = 0; usize index = 0;
    while index < instruction {
        if read_record_field(context.instruction_data, index, 2) == ir_op_scope_register() &&
            read_record_field(context.instruction_detail, index, 0) != 8 {
            ordinal = ordinal + 1;
        }
        index = index + 1;
    }
    return ordinal;
}

unsafe void native_scope_call(ref IrContext context, ref NativeFunction function,
    usize instruction) {
    if d_instruction_text_is(context, instruction, "destroy") { return; }
    usize kind = read_record_field(context.instruction_detail, instruction, 0);
    usize target = read_record_field(context.instruction_detail, instruction, 1);
    usize count = d_operand_count(context, instruction);
    if kind == 7 && c_builtin_is(context, instruction,
        "memory.free", "system.memory.free") {
        native_load(function, d_operand_value(context, instruction, 0), 8);
        native_heap_free_r8(function); return;
    }
    if kind != 3 || target >= context.symbols.length || count > 30 {
        function.code.ok = false; return;
    }
    usize argument = 0;
    while argument < count {
        usize value = d_operand_value(context, instruction, argument);
        usize type_id = native_value_read(function, function.value_types, value);
        usize parameter = c_call_parameter(context, instruction, argument);
        if parameter >= context.symbols.length { function.code.ok = false; return; }
        usize expected = read_record_field(context.symbol_data, parameter, 4);
        bool reference = c_type_is_reference(context, type_id);
        bool borrowed = c_type_is_reference(context, expected) ||
            read_record_field(context.detail_data, parameter, 3) == 1;
        bool owned_address = parameter < context.symbols.length &&
            d_parameter_owned(context, parameter) && !c_type_is_pointer_like(context,
                expected);
        if borrowed {
            // Borrow-mode IR carries the original lvalue address, including
            // address-of results whose type is a raw pointer to that lvalue.
            native_value_address(context, function, value, 0);
        } else if reference && !native_indirect_aggregate(context, expected) {
            native_value_address(context, function, value, 11);
            if native_scalar_type(context, expected) {
                native_indirect(context, function, expected, false);
            } else {
                NativeLayout layout = native_layout(context, expected, 0);
                native_small_aggregate_bits(context, function, layout.size);
            }
        } else if native_indirect_aggregate(context, type_id) || owned_address || reference {
            native_output_address(context, function, value, 0);
        }
        else { native_load(function, value, 0); }
        x64_mov_memory_r64(function.code, 4, argument * 8, 0);
        argument = argument + 1;
    }
    x64_mov_r64_memory(function.code, 1, 4, 0);
    x64_mov_r64_memory(function.code, 2, 4, 8);
    x64_mov_r64_memory(function.code, 8, 4, 16);
    x64_mov_r64_memory(function.code, 9, 4, 24);
    argument = 0;
    while argument < count && argument < 4 {
        usize parameter = c_call_parameter(context, instruction, argument);
        usize expected = read_record_field(context.symbol_data, parameter, 4);
        if native_float_type(context, expected) {
            x64_mov_r64_memory(function.code, 0, 4, argument * 8);
            x64_movq_xmm_r64(function.code, argument, 0);
        }
        argument = argument + 1;
    }
    x64_call_symbol(function.code, target, 0);
}

unsafe void native_scope_cleanup(ref IrContext context, ref NativeFunction function,
    usize before_instruction) {
    // The existing per-function IR pass counts scope.register instructions,
    // including actions with no captured operands. With none, this scan emits
    // no bytes; retain the caller-unwind pad and its relocation unchanged.
    if function.scope_count == 0 { return; }
    usize index = before_instruction;
    while index != 0 {
        index = index - 1;
        if read_record_field(context.instruction_data, index, 2) == ir_op_scope_register() &&
            read_record_field(context.instruction_detail, index, 0) != 8 {
            usize ordinal = native_scope_ordinal(context, index);
            x64_mov_r64_memory(function.code, 0, 4, 1024 + ordinal * 8);
            x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133);
            x64_emit_u8(function.code, 192); usize inactive = native_skip(function.code, 4);
            x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
            x64_mov_memory_r64(function.code, 4, 1024 + ordinal * 8, 0);
            native_scope_call(context, function, index);
            native_skip_end(function.code, inactive);
        }
    }
}

unsafe bool native_scope_transition(ref IrContext context, ref NativeFunction function, usize instruction) {
    if read_record_field(context.instruction_detail, instruction, 0) != 8 { return false; }
    usize block = read_record_field(context.instruction_detail, instruction, 1);
    if block >= context.syntax.length { function.code.ok = false; return true; }
    usize start = read_record_field(context.syntax_data, block, 1);
    usize length = read_record_field(context.syntax_data, block, 2);
    usize index = context.instructions.length;
    while index != 0 {
        index = index - 1;
        if read_record_field(context.instruction_data, index, 2) == ir_op_scope_register() &&
            read_record_field(context.instruction_detail, index, 0) != 8 {
            usize position = resolution_span_start(read_record_field(context.instruction_data, index, 4));
            if position >= start && position - start < length {
                usize ordinal = native_scope_ordinal(context, index);
                x64_mov_r64_memory(function.code, 0, 4, 1024 + ordinal * 8);
                x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133);
                x64_emit_u8(function.code, 192); usize inactive = native_skip(function.code, 4);
                x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
                x64_mov_memory_r64(function.code, 4, 1024 + ordinal * 8, 0);
                native_scope_call(context, function, index);
                native_skip_end(function.code, inactive);
            }
        }
    }
    return true;
}

unsafe void native_checked_require(
    ref IrContext context,
    ref NativeFunction function,
    usize instruction,
    usize condition
) {
    usize satisfied = native_skip(function.code, condition);
    native_scope_cleanup(context, function, instruction);
    x64_call_symbol(function.code, cast(usize, 4294967295), 0);
    native_skip_end(function.code, satisfied);
}

// One cold pad per frame serves all checked operations and caller unwinding.
// The shared dispatcher restores this frame's original RSP before entering.
unsafe void native_checked_cleanup_pad(
    ref IrContext context, ref NativeFunction function
) {
    usize landing = function.code.bytes.length;
    native_scope_cleanup(context, function, context.instructions.length);
    sh38_native_trace_cleanup(function);
    // Abandon this failed invocation and continue at its caller's cleanup
    // pad. No normal return, result store, or post-failure statement executes.
    x64_mov_r64_memory(function.code, 10, 4, function.frame_size);
    x64_add_rsp(function.code, function.frame_size + 8);
    x64_push_r64(function.code, 10);
    x64_jump_symbol(function.code, cast(usize, 4294967295), 0);
    // The image dispatcher locates this offset using the function's .pdata
    // range. It never interprets foreign code or changes nonvolatile registers.
    x64_emit_u64(function.code, cast(u64, 1329812814));
    x64_emit_u64(function.code, cast(u64, landing));
}

struct NativeInteger {
    u64 value;
    bool valid;
}

struct NativeFloat {
    u64 value;
    bool valid;
}
