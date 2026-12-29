import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe ptr byte native_literal_pool_create() {
    ptr byte entries = memory.alloc(3072); if entries == null { return null; }
    usize cursor = 0; while cursor < 3072 { write_usize(entries, cursor, 0); cursor = cursor + 8; }
    return entries;
}

unsafe bool native_emit_literal_address(ref IrContext context, ref NativeFunction function, usize instruction, ref usize length) {
    usize literal_length = read_record_field(context.instruction_detail, instruction, 2);
    DBuffer literal = d_buffer_create(literal_length + 16);
    d_put_instruction_text(context, literal, instruction);
    usize start = function.constants.length;
    bool decoded = literal.ok && native_decode_text(function.constants, d_buffer_text(literal));
    d_buffer_destroy(literal);
    if !decoded { function.code.ok = false; return false; }
    length = function.constants.length - start;
    d_put_byte(function.constants, 0);
    start = native_literal_intern(function.constants, function.literal_pool, start, length);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 141); x64_emit_u8(function.code, 5);
    usize patch = function.code.bytes.length;
    x64_emit_u32(function.code, 0);
    x64_add_relocation(function.code, patch, x64_relocation_relative32(), cast(usize, 2147483648) + start, 0, 4);
    return function.constants.ok && function.code.ok;
}

unsafe bool native_try_literal_return(ref IrContext context, ref NativeFunction function, ptr byte order, usize index, ptr byte references) {
    if function.scope_count != 0 || !function.indirect_return || index + 1 >= context.instructions.length { return false; }
    usize literal = read_usize(order, index * size_of(usize));
    usize returned = read_usize(order, (index + 1) * size_of(usize));
    if read_record_field(context.instruction_data, literal, 2) != ir_op_const_text() ||
        read_record_field(context.instruction_data, returned, 2) != ir_op_return() ||
        read_record_field(context.instruction_data, literal, 0) != read_record_field(context.instruction_data, returned, 0) ||
        d_operand_count(context, returned) != 1 { return false; }
    usize value = read_record_field(context.instruction_data, literal, 1);
    if value < function.first_value || value >= context.next_value || d_operand_value(context, returned, 0) != value ||
        read_usize(references, (value - function.first_value) * size_of(usize)) != 1 { return false; }
    usize declared = native_representation_type(context, read_record_field(context.symbol_data, context.function_symbol, 4));
    usize type_id = native_representation_type(context, read_record_field(context.instruction_data, literal, 3));
    if type_id >= context.types.length || declared != type_id || read_record_field(context.type_data, type_id, 0) != 7 { return false; }
    usize length = 0;
    if !native_emit_literal_address(context, function, literal, length) { function.code.ok = false; return true; }
    x64_mov_r64_memory(function.code, 10, 4, 240);
    x64_mov_memory_r64(function.code, 10, 0, 0); x64_mov_r64_imm64(function.code, 0, cast(u64, length));
    x64_mov_memory_r64(function.code, 10, 8, 0); x64_mov_r64_r64(function.code, 0, 10);
    if function.based_frame { x64_mov_r64_memory(function.code, 5, 4, function.saved_base_offset); }
    x64_add_rsp(function.code, function.frame_size); x64_ret(function.code); return true;
}

unsafe bool native_try_literal_leaf(ref IrContext context, ref DBuffer output, ref BuildTimings timings,
    usize symbol, usize entry_module, bool script_trace) {
    if script_trace || context.instructions.length != 2 || context.blocks.length != 1 ||
        !native_literal_leaf_parameters(context, symbol) || c_function_is_entry(context, symbol, entry_module) ||
        read_record_field(context.instruction_data, 1, 2) != ir_op_return() || d_operand_count(context, 1) != 1 ||
        d_operand_value(context, 1, 0) != read_record_field(context.instruction_data, 0, 1) { return false; }
    usize declared = native_representation_type(context, read_record_field(context.symbol_data, symbol, 4));
    usize literal_type = native_representation_type(context, read_record_field(context.instruction_data, 0, 3));
    if declared >= context.types.length || declared != literal_type { return false; }
    usize kind = read_record_field(context.type_data, declared, 0);
    usize opcode = read_record_field(context.instruction_data, 0, 2);
    bool text_value = kind == 7 && opcode == ir_op_const_text();
    usize width = read_record_field(context.type_data, declared, 3);
    bool integer_value = kind >= 2 && kind <= 6 && (opcode == ir_op_const_integer() || opcode == ir_op_const_bool()) &&
        (width == 0 || width == 8 || width == 16 || width == 32 || width == 64);
    if !text_value && !integer_value { return false; }
    usize capacity = 128;
    if text_value { capacity = read_record_field(context.instruction_detail, 0, 2) + 16; }
    DBuffer spelling = d_buffer_create(capacity);
    usize constant_capacity = 1; if text_value { constant_capacity = capacity; }
    DBuffer constants = d_buffer_create(constant_capacity);
    bool valid = spelling.ok && constants.ok; u64 bits = cast(u64, 0);
    if valid && opcode == ir_op_const_integer() && read_record_field(context.instruction_detail, 0, 0) == 4 {
        bits = cast(u64, read_record_field(context.instruction_detail, 0, 1));
    } else if valid {
        d_put_instruction_text(context, spelling, 0); valid = spelling.ok;
        if text_value { valid = valid && native_decode_text(constants, d_buffer_text(spelling)); }
        else if opcode == ir_op_const_bool() {
            valid = valid && (d_buffer_text(spelling) == "true" || d_buffer_text(spelling) == "false");
            if d_buffer_text(spelling) == "true" { bits = cast(u64, 1); }
        } else { NativeInteger parsed = native_integer_bits(d_buffer_text(spelling)); valid = valid && parsed.valid; bits = parsed.value; }
    }
    d_buffer_destroy(spelling);
    if !valid { d_buffer_destroy(constants); return false; }
    X64Code code = x64_code_create(48, 1);
    if text_value {
        usize length = constants.length; d_put_byte(constants, 0);
        x64_emit_u8(code, 72); x64_emit_u8(code, 141); x64_emit_u8(code, 5); usize patch = code.bytes.length;
        x64_emit_u32(code, 0); x64_add_relocation(code, patch, x64_relocation_relative32(), cast(usize, 2147483648), 0, 4);
        x64_mov_memory_r64(code, 1, 0, 0); x64_mov_r64_imm64(code, 0, cast(u64, length));
        x64_mov_memory_r64(code, 1, 8, 0); x64_mov_r64_r64(code, 0, 1);
    } else if bits == cast(u64, 0) { x64_zero_r64(code, 0); }
    else { x64_mov_r64_imm64(code, 0, bits); }
    x64_ret(code);
    if !code.ok || !code.bytes.ok || !constants.ok {
        x64_code_destroy(code); d_buffer_destroy(constants); return false;
    }
    if !native_stream_reserve(output, 28 + code.bytes.length + code.relocations.length * 8 + constants.length, timings.native_stream_limit) {
        x64_code_destroy(code); d_buffer_destroy(constants); return true;
    }
    pe32_put_u32(output, symbol); pe32_put_u32(output, 0); pe32_put_u32(output, code.bytes.length);
    pe32_put_u32(output, 4); pe32_put_u32(output, code.relocations.length); pe32_put_u32(output, constants.length);
    x64_copy_bytes(output, code.bytes); pe32_put_u32(output, 1);
    if text_value {
        pe32_put_u32(output, read_record_field(code.relocation_data, 0, 0));
        pe32_put_u32(output, read_record_field(code.relocation_data, 0, 2));
    }
    x64_copy_bytes(output, constants);
    timings.native_code_reserved_bytes = timings.native_code_reserved_bytes + code.bytes.capacity;
    timings.native_code_used_bytes = timings.native_code_used_bytes + code.bytes.length;
    timings.native_relocation_reserved_records = timings.native_relocation_reserved_records + code.relocations.capacity;
    timings.native_relocation_used_records = timings.native_relocation_used_records + code.relocations.length;
    timings.native_constant_reserved_bytes = timings.native_constant_reserved_bytes + constants.capacity;
    timings.native_constant_used_bytes = timings.native_constant_used_bytes + constants.length;
    x64_code_destroy(code); d_buffer_destroy(constants); return true;
}

unsafe bool native_literal_leaf_parameters(ref IrContext context, usize symbol) {
    usize index = 0; usize count = ir_parameter_count(context, symbol);
    while index < count {
        usize parameter = ir_parameter_at(context, symbol, index); if parameter >= context.symbols.length { return false; }
        usize type_id = read_record_field(context.symbol_data, parameter, 4); if type_id >= context.types.length { return false; }
        usize kind = read_record_field(context.type_data, type_id, 0);
        if kind < 2 || kind > 6 || c_type_is_reference(context, type_id) || semantic_type_resource(context.type_data, type_id) { return false; }
        index = index + 1;
    }
    return true;
}

unsafe usize native_literal_intern(ref DBuffer constants, ptr byte entries, usize start, usize length) {
    if entries == null || !constants.ok || length > 4096 || start > constants.length || constants.length - start != length + 1 { return start; }
    usize hash = 2166136261; usize cursor = 0;
    while cursor < length { hash = ((hash ^ cast(usize, cast(u8, *(constants.data + start + cursor)))) * 16777619) & 4294967295; cursor = cursor + 1; }
    usize slot = hash & 127; usize probes = 0;
    while probes < 128 {
        usize offset = slot * 24; usize stored_length = read_usize(entries, offset);
        if stored_length == 0 {
            write_usize(entries, offset, length + 1); write_usize(entries, offset + 8, start); write_usize(entries, offset + 16, hash); return start;
        }
        usize previous = read_usize(entries, offset + 8);
        if stored_length == length + 1 && read_usize(entries, offset + 16) == hash && previous < start && length < start - previous {
            cursor = 0;
            while cursor <= length && *(constants.data + previous + cursor) == *(constants.data + start + cursor) { cursor = cursor + 1; }
            if cursor == length + 1 { constants.length = start; return previous; }
        }
        slot = (slot + 1) & 127; probes = probes + 1;
    }
    return start;
}

unsafe u64 native_f64_bits(f64 value) {
    ptr byte data = reinterpret(ptr byte, &value);
    u64 result = cast(u64, 0); usize index = 0;
    while index < 8 {
        result = result | (cast(u64, cast(u8, *(data + index))) << (index * 8));
        index = index + 1;
    }
    return result;
}

unsafe u64 native_f32_bits(f32 value) {
    ptr byte data = reinterpret(ptr byte, &value);
    u64 result = cast(u64, 0); usize index = 0;
    while index < 4 {
        result = result | (cast(u64, cast(u8, *(data + index))) << (index * 8));
        index = index + 1;
    }
    return result;
}

unsafe NativeFloat native_float_bits(text literal, usize bits) {
    usize index = 0; bool negative = false;
    if byte_at_or_zero(literal, 0) == 45 { negative = true; index = 1; }
    f64 value = 0.0; f64 divisor = 1.0; bool fraction = false;
    usize digits = 0; i32 exponent = 0; bool exponent_negative = false;
    while index < literal.length {
        u8 octet = byte_at_or_zero(literal, index);
        if octet == 95 { index = index + 1; continue; }
        if octet == 46 && !fraction { fraction = true; index = index + 1; continue; }
        if octet == 101 || octet == 69 { index = index + 1; break; }
        if octet < 48 || octet > 57 {
            return NativeFloat{ value = cast(u64, 0), valid = false };
        }
        value = value * 10.0 + cast(f64, octet - 48);
        if fraction { divisor = divisor * 10.0; }
        digits = digits + 1; index = index + 1;
    }
    if index < literal.length && (byte_at_or_zero(literal, index) == 43 ||
        byte_at_or_zero(literal, index) == 45) {
        exponent_negative = byte_at_or_zero(literal, index) == 45; index = index + 1;
    }
    usize exponent_digits = 0;
    while index < literal.length {
        u8 octet = byte_at_or_zero(literal, index); index = index + 1;
        if octet == 95 { continue; }
        if octet < 48 || octet > 57 || exponent > 1000 {
            return NativeFloat{ value = cast(u64, 0), valid = false };
        }
        exponent = exponent * 10 + cast(i32, octet - 48); exponent_digits = exponent_digits + 1;
    }
    if exponent_negative { exponent = -exponent; }
    value = value / divisor;
    while exponent > 0 { value = value * 10.0; exponent = exponent - 1; }
    while exponent < 0 { value = value / 10.0; exponent = exponent + 1; }
    if negative { value = -value; }
    if digits == 0 || (exponent_digits == 0 &&
        (byte_at_or_zero(literal, literal.length - 1) == 101 ||
         byte_at_or_zero(literal, literal.length - 1) == 69)) {
        return NativeFloat{ value = cast(u64, 0), valid = false };
    }
    if bits == 32 {
        f32 narrowed = cast(f32, value);
        return NativeFloat{ value = native_f32_bits(narrowed), valid = true };
    }
    if bits == 64 { return NativeFloat{ value = native_f64_bits(value), valid = true }; }
    return NativeFloat{ value = cast(u64, 0), valid = false };
}

NativeInteger native_integer_bits(text literal) {
    usize index = 0;
    bool negative = false;
    if byte_at_or_zero(literal, 0) == 45 { negative = true; index = 1; }
    u64 radix = cast(u64, 10);
    if byte_at_or_zero(literal, index) == 48 {
        u8 marker = byte_at_or_zero(literal, index + 1);
        if marker == 120 || marker == 88 { radix = cast(u64, 16); index = index + 2; }
        else if marker == 98 || marker == 66 { radix = cast(u64, 2); index = index + 2; }
    }
    usize digits = 0;
    u64 value = cast(u64, 0);
    u64 maximum = ~cast(u64, 0);
    while index < literal.length {
        u8 octet = byte_at_or_zero(literal, index);
        index = index + 1;
        if octet == 95 { continue; }
        u64 digit = cast(u64, 16);
        if octet >= 48 && octet <= 57 { digit = cast(u64, octet - 48); }
        else if octet >= 65 && octet <= 70 { digit = cast(u64, octet - 65 + 10); }
        else if octet >= 97 && octet <= 102 { digit = cast(u64, octet - 97 + 10); }
        if digit >= radix || value > (maximum - digit) / radix {
            return NativeInteger{ value = cast(u64, 0), valid = false };
        }
        value = value * radix + digit;
        digits = digits + 1;
    }
    if negative {
        if value > (cast(u64, 1) << cast(usize, 63)) {
            return NativeInteger{ value = cast(u64, 0), valid = false };
        }
        if value != cast(u64, 0) { value = (~value) + cast(u64, 1); }
    }
    return NativeInteger{ value = value, valid = digits != 0 };
}
