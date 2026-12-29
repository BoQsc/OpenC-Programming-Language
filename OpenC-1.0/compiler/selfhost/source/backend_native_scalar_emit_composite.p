import system.io;
import system.memory;
import system.text;

bool native_template_literal_opcode(usize opcode) {
    return opcode == ir_op_const_text() || opcode == ir_op_const_integer() ||
        opcode == ir_op_const_bool() || opcode == ir_op_const_float();
}

unsafe bool native_try_literal_array(
    ref IrContext context, ref NativeFunction function,
    ptr byte order, usize ordered, ref usize consumed
) {
    usize first = read_usize(order, ordered * size_of(usize));
    if !native_template_literal_opcode(
        read_record_field(context.instruction_data, first, 2)) { return false; }
    usize block = read_record_field(context.instruction_data, first, 0);
    if ordered != 0 {
        usize previous = read_usize(order, (ordered - 1) * size_of(usize));
        if read_record_field(context.instruction_data, previous, 0) == block &&
            native_template_literal_opcode(read_record_field(
                context.instruction_data, previous, 2)) { return false; }
    }
    usize count = 0;
    while ordered + count < context.instructions.length {
        usize candidate = read_usize(order, (ordered + count) * size_of(usize));
        if read_record_field(context.instruction_data, candidate, 0) != block ||
            !native_template_literal_opcode(read_record_field(
                context.instruction_data, candidate, 2)) { break; }
        count = count + 1;
    }
    if count < 2 || ordered + count >= context.instructions.length { return false; }
    usize array = read_usize(order, (ordered + count) * size_of(usize));
    usize array_type = native_representation_type(context,
        read_record_field(context.instruction_data, array, 3));
    if read_record_field(context.instruction_data, array, 0) != block ||
        read_record_field(context.instruction_data, array, 2) != ir_op_array_create() ||
        read_record_field(context.type_data, array_type, 0) != 10 ||
        read_record_field(context.type_data, array_type, 2) != count ||
        d_operand_count(context, array) != count { return false; }
    usize element_type = native_representation_type(context,
        read_record_field(context.type_data, array_type, 1));
    usize element_kind = read_record_field(context.type_data, element_type, 0);
    NativeLayout element = native_layout(context, element_type, 0);
    bool text_elements = element_kind == 7;
    if !element.valid ||
        (!text_elements && (element_kind < 2 || element_kind > 6)) ||
        (text_elements && element.size != 16) ||
        (!text_elements && element.size != 1 && element.size != 2 &&
            element.size != 4 && element.size != 8) { return false; }
    usize index = 0;
    while index < count {
        usize literal = read_usize(order, (ordered + index) * size_of(usize));
        usize value = read_record_field(context.instruction_data, literal, 1);
        usize literal_type = native_representation_type(context,
            read_record_field(context.instruction_data, literal, 3));
        if literal_type != element_type ||
            d_operand_value(context, array, index) != value ||
            value < function.first_value || value >= context.next_value ||
            native_value_read(function, function.value_uses, value) != 1 {
            return false;
        }
        index = index + 1;
    }
    usize start = function.constants.length;
    usize size = count * element.size;
    index = 0;
    if text_elements {
        while index < size { d_put_byte(function.constants, 0); index = index + 1; }
    }
    index = 0;
    while index < count && function.constants.ok && function.code.ok {
        usize literal = read_usize(order, (ordered + index) * size_of(usize));
        usize opcode = read_record_field(context.instruction_data, literal, 2);
        usize literal_capacity = read_record_field(context.instruction_detail, literal, 2) + 128;
        DBuffer spelling = d_buffer_create(literal_capacity);
        if text_elements || opcode != ir_op_const_integer() ||
            read_record_field(context.instruction_detail, literal, 0) != 4 {
            d_put_instruction_text(context, spelling, literal);
        }
        if text_elements {
            usize string_start = function.constants.length;
            if !spelling.ok || !native_decode_text(function.constants, d_buffer_text(spelling)) {
                function.code.ok = false;
            }
            usize length = function.constants.length - string_start;
            d_put_byte(function.constants, 0);
            if function.constants.ok {
                write_usize(function.constants.data, start + index * 16, string_start - start);
                write_usize(function.constants.data, start + index * 16 + 8, length);
            }
        } else {
            u64 bits = cast(u64, 0);
            if opcode == ir_op_const_integer() {
                if read_record_field(context.instruction_detail, literal, 0) == 4 {
                    bits = cast(u64, read_record_field(context.instruction_detail, literal, 1));
                } else {
                    NativeInteger parsed = native_integer_bits(d_buffer_text(spelling));
                    if !parsed.valid { function.code.ok = false; }
                    bits = parsed.value;
                }
            } else if opcode == ir_op_const_bool() {
                if d_buffer_text(spelling) == "true" { bits = cast(u64, 1); }
            } else if opcode == ir_op_const_float() {
                NativeFloat parsed = native_float_bits(d_buffer_text(spelling),
                    read_record_field(context.type_data, element_type, 3));
                if !parsed.valid { function.code.ok = false; }
                bits = parsed.value;
            } else { function.code.ok = false; }
            usize octet = 0;
            while octet < element.size {
                d_put_byte(function.constants, cast(u8, (bits >> (octet * 8)) & cast(u64, 255)));
                octet = octet + 1;
            }
        }
        d_buffer_destroy(spelling);
        index = index + 1;
    }
    consumed = count + 1;
    if !function.constants.ok || !function.code.ok { function.code.ok = false; return true; }
    usize result = read_record_field(context.instruction_data, array, 1);
    native_address(function, result, 10);
    x64_emit_u8(function.code, 76); x64_emit_u8(function.code, 141);
    x64_emit_u8(function.code, 29);
    usize patch = function.code.bytes.length;
    x64_emit_u32(function.code, 0);
    x64_add_relocation(function.code, patch, x64_relocation_relative32(),
        cast(usize, 2147483648) + start, 0, 4);
    if !text_elements { native_copy_value(function, size); return true; }
    x64_mov_r64_r64(function.code, 8, 11);
    x64_mov_r64_imm64(function.code, 9, cast(u64, count));
    usize loop_start = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 0, 11, 0);
    x64_add_r64_r64(function.code, 0, 8);
    x64_mov_memory_r64(function.code, 10, 0, 0);
    x64_mov_r64_memory(function.code, 0, 11, 8);
    x64_mov_memory_r64(function.code, 10, 8, 0);
    x64_add_r64_imm8(function.code, 11, 16);
    x64_add_r64_imm8(function.code, 10, 16);
    x64_alu_r64_imm8(function.code, 5, 9, 1);
    x64_emit_u8(function.code, 117);
    x64_emit_u8(function.code, 256 - (function.code.bytes.length + 1 - loop_start));
    return true;
}

unsafe bool backend_native_scalar_emit_composite(
    ref IrContext context, ref NativeFunction function, usize instruction,
    usize opcode, usize result, usize type_id, NativeLayout result_layout
) {
    if opcode == ir_op_bounds() {
        usize base = d_operand_value(context, instruction, 0);
        usize base_type = native_value_read(function, function.value_types, base);
        native_sequence_length(context, function, base, base_type, 11);
        native_load(function, d_operand_value(context, instruction, 1), 0);
        x64_cmp_r64_r64(function.code, 0, 11);
        native_checked_require(context, function, instruction, 2);
        return true;
    }
    if opcode == ir_op_slice_create() {
        if d_operand_count(context, instruction) != 3 { function.code.ok = false; return true; }
        usize base = d_operand_value(context, instruction, 0);
        usize base_type = native_representation_type(context, native_value_read(function, function.value_types, base));
        if c_type_is_pointer_like(context, base_type) { base_type = native_representation_type(context, read_record_field(context.type_data, base_type, 1)); }
        usize base_kind = read_record_field(context.type_data, base_type, 0);
        if base_kind != 10 && base_kind != 11 { function.code.ok = false; return true; }
        if base_kind == 10 {
            usize origin = native_value_read(function, function.value_origins, base);
            if origin != 0 { base = origin; }
        }
        native_sequence_length(context, function, base, base_type, 11);
        native_load(function, d_operand_value(context, instruction, 1), 0);
        native_load(function, d_operand_value(context, instruction, 2), 10);
        x64_cmp_r64_r64(function.code, 10, 11); native_require(function.code, 6);
        x64_cmp_r64_r64(function.code, 0, 10); native_require(function.code, 6);
        x64_binary_r64_r64(function.code, 41, 10, 0);
        x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 10);
        NativeLayout element = native_layout(context, native_representation_type(context,
            read_record_field(context.type_data, base_type, 1)), 0);
        x64_mov_r64_imm64(function.code, 10, cast(u64, element.size));
        x64_emit_u8(function.code, 73); x64_emit_u8(function.code, 15);
        x64_emit_u8(function.code, 175); x64_emit_u8(function.code, 194);
        native_sequence_address(context, function, base, base_type, 11);
        x64_add_r64_r64(function.code, 0, 11); native_store(function, result, 0);
        return true;
    }
    if opcode == ir_op_address() {
        native_address(function, d_operand_value(context, instruction, 0), 0);
        native_store(function, result, 0); return true;
    }
    if opcode == ir_op_object_construct() {
        usize storage_value = d_operand_value(context, instruction, 0);
        usize value = d_operand_value(context, instruction, 1);
        usize value_type = native_value_read(function, function.value_types, value);
        NativeLayout layout = native_layout(context, value_type, 0);
        if !layout.valid { function.code.ok = false; return true; }
        native_address(function, storage_value, 10); native_store(function, result, 10);
        native_address(function, value, 11); native_copy_value(function, layout.size);
        return true;
    }
    if opcode == ir_op_object_destroy() { return true; }
    if opcode == ir_op_optional_none() || opcode == ir_op_optional_some() {
        native_zero_slot(function, result, result_layout.size);
        if opcode == ir_op_optional_some() {
            x64_mov_r64_imm64(function.code, 0, cast(u64, 1)); native_store(function, result, 0);
            usize value = d_operand_value(context, instruction, 0);
            NativeLayout element = native_layout(context, native_representation_type(context,
                read_record_field(context.type_data, type_id, 1)), 0);
            native_address(function, result, 10);
            x64_add_r64_imm8(function.code, 10, x64_align_up(1, element.alignment));
            native_address(function, value, 11); native_copy_value(function, element.size);
        }
        return true;
    }
    if opcode == ir_op_aggregate_create() || opcode == ir_op_status_create() || opcode == ir_op_array_create() {
        // Never turn a malformed array operand range into writes beyond its
        // stack slot. Core fixed arrays require exactly the declared length.
        if opcode == ir_op_array_create() &&
            (read_record_field(context.type_data, type_id, 0) != 10 ||
             d_operand_count(context, instruction) !=
                read_record_field(context.type_data, type_id, 2)) {
            function.code.ok = false; return true;
        }
        if !native_constructor_zero(context, function, instruction, opcode, result, type_id, result_layout) { return true; }
        usize offset = 0;
        usize argument = 0;
        while argument < d_operand_count(context, instruction) {
            DBuffer name = d_buffer_create(256);
            d_put_operand_immediate(context, name, instruction, argument);
            if opcode == ir_op_array_create() {
                NativeLayout element = native_layout(context, native_representation_type(context,
                    read_record_field(context.type_data, type_id, 1)), 0);
                offset = argument * element.size;
            } else { offset = native_field_offset(context, type_id, d_buffer_text(name)); }
            d_buffer_destroy(name);
            if offset == cast(usize, 4294967295) { function.code.ok = false; return true; }
            usize value = d_operand_value(context, instruction, argument);
            usize member_type = native_value_read(function, function.value_types, value);
            if c_type_is_reference(context, member_type) {
                usize referent_type = native_representation_type(context,
                    read_record_field(context.type_data, member_type, 1));
                if !native_scalar_type(context, referent_type) &&
                    !semantic_type_resource(context.type_data, referent_type) { member_type = referent_type; }
            }
            if opcode == ir_op_array_create() {
                NativeLayout member = native_layout(context, member_type, 0);
                NativeLayout element = native_layout(context, native_representation_type(context,
                    read_record_field(context.type_data, type_id, 1)), 0);
                if !member.valid || !element.valid || element.size == 0 ||
                    member.size > element.size || offset > result_layout.size ||
                    member.size > result_layout.size - offset {
                    function.code.ok = false; return true;
                }
            }
            if native_scalar_type(context, member_type) {
                native_load(function, value, 0);
                native_constructor_store(function, native_scalar_width(context, member_type), native_slot(function, result) + offset);
            } else {
                NativeLayout member = native_layout(context, member_type, 0);
                if !member.valid { function.code.ok = false; return true; }
                if !native_constructor_copy_stack(context, function, value, member.size, native_slot(function, result) + offset) {
                    native_stack_address(function, native_slot(function, result) + offset, 10);
                    native_value_address(context, function, value, 11);
                    native_copy_value(function, member.size);
                }
            }
            argument = argument + 1;
        }
        return true;
    }
    if opcode == ir_op_aggregate_field() {
        usize base = d_operand_value(context, instruction, 0);
        usize base_type = native_value_read(function, function.value_types, base);
        if c_type_is_pointer_like(context, base_type) {
            base_type = read_record_field(context.type_data, base_type, 1);
        }
        usize base_kind = read_record_field(context.type_data, base_type, 0);
        if (base_kind == 10 || base_kind == 11 || base_kind == 7) &&
            d_instruction_text_is(context, instruction, "length") {
            native_sequence_length(context, function, base, base_type, 0);
            native_store(function, result, 0); return true;
        }
        if base_kind == 10 || base_kind == 11 {
            native_sequence_address(context, function, base, base_type, 11);
            native_load(function, d_operand_value(context, instruction, 1), 0);
            NativeLayout element = native_layout(context, native_representation_type(context,
                read_record_field(context.type_data, base_type, 1)), 0);
            x64_mov_r64_imm64(function.code, 10, cast(u64, element.size));
            x64_emit_u8(function.code, 73); x64_emit_u8(function.code, 15);
            x64_emit_u8(function.code, 175); x64_emit_u8(function.code, 194);
            x64_add_r64_r64(function.code, 11, 0);
            if d_instruction_address_field(context, instruction) {
                native_store(function, result, 11);
                native_value_write(function, function.address_values, result, 1);
            }
            else if native_scalar_type(context, type_id) {
                native_indirect(context, function, type_id, false); native_store(function, result, 0);
            } else {
                native_address(function, result, 10); native_copy_value(function, result_layout.size);
            }
            return true;
        }
        DBuffer name = d_buffer_create(256);
        if read_record_field(context.instruction_detail, instruction, 0) == 5 {
            d_put_slice(name, context.source,
                read_record_field(context.instruction_detail, instruction, 1),
                read_record_field(context.instruction_detail, instruction, 2));
        } else { d_put_instruction_text(context, name, instruction); }
        usize offset = native_field_offset(context, base_type, d_buffer_text(name));
        if base_kind == 14 && d_buffer_text(name) != "present" {
            native_value_address(context, function, base, 11);
            x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 128);
            x64_emit_u8(function.code, 59); x64_emit_u8(function.code, 0);
            native_require(function.code, 5);
        }
        d_buffer_destroy(name);
        if offset == cast(usize, 4294967295) { function.code.ok = false; return true; }
        if !c_type_is_pointer_like(context, native_value_read(function, function.value_types, base)) && native_value_read(function, function.address_values, base) == 0 && !d_instruction_address_field(context, instruction) {
            if base_kind == 8 && d_instruction_text_is(context, instruction, "ok") {
                x64_emit_rex(function.code, false, 0, 0, 4); x64_emit_u8(function.code, 139);
                x64_emit_memory_modrm(function.code, 0, 4, native_slot(function, base) + offset);
                x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); native_condition(function.code, 4);
                native_store(function, result, 0); return true;
            }
            if native_scalar_type(context, type_id) {
                native_scalar_memory(context, function, type_id, false, 4, native_slot(function, base) + offset);
                native_store(function, result, 0); return true;
            }
        }
        native_value_address(context, function, base, 11);
        if native_scalar_type(context, type_id) && !d_instruction_address_field(context, instruction) && !(base_kind == 8 && d_instruction_text_is(context, instruction, "ok")) {
            native_scalar_memory(context, function, type_id, false, 11, offset);
            native_store(function, result, 0); return true;
        }
        if offset != 0 {
            x64_emit_rex(function.code, true, 11, 0, 11); x64_emit_u8(function.code, 141);
            x64_emit_memory_modrm(function.code, 11, 11, offset);
        }
        if read_record_field(context.type_data, base_type, 0) == 8 &&
            d_instruction_text_is(context, instruction, "ok") {
            // status.code is an i32, not the bool result type.
            x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 139);
            x64_emit_u8(function.code, 3);
            x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
            native_condition(function.code, 4);
            native_store(function, result, 0);
        } else if d_instruction_address_field(context, instruction) {
            native_store(function, result, 11);
            native_value_write(function, function.address_values, result, 1);
        } else if native_scalar_type(context, type_id) {
            native_indirect(context, function, type_id, false);
            native_store(function, result, 0);
        } else {
            native_address(function, result, 10);
            native_copy_value(function, result_layout.size);
        }
        return true;
    }
    return false;
}
