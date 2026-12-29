import system.memory;
import system.text;

unsafe void native_constructor_store(ref NativeFunction function, usize width, usize offset) {
    if width == 8 { x64_mov_memory_r64(function.code, 4, offset, 0); return; }
    if width != 1 && width != 2 && width != 4 { function.code.ok = false; return; }
    if width == 2 { x64_emit_u8(function.code, 102); } x64_emit_rex(function.code, false, 0, 0, 4);
    usize opcode = 137; if width == 1 { opcode = 136; } x64_emit_u8(function.code, opcode); x64_emit_memory_modrm(function.code, 0, 4, offset);
}

unsafe bool native_constructor_copy_stack(ref IrContext context, ref NativeFunction function, usize value, usize width, usize offset) {
    if width != 1 && width != 2 && width != 4 && width != 8 { return false; }
    usize type_id = native_value_read(function, function.value_types, value);
    if c_type_is_pointer_like(context, type_id) || native_value_read(function, function.address_values, value) != 0 { return false; }
    usize source = native_slot(function, value);
    if width == 8 { x64_mov_r64_memory(function.code, 0, 4, source); }
    else {
        x64_emit_rex(function.code, false, 0, 0, 4);
        if width == 4 { x64_emit_u8(function.code, 139); }
        else { x64_emit_u8(function.code, 15); usize opcode = 182; if width == 2 { opcode = 183; } x64_emit_u8(function.code, opcode); }
        x64_emit_memory_modrm(function.code, 0, 4, source);
    }
    native_constructor_store(function, width, offset); return true;
}

unsafe bool native_constructor_zero(ref IrContext context, ref NativeFunction function, usize instruction, usize opcode, usize result, usize type_id, NativeLayout layout) {
    if layout.size == 0 || layout.size > 65536 { native_zero_slot(function, result, layout.size); return function.code.ok; }
    usize chunks = (layout.size + 7) / 8; ptr byte coverage = memory.alloc(chunks);
    if coverage == null { function.code.ok = false; return false; } scope memory.free(coverage);
    usize cleared = 0; while cleared < chunks { *(coverage + cleared) = cast(byte, 0); cleared = cleared + 1; }
    usize argument = 0;
    while argument < d_operand_count(context, instruction) {
        usize offset = 0;
        if opcode == ir_op_array_create() {
            NativeLayout element = native_layout(context, native_representation_type(context, read_record_field(context.type_data, type_id, 1)), 0);
            if !element.valid || element.size == 0 { function.code.ok = false; return false; } offset = argument * element.size;
        } else {
            DBuffer name = d_buffer_create(256); d_put_operand_immediate(context, name, instruction, argument);
            offset = native_field_offset(context, type_id, d_buffer_text(name)); bool named = name.ok; d_buffer_destroy(name);
            if !named || offset == cast(usize, 4294967295) { function.code.ok = false; return false; }
        }
        usize value = d_operand_value(context, instruction, argument); usize member_type = native_value_read(function, function.value_types, value);
        if c_type_is_reference(context, member_type) {
            usize referent = native_representation_type(context, read_record_field(context.type_data, member_type, 1));
            if !native_scalar_type(context, referent) && !semantic_type_resource(context.type_data, referent) { member_type = referent; }
        }
        NativeLayout member = native_layout(context, member_type, 0);
        if !member.valid || offset > layout.size || member.size > layout.size - offset { function.code.ok = false; return false; }
        usize position = offset; usize end = offset + member.size;
        while position < end {
            usize chunk = position / 8; usize bits = cast(usize, cast(u8, *(coverage + chunk))) | (cast(usize, 1) << (position & 7));
            *(coverage + chunk) = cast_unchecked(byte, cast(u8, bits)); position = position + 1;
        }
        argument = argument + 1;
    }
    usize missing = 0; usize cursor = 0;
    while cursor < chunks { if cast(u8, *(coverage + cursor)) != 255 { missing = missing + 1; } cursor = cursor + 1; }
    if missing == 0 { return true; }
    if chunks > 8 && missing >= 4 { native_zero_slot(function, result, layout.size); return function.code.ok; }
    x64_zero_r64(function.code, 0); cursor = 0;
    while cursor < chunks {
        if cast(u8, *(coverage + cursor)) != 255 { x64_mov_memory_r64(function.code, 4, native_slot(function, result) + cursor * 8, 0); }
        cursor = cursor + 1;
    }
    return function.code.ok;
}
