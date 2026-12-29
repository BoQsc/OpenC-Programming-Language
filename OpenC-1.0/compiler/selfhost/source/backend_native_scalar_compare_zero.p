import system.memory;

unsafe bool native_zero_constant(ref NativeFunction function, usize value) {
    return function.constant_flags != null && value >= function.first_value && *(function.constant_flags + value - function.first_value) == cast(byte, 1) && native_value_read(function, function.constant_values, value) == 0;
}

unsafe void native_compare_operands(ref NativeFunction function, usize left, usize right, bool equality) {
    if equality && native_zero_constant(function, right) {
        native_load(function, left, 0); x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); return;
    }
    if equality && native_zero_constant(function, left) {
        native_load(function, right, 0); x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); return;
    }
    NativeCompilerConstant immediate = native_compiler_immediate(function, right);
    if immediate.found && (immediate.value <= 2147483647 || immediate.value >= ~cast(usize, 2147483647)) {
        native_load(function, left, 0);
        x64_emit_u8(function.code, 72);
        if immediate.value <= 127 || immediate.value >= ~cast(usize, 127) {
            x64_emit_u8(function.code, 131); x64_emit_register_modrm(function.code, 7, 0); x64_emit_u8(function.code, immediate.value & 255);
        } else {
            x64_emit_u8(function.code, 61); x64_emit_u32(function.code, immediate.value & 4294967295);
        }
        return;
    }
    native_load(function, left, 0); native_load(function, right, 11); x64_cmp_r64_r64(function.code, 0, 11);
}
