import system.io;
import system.memory;
import system.text;

// A preserved const spelling stores its underlying type in field 1; field 3
// is no longer the scalar width. Const does not change the native representation.
unsafe usize native_representation_type(ref IrContext context, usize type_id) {
    usize depth = 0;
    while type_id < context.types.length &&
        (read_record_field(context.type_data, type_id, 4) / 8) % 2 == 1 && depth < 32 {
        type_id = read_record_field(context.type_data, type_id, 1);
        depth = depth + 1;
    }
    return type_id;
}

// Small plain aggregates use an integer ABI register, but the referent can be
// just one or two bytes wide. Do not read a whole word past its actual extent.
unsafe void native_small_aggregate_bits(ref IrContext context,
    ref NativeFunction function, usize size) {
    usize type_id = semantic_builtin_type("u64", 0, 3);
    if size == 1 { type_id = semantic_builtin_type("u8", 0, 2); }
    else if size == 2 { type_id = semantic_builtin_type("u16", 0, 3); }
    else if size == 4 { type_id = semantic_builtin_type("u32", 0, 3); }
    else if size != 8 { function.code.ok = false; return; }
    native_indirect(context, function, type_id, false);
}

// Contextual literals can already carry an optional type in shared Core IR.
// First emit their ordinary payload into the result slot, then shift it toward
// the end before writing the tag. Backward copying preserves text's two words.
unsafe void native_optional_pack_literal(ref IrContext context,
    ref NativeFunction function, usize result, usize payload_type) {
    NativeLayout payload = native_layout(context, payload_type, 0);
    usize offset = x64_align_up(1, payload.alignment);
    usize slot = native_slot(function, result);
    usize remaining = payload.size;
    while remaining >= 8 {
        remaining = remaining - 8;
        x64_mov_r64_memory(function.code, 0, 4, slot + remaining);
        x64_mov_memory_r64(function.code, 4, slot + offset + remaining, 0);
    }
    native_address(function, result, 11);
    while remaining != 0 {
        remaining = remaining - 1;
        x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 15);
        x64_emit_u8(function.code, 182);
        x64_emit_memory_modrm(function.code, 0, 11, remaining);
        x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 136);
        x64_emit_memory_modrm(function.code, 0, 11, offset + remaining);
    }
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    usize padding = 0;
    while padding < offset {
        x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 136);
        x64_emit_memory_modrm(function.code, 0, 11, padding);
        padding = padding + 1;
    }
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
    x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 136);
    x64_emit_memory_modrm(function.code, 0, 11, 0);
}

// The shared frontend also represents some implicit payload-to-optional
// conversions as a store. Materialize the tag and payload instead of copying
// a bare false/zero into the optional's presence byte.
unsafe void native_optional_store_payload(ref IrContext context,
    ref NativeFunction function, usize instruction, usize destination,
    usize source, usize optional_type) {
    usize payload_type = native_representation_type(context,
        read_record_field(context.type_data, optional_type, 1));
    NativeLayout payload = native_layout(context, payload_type, 0);
    NativeLayout layout = native_layout(context, optional_type, 0);
    if !payload.valid || !layout.valid { function.code.ok = false; return; }
    if d_operand_immediate_is(context, instruction, 0, "deref") {
        native_load(function, destination, 10);
    } else { native_value_address(context, function, destination, 10); }
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    usize offset = 0;
    while offset + 8 <= layout.size {
        x64_mov_memory_r64(function.code, 10, offset, 0);
        offset = offset + 8;
    }
    while offset < layout.size {
        x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 136);
        x64_emit_memory_modrm(function.code, 0, 10, offset);
        offset = offset + 1;
    }
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
    x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 136);
    x64_emit_memory_modrm(function.code, 0, 10, 0);
    x64_add_r64_imm8(function.code, 10, x64_align_up(1, payload.alignment));
    if native_scalar_type(context, payload_type) {
        native_load(function, source, 0); x64_mov_r64_r64(function.code, 11, 10);
        native_indirect(context, function, payload_type, true);
    } else { native_value_address(context, function, source, 11); native_copy_value(function, payload.size); }
}

unsafe void native_scalar_instruction(
    ref IrContext context, ref NativeFunction function, usize instruction
) {
    usize opcode = read_record_field(context.instruction_data, instruction, 2);
    usize result = read_record_field(context.instruction_data, instruction, 1);
    usize type_id = native_representation_type(context,
        read_record_field(context.instruction_data, instruction, 3));
    if result != 0 {
        native_value_write(function, function.value_types, result, type_id);
    }
    NativeLayout result_layout = native_layout(context, type_id, 0);
    if result != 0 && !result_layout.valid {
        function.code.ok = false; return;
    }
    if result != 0 && read_record_field(context.type_data, type_id, 0) == 14 &&
        (opcode == ir_op_const_integer() || opcode == ir_op_const_bool() ||
         opcode == ir_op_const_float() || opcode == ir_op_const_text()) {
        usize payload_type = native_representation_type(context,
            read_record_field(context.type_data, type_id, 1));
        NativeLayout payload_layout = native_layout(context, payload_type, 0);
        if !payload_layout.valid { function.code.ok = false; return; }
        if backend_native_scalar_emit_basic(context, function, instruction,
            opcode, result, payload_type, payload_layout) {
            native_optional_pack_literal(context, function, result, payload_type);
        } else { function.code.ok = false; }
        return;
    }
    if opcode == ir_op_store() {
        usize destination = d_operand_value(context, instruction, 0);
        usize source = d_operand_value(context, instruction, 1);
        usize destination_type = native_representation_type(context,
            native_value_read(function, function.value_types, destination));
        if (c_type_is_reference(context, destination_type) &&
                !d_operand_immediate_is(context, instruction, 0, "bind")) ||
            (d_operand_immediate_is(context, instruction, 0, "deref") &&
                c_type_is_pointer_like(context, destination_type)) {
            destination_type = native_representation_type(context,
                read_record_field(context.type_data, destination_type, 1));
        }
        usize source_type = native_representation_type(context,
            native_value_read(function, function.value_types, source));
        if c_type_is_reference(context, source_type) {
            usize referent_type = native_representation_type(context,
                read_record_field(context.type_data, source_type, 1));
            if referent_type == destination_type && !native_scalar_type(context, destination_type) &&
                !semantic_type_resource(context.type_data, destination_type) {
                NativeLayout copy_layout = native_layout(context, destination_type, 0);
                if !copy_layout.valid { function.code.ok = false; return; }
                native_value_address(context, function, source, 11);
                if d_operand_immediate_is(context, instruction, 0, "deref") {
                    native_load(function, destination, 10);
                } else { native_value_address(context, function, destination, 10); }
                native_copy_value(function, copy_layout.size);
                return;
            }
        }
        if read_record_field(context.type_data, destination_type, 0) == 14 &&
            read_record_field(context.type_data, source_type, 0) != 14 {
            native_optional_store_payload(context, function, instruction,
                destination, source, destination_type);
            return;
        }
    }
    if backend_native_scalar_emit_basic(
        context, function, instruction, opcode, result, type_id, result_layout
    ) { return; }
    if backend_native_scalar_emit_composite(
        context, function, instruction, opcode, result, type_id, result_layout
    ) { return; }
    if backend_native_scalar_emit_operations(
        context, function, instruction, opcode, result, type_id, result_layout
    ) { return; }
    if backend_native_scalar_emit_call(
        context, function, instruction, opcode, result, type_id, result_layout
    ) { return; }
    function.code.ok = false;
}
