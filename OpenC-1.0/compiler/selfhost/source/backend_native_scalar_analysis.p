import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe NativeCompilerConstant native_compiler_immediate(ref NativeFunction function, usize value) {
    if function.constant_flags != null && value >= function.first_value && *(function.constant_flags + value - function.first_value) == cast(byte, 1) {
        return NativeCompilerConstant{found = true, value = native_value_read(function, function.constant_values, value)};
    }
    return NativeCompilerConstant{found = false, value = 0};
}

unsafe usize native_compiler_memory_address(ref IrContext context, ref NativeFunction function, usize instruction) {
    native_load(function, d_operand_value(context, instruction, 0), 11);
    NativeCompilerConstant offset = native_compiler_immediate(function, d_operand_value(context, instruction, 1));
    if offset.found && offset.value <= 2147483647 { return offset.value; }
    native_load(function, d_operand_value(context, instruction, 1), 0);
    x64_add_r64_r64(function.code, 11, 0); return 0;
}

unsafe usize native_compiler_record_address(ref IrContext context,
    ref NativeFunction function, usize instruction) {
    native_load(function, d_operand_value(context, instruction, 0), 11);
    NativeCompilerConstant record = native_compiler_immediate(function, d_operand_value(context, instruction, 1));
    usize displacement = 0;
    if record.found && record.value <= 53687091 { displacement = record.value * 40; }
    else {
        native_load(function, d_operand_value(context, instruction, 1), 0);
        x64_imul_r64_imm32(function.code, 0, 0, 40); x64_add_r64_r64(function.code, 11, 0);
    }
    NativeCompilerConstant field = native_compiler_immediate(function, d_operand_value(context, instruction, 2));
    if field.found && field.value <= (2147483647 - displacement) / 8 { return displacement + field.value * 8; }
    if displacement != 0 { x64_alu_r64_imm32(function.code, 0, 11, displacement); }
    native_load(function, d_operand_value(context, instruction, 2), 0);
    x64_shift_r64_imm8(function.code, 4, 0, 3);
    x64_add_r64_r64(function.code, 11, 0);
    return 0;
}

unsafe void native_compiler_text_match(ref IrContext context,
    ref NativeFunction function, usize instruction, usize result,
    bool exact_length) {
    usize expected_operand = 2;
    if exact_length { expected_operand = 3; }
    usize source = d_operand_value(context, instruction, 0);
    usize expected = d_operand_value(context, instruction, expected_operand);
    native_load(function, source, 10);
    native_load(function, expected, 11);
    x64_mov_r64_memory(function.code, 9, 4,
        native_slot(function, expected) + 8);
    if exact_length {
        native_load(function, d_operand_value(context, instruction, 2), 2);
    } else { x64_mov_r64_r64(function.code, 2, 9); }
    native_load(function, d_operand_value(context, instruction, 1), 0);
    x64_mov_r64_memory(function.code, 8, 4,
        native_slot(function, source) + 8);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 11));
    x64_call_symbol(function.code, cast(usize, 4294967293), 0);
    native_store(function, result, 0);
}

unsafe void native_compiler_text_match_inline(ref NativeFunction function) {
    x64_cmp_r64_r64(function.code, 2, 9);
    usize bad_length = native_skip(function.code, 5);
    x64_cmp_r64_r64(function.code, 0, 8);
    usize bad_start = native_skip(function.code, 7);
    x64_binary_r64_r64(function.code, 41, 8, 0);
    x64_cmp_r64_r64(function.code, 9, 8);
    usize bad_count = native_skip(function.code, 7);
    x64_add_r64_r64(function.code, 10, 0);

    usize word_loop = function.code.bytes.length;
    x64_alu_r64_imm8(function.code, 7, 9, 8);
    usize byte_tail = native_skip(function.code, 2);
    x64_mov_r64_memory(function.code, 0, 10, 0);
    x64_mov_r64_memory(function.code, 8, 11, 0);
    x64_cmp_r64_r64(function.code, 0, 8);
    usize bad_word = native_skip(function.code, 5);
    x64_add_r64_imm8(function.code, 10, 8);
    x64_add_r64_imm8(function.code, 11, 8);
    x64_alu_r64_imm8(function.code, 5, 9, 8);
    usize repeat_words = native_jump(function.code);
    x64_patch_u32(function.code, repeat_words,
        cast(u32, cast(u64, 4294967296) -
            cast(u64, repeat_words + 4 - word_loop)));
    native_skip_end(function.code, byte_tail);

    usize byte_loop = function.code.bytes.length;
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133);
    x64_emit_u8(function.code, 201);
    usize equal = native_skip(function.code, 4);
    x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 15);
    x64_emit_u8(function.code, 182); x64_emit_u8(function.code, 2);
    x64_emit_u8(function.code, 69); x64_emit_u8(function.code, 15);
    x64_emit_u8(function.code, 182); x64_emit_u8(function.code, 3);
    x64_cmp_r64_r64(function.code, 0, 8);
    usize bad_byte = native_skip(function.code, 5);
    x64_add_r64_imm8(function.code, 10, 1);
    x64_add_r64_imm8(function.code, 11, 1);
    x64_alu_r64_imm8(function.code, 5, 9, 1);
    usize repeat_bytes = native_jump(function.code);
    x64_patch_u32(function.code, repeat_bytes,
        cast(u32, cast(u64, 4294967296) -
            cast(u64, repeat_bytes + 4 - byte_loop)));
    native_skip_end(function.code, equal);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
    usize completed = native_jump(function.code);
    native_skip_end(function.code, bad_length);
    native_skip_end(function.code, bad_start);
    native_skip_end(function.code, bad_count);
    native_skip_end(function.code, bad_word);
    native_skip_end(function.code, bad_byte);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    native_skip_end(function.code, completed);
}
