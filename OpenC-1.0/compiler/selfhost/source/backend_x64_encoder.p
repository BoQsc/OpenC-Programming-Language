import system.memory;
import system.text;

unsafe X64Code x64_code_create_bounded(
    usize byte_capacity, usize byte_limit,
    usize relocation_capacity, usize relocation_limit
) {
    PackedBuffer relocations = PackedBuffer{
        length = 0,
        capacity = relocation_capacity
    };
    return X64Code{
        bytes = d_buffer_create(byte_capacity),
        relocation_data = memory.alloc(
            relocation_capacity * record_stride()
        ),
        relocations = relocations,
        byte_limit = byte_limit,
        relocation_limit = relocation_limit,
        ok = true, frame_slot_limit = 0
    };
}

unsafe X64Code x64_code_create(usize byte_capacity, usize relocation_capacity) {
    return x64_code_create_bounded(
        byte_capacity, byte_capacity,
        relocation_capacity, relocation_capacity
    );
}

unsafe bool x64_grow_bytes(ref X64Code code, usize required) {
    if required <= code.bytes.capacity { return true; }
    if required > code.byte_limit { return false; }
    usize capacity = code.bytes.capacity;
    if capacity == 0 { capacity = 1; }
    while capacity < required {
        if capacity > code.byte_limit / 2 {
            capacity = code.byte_limit;
        } else {
            capacity = capacity * 2;
        }
    }
    ptr byte replacement = memory.alloc(capacity);
    if replacement == null { return false; }
    if code.bytes.length != 0 {
        text.copy_utf8_unchecked(
            replacement,
            text.from_utf8(code.bytes.data, code.bytes.length)
        );
    }
    memory.free(code.bytes.data);
    code.bytes.data = replacement;
    code.bytes.capacity = capacity;
    return true;
}

unsafe bool x64_grow_relocations(ref X64Code code, usize required) {
    if required <= code.relocations.capacity { return true; }
    if required > code.relocation_limit { return false; }
    usize capacity = code.relocations.capacity;
    if capacity == 0 { capacity = 1; }
    while capacity < required {
        if capacity > code.relocation_limit / 2 {
            capacity = code.relocation_limit;
        } else {
            capacity = capacity * 2;
        }
    }
    ptr byte replacement = memory.alloc(capacity * record_stride());
    if replacement == null { return false; }
    if code.relocations.length != 0 {
        text.copy_utf8_unchecked(
            replacement, text.from_utf8(
                code.relocation_data,
                code.relocations.length * record_stride()
            )
        );
    }
    memory.free(code.relocation_data);
    code.relocation_data = replacement;
    code.relocations.capacity = capacity;
    return true;
}

unsafe void x64_code_destroy(ref X64Code code) {
    memory.free(code.relocation_data);
    d_buffer_destroy(code.bytes);
    code.relocations.length = 0;
    code.relocations.capacity = 0;
    code.ok = false;
}

unsafe void x64_emit_u8(ref X64Code code, usize value) {
    if value > 255 || !code.ok { code.ok = false; return; }
    if !code.bytes.ok || (code.bytes.length >= code.bytes.capacity &&
        !x64_grow_bytes(code, code.bytes.length + 1)) {
        code.bytes.ok = false;
        code.ok = false;
        return;
    }
    *(code.bytes.data + code.bytes.length) =
        cast_unchecked(byte, cast(u8, value));
    code.bytes.length = code.bytes.length + 1;
}

unsafe void x64_emit_u16(ref X64Code code, usize value) {
    x64_emit_u8(code, value & 255);
    x64_emit_u8(code, (value >> 8) & 255);
}

unsafe void x64_emit_u32(ref X64Code code, usize value) {
    if code.ok && code.bytes.ok &&
        code.bytes.length <= code.bytes.capacity &&
        code.bytes.capacity - code.bytes.length >= 4 {
        ptr byte destination = code.bytes.data + code.bytes.length;
        *destination = cast_unchecked(byte, cast(u8, value & 255));
        *(destination + 1) = cast_unchecked(
            byte, cast(u8, (value >> 8) & 255));
        *(destination + 2) = cast_unchecked(
            byte, cast(u8, (value >> 16) & 255));
        *(destination + 3) = cast_unchecked(
            byte, cast(u8, (value >> 24) & 255));
        code.bytes.length = code.bytes.length + 4;
        return;
    }
    usize shift = 0;
    while shift < 32 {
        x64_emit_u8(code, (value >> shift) & 255);
        shift = shift + 8;
    }
}

unsafe void x64_emit_u64(ref X64Code code, u64 value) {
    usize shift = 0;
    while shift < 64 {
        x64_emit_u8(code, cast(usize, (value >> shift) & 255));
        shift = shift + 8;
    }
}

unsafe void x64_patch_u32(ref X64Code code, usize offset, u32 value) {
    if offset > code.bytes.length || code.bytes.length - offset < 4 {
        code.ok = false;
        return;
    }
    usize shift = 0;
    while shift < 32 {
        *(code.bytes.data + offset + shift / 8) = cast_unchecked(
            byte, cast(u8, (value >> shift) & 255)
        );
        shift = shift + 8;
    }
}

unsafe void x64_patch_u64(ref X64Code code, usize offset, u64 value) {
    if offset > code.bytes.length || code.bytes.length - offset < 8 {
        code.ok = false;
        return;
    }
    usize shift = 0;
    while shift < 64 {
        *(code.bytes.data + offset + shift / 8) = cast_unchecked(
            byte, cast(u8, (value >> shift) & 255)
        );
        shift = shift + 8;
    }
}

unsafe void x64_add_relocation(
    ref X64Code code,
    usize offset,
    usize kind,
    usize symbol,
    i64 addend,
    usize width
) {
    if code.relocations.length >= code.relocations.capacity &&
        !x64_grow_relocations(code, code.relocations.length + 1) {
        code.ok = false;
        return;
    }
    usize record = code.relocations.length;
    write_record_field(code.relocation_data, record, 0, offset);
    write_record_field(code.relocation_data, record, 1, kind);
    write_record_field(code.relocation_data, record, 2, symbol);
    usize encoded_addend = 0;
    if addend < 0 {
        encoded_addend = (cast(usize, 1) << cast(usize, 63)) |
            cast(usize, 0 - addend);
    } else {
        encoded_addend = cast(usize, addend);
    }
    write_record_field(code.relocation_data, record, 3, encoded_addend);
    write_record_field(code.relocation_data, record, 4, width);
    code.relocations.length = code.relocations.length + 1;
}

unsafe void x64_emit_rex(
    ref X64Code code,
    bool wide,
    usize register_field,
    usize index_field,
    usize base_field
) {
    if register_field > 15 || index_field > 15 || base_field > 15 {
        code.ok = false;
        return;
    }
    usize rex = 64;
    if wide { rex = rex + 8; }
    if register_field >= 8 { rex = rex + 4; }
    if index_field >= 8 { rex = rex + 2; }
    if base_field >= 8 { rex = rex + 1; }
    if rex != 64 { x64_emit_u8(code, rex); }
}

unsafe void x64_emit_register_modrm(
    ref X64Code code,
    usize register_field,
    usize operand_register
) {
    if register_field > 15 || operand_register > 15 {
        code.ok = false;
        return;
    }
    x64_emit_u8(
        code,
        192 + (register_field & 7) * 8 + (operand_register & 7)
    );
}

unsafe void x64_emit_memory_modrm(
    ref X64Code code,
    usize register_field,
    usize base_register,
    usize displacement
) {
    if register_field > 15 || base_register > 15 ||
        displacement > cast(usize, 2147483647) {
        code.ok = false;
        return;
    }
    bool negative_frame = false; usize magnitude = 0;
    if base_register == 4 && displacement >= 128 && displacement < code.frame_slot_limit {
        base_register = 5; usize bias = x64_frame_slot_bias();
        if displacement < bias { magnitude = bias - displacement; displacement = 4294967296 - magnitude; negative_frame = true; }
        else { displacement = displacement - bias; }
    }
    usize base = base_register & 7;
    usize mode = 0;
    if displacement == 0 && base != 5 {
        mode = 0;
    } else if displacement <= 127 || (negative_frame && magnitude <= 128) {
        mode = 1;
    } else {
        mode = 2;
    }
    x64_emit_u8(code, mode * 64 + (register_field & 7) * 8 + base);
    if base == 4 { x64_emit_u8(code, 36); }
    if mode == 1 { x64_emit_u8(code, displacement & 255); }
    if mode == 2 || (mode == 0 && base == 5) {
        x64_emit_u32(code, displacement);
    }
}

unsafe void x64_nop(ref X64Code code) { x64_emit_u8(code, 144); }
unsafe void x64_ret(ref X64Code code) { x64_emit_u8(code, 195); }

unsafe void x64_push_r64(ref X64Code code, usize register_code) {
    if register_code > 15 { code.ok = false; return; }
    if register_code >= 8 { x64_emit_u8(code, 65); }
    x64_emit_u8(code, 80 + (register_code & 7));
}

unsafe void x64_pop_r64(ref X64Code code, usize register_code) {
    if register_code > 15 { code.ok = false; return; }
    if register_code >= 8 { x64_emit_u8(code, 65); }
    x64_emit_u8(code, 88 + (register_code & 7));
}

unsafe void x64_mov_r64_r64(
    ref X64Code code,
    usize destination,
    usize source
) {
    if destination > 15 || source > 15 { code.ok = false; return; }
    if destination == source { return; }
    x64_emit_rex(code, true, source, 0, destination);
    x64_emit_u8(code, 137);
    x64_emit_register_modrm(code, source, destination);
}

unsafe void x64_mov_r64_memory(
    ref X64Code code,
    usize destination,
    usize base,
    usize displacement
) {
    x64_emit_rex(code, true, destination, 0, base);
    x64_emit_u8(code, 139);
    x64_emit_memory_modrm(code, destination, base, displacement);
}

unsafe void x64_mov_memory_r64(
    ref X64Code code,
    usize base,
    usize displacement,
    usize source
) {
    x64_emit_rex(code, true, source, 0, base);
    x64_emit_u8(code, 137);
    x64_emit_memory_modrm(code, source, base, displacement);
}

unsafe void x64_mov_r64_imm64(
    ref X64Code code,
    usize destination,
    u64 value
) {
    if destination > 15 { code.ok = false; return; }
    // Writing a 32-bit register zero-extends it on x64. Most compiler
    // constants fit this encoding, saving four bytes and four byte-emitter
    // calls without changing the resulting 64-bit value.
    if value <= cast(u64, 4294967295) {
        if destination >= 8 { x64_emit_u8(code, 65); }
        x64_emit_u8(code, 184 + (destination & 7));
        x64_emit_u32(code, cast(usize, value));
        return;
    }
    if value >= ~cast(u64, 2147483647) {
        x64_emit_rex(code, true, 0, 0, destination);
        x64_emit_u8(code, 199);
        x64_emit_register_modrm(code, 0, destination);
        x64_emit_u32(code, cast(usize, value & cast(u64, 4294967295)));
        return;
    }
    x64_emit_rex(code, true, 0, 0, destination);
    x64_emit_u8(code, 184 + (destination & 7));
    x64_emit_u64(code, value);
}

unsafe void x64_zero_r64(ref X64Code code, usize destination) {
    if destination > 15 { code.ok = false; return; }
    if destination >= 8 { x64_emit_u8(code, 69); }
    x64_emit_u8(code, 49); x64_emit_register_modrm(code, destination, destination);
}

unsafe void x64_mov_r64_symbol(
    ref X64Code code,
    usize destination,
    usize symbol,
    i64 addend
) {
    x64_emit_rex(code, true, 0, 0, destination);
    x64_emit_u8(code, 184 + (destination & 7));
    usize offset = code.bytes.length;
    x64_emit_u64(code, cast(u64, 0));
    x64_add_relocation(
        code, offset, x64_relocation_absolute64(), symbol, addend, 8
    );
}

unsafe void x64_binary_r64_r64(
    ref X64Code code,
    usize opcode,
    usize destination,
    usize source
) {
    x64_emit_rex(code, true, source, 0, destination);
    x64_emit_u8(code, opcode);
    x64_emit_register_modrm(code, source, destination);
}

unsafe void x64_add_r64_r64(
    ref X64Code code,
    usize destination,
    usize source
) {
    x64_binary_r64_r64(code, 1, destination, source);
}

unsafe void x64_xor_r64_r64(
    ref X64Code code,
    usize destination,
    usize source
) {
    x64_binary_r64_r64(code, 49, destination, source);
}

unsafe void x64_cmp_r64_r64(
    ref X64Code code,
    usize left,
    usize right
) {
    x64_binary_r64_r64(code, 57, left, right);
}

unsafe void x64_add_r64_memory(
    ref X64Code code,
    usize destination,
    usize base,
    usize displacement
) {
    x64_emit_rex(code, true, destination, 0, base);
    x64_emit_u8(code, 3);
    x64_emit_memory_modrm(code, destination, base, displacement);
}

unsafe void x64_alu_r64_imm8(
    ref X64Code code,
    usize operation,
    usize destination,
    usize immediate
) {
    if operation > 7 || immediate > 127 {
        code.ok = false;
        return;
    }
    x64_emit_rex(code, true, 0, 0, destination);
    x64_emit_u8(code, 131);
    x64_emit_register_modrm(code, operation, destination);
    x64_emit_u8(code, immediate);
}

unsafe void x64_alu_r64_imm32(
    ref X64Code code, usize operation, usize destination, usize immediate
) {
    if operation > 7 || destination > 15 || immediate > 2147483647 {
        code.ok = false; return;
    }
    if immediate <= 127 {
        x64_alu_r64_imm8(code, operation, destination, immediate); return;
    }
    x64_emit_rex(code, true, 0, 0, destination);
    if destination == 0 { x64_emit_u8(code, 5 + operation * 8); }
    else {
        x64_emit_u8(code, 129);
        x64_emit_register_modrm(code, operation, destination);
    }
    x64_emit_u32(code, immediate);
}

unsafe void x64_imul_r64_imm32(
    ref X64Code code, usize destination, usize source, usize immediate
) {
    if destination > 15 || source > 15 || immediate > 2147483647 {
        code.ok = false; return;
    }
    x64_emit_rex(code, true, destination, 0, source);
    usize opcode = 105;
    if immediate <= 127 { opcode = 107; }
    x64_emit_u8(code, opcode);
    x64_emit_register_modrm(code, destination, source);
    if immediate <= 127 { x64_emit_u8(code, immediate); }
    else { x64_emit_u32(code, immediate); }
}

unsafe void x64_extend_r64_r64(
    ref X64Code code, usize bits, bool signed_value,
    usize destination, usize source
) {
    if destination > 15 || source > 15 ||
        (bits != 8 && bits != 16 && bits != 32) {
        code.ok = false; return;
    }
    if bits == 32 && !signed_value {
        x64_emit_rex(code, false, source, 0, destination);
        x64_emit_u8(code, 137);
        x64_emit_register_modrm(code, source, destination);
        return;
    }
    if bits == 8 && !signed_value && destination < 8 &&
        source >= 4 && source < 8 { x64_emit_u8(code, 64); }
    x64_emit_rex(code, signed_value, destination, 0, source);
    if bits == 32 { x64_emit_u8(code, 99); }
    else {
        x64_emit_u8(code, 15);
        usize opcode = 182;
        if signed_value { opcode = 190; }
        if bits == 16 { opcode = opcode + 1; }
        x64_emit_u8(code, opcode);
    }
    x64_emit_register_modrm(code, destination, source);
}

unsafe void x64_add_r64_imm8(
    ref X64Code code,
    usize destination,
    usize immediate
) {
    x64_alu_r64_imm8(code, 0, destination, immediate);
}

unsafe void x64_and_r64_imm8(
    ref X64Code code,
    usize destination,
    usize immediate
) {
    x64_alu_r64_imm8(code, 4, destination, immediate);
}

unsafe void x64_sub_rsp(ref X64Code code, usize amount) {
    if amount <= 127 {
        x64_alu_r64_imm8(code, 5, win64_abi_register_rsp(), amount);
        return;
    }
    x64_emit_u8(code, 72);
    x64_emit_u8(code, 129);
    x64_emit_u8(code, 236);
    x64_emit_u32(code, amount);
}

unsafe void x64_add_rsp(ref X64Code code, usize amount) {
    if amount <= 127 {
        x64_alu_r64_imm8(code, 0, win64_abi_register_rsp(), amount);
        return;
    }
    x64_emit_u8(code, 72);
    x64_emit_u8(code, 129);
    x64_emit_u8(code, 196);
    x64_emit_u32(code, amount);
}

unsafe void x64_call_r64(ref X64Code code, usize register_code) {
    x64_emit_rex(code, false, 0, 0, register_code);
    x64_emit_u8(code, 255);
    x64_emit_register_modrm(code, 2, register_code);
}

unsafe void x64_call_symbol(
    ref X64Code code,
    usize symbol,
    i64 addend
) {
    x64_emit_u8(code, 232);
    usize offset = code.bytes.length;
    x64_emit_u32(code, 0);
    x64_add_relocation(
        code, offset, x64_relocation_relative32(), symbol, addend, 4
    );
}

unsafe void x64_jump_symbol(
    ref X64Code code,
    usize symbol,
    i64 addend
) {
    x64_emit_u8(code, 233);
    usize offset = code.bytes.length;
    x64_emit_u32(code, 0);
    x64_add_relocation(
        code, offset, x64_relocation_relative32(), symbol, addend, 4
    );
}

unsafe bool x64_apply_relative32(
    ref X64Code code,
    usize relocation,
    usize target_offset
) {
    if relocation >= code.relocations.length ||
        read_record_field(code.relocation_data, relocation, 1) !=
            x64_relocation_relative32() {
        code.ok = false;
        return false;
    }
    usize offset = read_record_field(
        code.relocation_data, relocation, 0
    );
    i64 displacement = cast(i64, target_offset) - cast(i64, offset + 4);
    if displacement < cast(i64, -2147483647) - 1 ||
        displacement > cast(i64, 2147483647) {
        code.ok = false;
        return false;
    }
    u32 encoded = 0;
    if displacement < 0 {
        u64 magnitude = cast(u64, 0 - displacement);
        encoded = cast(u32, cast(u64, 4294967296) - magnitude);
    } else {
        encoded = cast(u32, displacement);
    }
    x64_patch_u32(code, offset, encoded);
    return code.ok;
}

unsafe bool x64_apply_absolute64(
    ref X64Code code,
    usize relocation,
    u64 value
) {
    if relocation >= code.relocations.length ||
        read_record_field(code.relocation_data, relocation, 1) !=
            x64_relocation_absolute64() {
        code.ok = false;
        return false;
    }
    x64_patch_u64(
        code,
        read_record_field(code.relocation_data, relocation, 0),
        value
    );
    return code.ok;
}

unsafe void x64_addsd_xmm_xmm(
    ref X64Code code,
    usize destination,
    usize source
) {
    x64_emit_u8(code, 242);
    x64_emit_rex(code, false, destination, 0, source);
    x64_emit_u8(code, 15);
    x64_emit_u8(code, 88);
    x64_emit_register_modrm(code, destination, source);
}

unsafe void x64_scalar_float_xmm_xmm(
    ref X64Code code,
    usize bits,
    usize operation,
    usize destination,
    usize source
) {
    if bits == 32 { x64_emit_u8(code, 243); }
    else if bits == 64 { x64_emit_u8(code, 242); }
    else { code.ok = false; return; }
    x64_emit_rex(code, false, destination, 0, source);
    x64_emit_u8(code, 15); x64_emit_u8(code, operation);
    x64_emit_register_modrm(code, destination, source);
}

unsafe void x64_ucomi_xmm_xmm(
    ref X64Code code,
    usize bits,
    usize left,
    usize right
) {
    if bits == 64 { x64_emit_u8(code, 102); }
    else if bits != 32 { code.ok = false; return; }
    x64_emit_rex(code, false, left, 0, right);
    x64_emit_u8(code, 15); x64_emit_u8(code, 46);
    x64_emit_register_modrm(code, left, right);
}

unsafe void x64_cvtss2sd_xmm_xmm(
    ref X64Code code,
    usize destination,
    usize source
) {
    x64_emit_u8(code, 243);
    x64_emit_rex(code, false, destination, 0, source);
    x64_emit_u8(code, 15); x64_emit_u8(code, 90);
    x64_emit_register_modrm(code, destination, source);
}

unsafe void x64_cvtsd2ss_xmm_xmm(
    ref X64Code code,
    usize destination,
    usize source
) {
    x64_emit_u8(code, 242);
    x64_emit_rex(code, false, destination, 0, source);
    x64_emit_u8(code, 15); x64_emit_u8(code, 90);
    x64_emit_register_modrm(code, destination, source);
}

unsafe void x64_cvtsi2s_xmm_r64(
    ref X64Code code,
    usize bits,
    usize destination,
    usize source
) {
    if bits == 32 { x64_emit_u8(code, 243); }
    else if bits == 64 { x64_emit_u8(code, 242); }
    else { code.ok = false; return; }
    x64_emit_rex(code, true, destination, 0, source);
    x64_emit_u8(code, 15); x64_emit_u8(code, 42);
    x64_emit_register_modrm(code, destination, source);
}

unsafe void x64_cvtts2si_r64_xmm(
    ref X64Code code,
    usize bits,
    usize destination,
    usize source
) {
    if bits == 32 { x64_emit_u8(code, 243); }
    else if bits == 64 { x64_emit_u8(code, 242); }
    else { code.ok = false; return; }
    x64_emit_rex(code, true, destination, 0, source);
    x64_emit_u8(code, 15); x64_emit_u8(code, 44);
    x64_emit_register_modrm(code, destination, source);
}

unsafe void x64_shift_r64_imm8(
    ref X64Code code,
    usize operation,
    usize destination,
    usize immediate
) {
    if (operation != 4 && operation != 5 && operation != 7) || immediate > 63 {
        code.ok = false; return;
    }
    x64_emit_rex(code, true, 0, 0, destination);
    usize opcode = 193;
    if immediate == 1 { opcode = 209; }
    x64_emit_u8(code, opcode);
    x64_emit_register_modrm(code, operation, destination);
    if immediate != 1 { x64_emit_u8(code, immediate); }
}

unsafe void x64_movq_r64_xmm(
    ref X64Code code,
    usize destination,
    usize source
) {
    x64_emit_u8(code, 102);
    x64_emit_rex(code, true, source, 0, destination);
    x64_emit_u8(code, 15);
    x64_emit_u8(code, 126);
    x64_emit_register_modrm(code, source, destination);
}

unsafe void x64_movq_xmm_r64(
    ref X64Code code,
    usize destination,
    usize source
) {
    x64_emit_u8(code, 102);
    x64_emit_rex(code, true, destination, 0, source);
    x64_emit_u8(code, 15);
    x64_emit_u8(code, 110);
    x64_emit_register_modrm(code, destination, source);
}

unsafe void x64_movdqu_memory_xmm(
    ref X64Code code,
    usize base,
    usize displacement,
    usize source
) {
    x64_emit_u8(code, 243);
    x64_emit_rex(code, false, source, 0, base);
    x64_emit_u8(code, 15);
    x64_emit_u8(code, 127);
    x64_emit_memory_modrm(code, source, base, displacement);
}

unsafe void x64_movdqu_xmm_memory(
    ref X64Code code,
    usize destination,
    usize base,
    usize displacement
) {
    x64_emit_u8(code, 243);
    x64_emit_rex(code, false, destination, 0, base);
    x64_emit_u8(code, 15);
    x64_emit_u8(code, 111);
    x64_emit_memory_modrm(code, destination, base, displacement);
}

unsafe void x64_set_equal_al(ref X64Code code) {
    x64_emit_u8(code, 15);
    x64_emit_u8(code, 148);
    x64_emit_u8(code, 192);
}

unsafe void x64_zero_extend_al_eax(ref X64Code code) {
    x64_emit_u8(code, 15);
    x64_emit_u8(code, 182);
    x64_emit_u8(code, 192);
}

unsafe void x64_put_hex(ref DBuffer output, ref DBuffer bytes) {
    usize index = 0;
    while index < bytes.length {
        usize value = cast(
            usize, cast_unchecked(u8, *(bytes.data + index))
        );
        d_put(output, project_hex_digit(value >> 4));
        d_put(output, project_hex_digit(value & 15));
        index = index + 1;
    }
}

unsafe void x64_copy_bytes(ref DBuffer output, ref DBuffer bytes) {
    d_put_raw(output, bytes.data, bytes.length);
}


usize x64_frame_slot_bias() { return 1664; }
