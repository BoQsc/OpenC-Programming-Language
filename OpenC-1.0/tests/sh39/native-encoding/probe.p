import system.io;
import system.memory;

unsafe bool density_bytes(ref X64Code code, text expected) {
    DBuffer hex = d_buffer_create(code.bytes.length * 2 + 1);
    x64_put_hex(hex, code.bytes);
    bool passed = code.ok && hex.ok && d_buffer_text(hex) == expected;
    if !passed { io.print("unexpected encoding: "); io.println(d_buffer_text(hex)); }
    d_buffer_destroy(hex);
    code.bytes.length = 0;
    return passed;
}

unsafe bool density_encoder() {
    X64Code code = x64_code_create(256, 1);
    x64_extend_r64_r64(code, 8, false, 0, 0);
    x64_extend_r64_r64(code, 16, false, 0, 0);
    x64_extend_r64_r64(code, 32, false, 0, 0);
    x64_extend_r64_r64(code, 8, true, 0, 0);
    x64_extend_r64_r64(code, 16, true, 0, 0);
    x64_extend_r64_r64(code, 32, true, 0, 0);
    bool passed = density_bytes(code, "0fb6c00fb7c089c0480fbec0480fbfc04863c0");
    x64_extend_r64_r64(code, 8, false, 0, 4);
    x64_extend_r64_r64(code, 8, false, 10, 0);
    x64_extend_r64_r64(code, 16, true, 15, 9);
    x64_extend_r64_r64(code, 32, false, 15, 9);
    passed = density_bytes(code, "400fb6c4440fb6d04d0fbff94589cf") && passed;
    x64_alu_r64_imm32(code, 7, 0, 127);
    x64_alu_r64_imm32(code, 0, 0, 128);
    x64_alu_r64_imm32(code, 4, 10, 2147483647);
    passed = density_bytes(code, "4883f87f4805800000004981e2ffffff7f") && passed;
    x64_imul_r64_imm32(code, 0, 0, 40);
    x64_imul_r64_imm32(code, 10, 11, 128);
    x64_shift_r64_imm8(code, 4, 0, 1);
    x64_shift_r64_imm8(code, 7, 10, 2);
    passed = density_bytes(code, "486bc0284d69d38000000048d1e049c1fa02") && passed;
    x64_extend_r64_r64(code, 7, false, 0, 0);
    passed = !code.ok && code.bytes.length == 0 && passed;
    x64_code_destroy(code);
    return passed;
}

unsafe NativeFunction density_function() {
    ptr byte slots = memory.alloc(8 * size_of(usize));
    ptr byte uses = memory.alloc(8 * size_of(usize));
    usize index = 0;
    while index < 8 {
        write_usize(slots, index * size_of(usize), 1536 + index * 64);
        write_usize(uses, index * size_of(usize), 1);
        index = index + 1;
    }
    return NativeFunction{
        code = x64_code_create(4096, 32), constants = d_buffer_create(4096),
        first_value = 1, frame_size = 4096, indirect_return = false,
        value_types = null, value_uses = ir_pointer_alias(uses), value_origins = null,
        address_values = null, value_slots = ir_pointer_alias(slots), blocks = null,
        branch_patches = null, short_patches = null, branch_count = 0,
        scope_count = 0, script_trace = false
    };
}

unsafe void density_destroy(ref NativeFunction function) {
    x64_code_destroy(function.code); d_buffer_destroy(function.constants);
    memory.free(function.value_slots); memory.free(function.value_uses);
}

unsafe bool density_zero() {
    NativeFunction function = density_function();
    native_zero_slot(function, 1, 64);
    bool passed = function.code.ok && function.code.bytes.length == 69;
    function.code.bytes.length = 0;
    native_zero_slot(function, 1, 65);
    passed = density_bytes(function.code, "b8000000004c8d942400060000b9090000004989024983c2084883e90175f3") && passed;
    native_zero_slot(function, 1, 8192);
    passed = function.code.ok && function.code.bytes.length == 31 && passed;
    density_destroy(function);
    return passed;
}

unsafe i32 main() {
    if !density_encoder() { return 1; }
    if !density_zero() { return 2; }
    io.println("native density encoding checks PASS");
    return 0;
}
