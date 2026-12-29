import system.text;

unsafe NativeFunction sh28_console_runtime() {
    NativeFunction function = NativeFunction{
        code = x64_code_create(4096, 128), constants = d_buffer_create(512),
        first_value = 0, frame_size = 1032, indirect_return = false,
        value_types = null, value_uses = null, value_origins = null,
        address_values = null, value_slots = null, blocks = null,
        branch_patches = null, short_patches = null, branch_count = 0, scope_count = 0, script_trace = false
    };
    native_allocate_stack(function.code, 1032);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 2));
    x64_cmp_r64_r64(function.code, 1, 11);
    usize text_value = native_skip(function.code, 2);
    x64_mov_r64_r64(function.code, 0, 2);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 4));
    x64_cmp_r64_r64(function.code, 1, 11);
    usize bool_value = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 2));
    x64_cmp_r64_r64(function.code, 1, 11);
    usize unsigned_value = native_skip(function.code, 5);
    native_format_integer(function, true);
    usize signed_formatted = native_jump(function.code);
    native_skip_end(function.code, unsigned_value);
    native_format_integer(function, false);
    usize integer_formatted = native_jump(function.code);
    native_skip_end(function.code, bool_value);
    native_format_bool(function);
    native_skip_end(function.code, signed_formatted);
    native_skip_end(function.code, integer_formatted);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 0));
    native_skip_end(function.code, text_value);
    x64_mov_memory_r64(function.code, 4, 160, 2);
    x64_mov_memory_r64(function.code, 4, 168, 8);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 201);
    usize standard_output = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 1, pe32_u64_minus_eleven() - cast(u64, 1));
    usize selected = native_jump(function.code);
    native_skip_end(function.code, standard_output);
    x64_mov_r64_imm64(function.code, 1, pe32_u64_minus_eleven());
    native_skip_end(function.code, selected);
    native_import(function, 8);
    x64_mov_memory_r64(function.code, 4, 176, 0);
    usize console_written = sh28_native_console_write(function);
    usize loop_start = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 8, 4, 168);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize done = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 10, cast(u64, 1048576));
    x64_cmp_r64_r64(function.code, 8, 10);
    usize small = native_skip(function.code, 6);
    x64_mov_r64_r64(function.code, 8, 10); native_skip_end(function.code, small);
    x64_mov_r64_memory(function.code, 1, 4, 176);
    x64_mov_r64_memory(function.code, 2, 4, 160);
    native_stack_address(function, 184, 9);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 184, 0);
    x64_mov_memory_r64(function.code, 4, 32, 0);
    native_import(function, 14); native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 0, 4, 184); native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 10, 4, 168);
    x64_cmp_r64_r64(function.code, 0, 10); native_require(function.code, 6);
    x64_binary_r64_r64(function.code, 41, 10, 0);
    x64_mov_memory_r64(function.code, 4, 168, 10);
    x64_mov_r64_memory(function.code, 10, 4, 160); x64_add_r64_r64(function.code, 10, 0);
    x64_mov_memory_r64(function.code, 4, 160, 10);
    usize repeat = native_jump(function.code);
    x64_patch_u32(function.code, repeat, cast(u32, cast(u64, 4294967296) - cast(u64, repeat + 4 - loop_start)));
    native_skip_end(function.code, done); native_skip_end(function.code, console_written);
    x64_add_rsp(function.code, 1032); x64_ret(function.code);
    return function;
}

unsafe void sh28_console_runtime_destroy(ref NativeFunction function) {
    x64_code_destroy(function.code); d_buffer_destroy(function.constants);
}
unsafe void sh28_console_runtime_destroy_owner(ptr byte owner) {
    ref NativeFunction function = *(reinterpret(ptr NativeFunction, owner));
    sh28_console_runtime_destroy(function);
}

// UTF-8 bytes go unchanged to pipes/files. Console handles receive UTF-16 via
// WriteConsoleW, preserving the attached console's code page. A bounded stack
// chunk avoids allocations, including when printing an allocator failure.
// Runtime scratch: 160..224; secure loader 600/608; UTF-16 buffer 768..1023.
unsafe usize sh28_native_console_write(ref NativeFunction function) {
    native_windows_dynamic_prepare(function, "kernel32.dll", "GetConsoleMode");
    usize mode_available = native_windows_dynamic_available(function);
    native_windows_dynamic_close(function);
    usize raw_missing_mode = native_jump(function.code);
    native_skip_end(function.code, mode_available);
    x64_mov_r64_memory(function.code, 1, 4, 176);
    native_stack_address(function, 224, 2);
    x64_mov_r64_memory(function.code, 0, 4, 608); x64_call_r64(function.code, 0);
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize console = native_skip(function.code, 5);
    native_windows_dynamic_close(function);
    usize raw_pipe = native_jump(function.code);
    native_skip_end(function.code, console);
    x64_mov_r64_memory(function.code, 1, 4, 600);
    native_constant_ascii(function, "WriteConsoleW", false, 2);
    native_import(function, 20);
    x64_mov_memory_r64(function.code, 4, 608, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize writer_available = native_skip(function.code, 5);
    native_windows_dynamic_close(function);
    usize raw_missing_writer = native_jump(function.code);
    native_skip_end(function.code, writer_available);

    usize next_chunk = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 0, 4, 168);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize complete = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 120));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize whole_tail = native_skip(function.code, 6);
    x64_mov_r64_r64(function.code, 0, 11);
    x64_mov_memory_r64(function.code, 4, 192, 0);
    usize boundary = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 10, 4, 160);
    x64_mov_r64_memory(function.code, 0, 4, 192); x64_add_r64_r64(function.code, 10, 0);
    x64_emit_rex(function.code, false, 0, 0, 10);
    x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 182);
    x64_emit_memory_modrm(function.code, 0, 10, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 192));
    x64_binary_r64_r64(function.code, 33, 0, 11);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 128));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize aligned = native_skip(function.code, 5);
    x64_mov_r64_memory(function.code, 0, 4, 192);
    x64_alu_r64_imm8(function.code, 5, 0, 1);
    x64_mov_memory_r64(function.code, 4, 192, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    native_require(function.code, 5);
    usize trim_again = native_jump(function.code);
    x64_patch_u32(function.code, trim_again, cast(u32, cast(u64, 4294967296) - cast(u64, trim_again + 4 - boundary)));
    native_skip_end(function.code, whole_tail);
    x64_mov_memory_r64(function.code, 4, 192, 0);
    native_skip_end(function.code, aligned);

    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 8));
    x64_mov_r64_memory(function.code, 8, 4, 160);
    x64_mov_r64_memory(function.code, 9, 4, 192);
    native_stack_address(function, 768, 0);
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_memory_r64(function.code, 4, 208, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 128));
    x64_mov_memory_r64(function.code, 4, 40, 0);
    native_import(function, 15); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 200, 0);
    usize write_tail = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 1, 4, 176);
    x64_mov_r64_memory(function.code, 2, 4, 208);
    x64_mov_r64_memory(function.code, 8, 4, 200);
    native_stack_address(function, 216, 9);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_memory_r64(function.code, 4, 216, 0);
    x64_mov_r64_memory(function.code, 0, 4, 608); x64_call_r64(function.code, 0);
    native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 0, 4, 216); native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 10, 4, 200);
    x64_cmp_r64_r64(function.code, 0, 10); native_require(function.code, 6);
    x64_binary_r64_r64(function.code, 41, 10, 0);
    x64_mov_memory_r64(function.code, 4, 200, 10);
    x64_add_r64_r64(function.code, 0, 0);
    x64_mov_r64_memory(function.code, 10, 4, 208); x64_add_r64_r64(function.code, 10, 0);
    x64_mov_memory_r64(function.code, 4, 208, 10);
    x64_mov_r64_memory(function.code, 0, 4, 200);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize chunk_written = native_skip(function.code, 4);
    usize partial = native_jump(function.code);
    x64_patch_u32(function.code, partial, cast(u32, cast(u64, 4294967296) - cast(u64, partial + 4 - write_tail)));
    native_skip_end(function.code, chunk_written);
    x64_mov_r64_memory(function.code, 0, 4, 192);
    x64_mov_r64_memory(function.code, 10, 4, 160); x64_add_r64_r64(function.code, 10, 0);
    x64_mov_memory_r64(function.code, 4, 160, 10);
    x64_mov_r64_memory(function.code, 10, 4, 168); x64_binary_r64_r64(function.code, 41, 10, 0);
    x64_mov_memory_r64(function.code, 4, 168, 10);
    usize more = native_jump(function.code);
    x64_patch_u32(function.code, more, cast(u32, cast(u64, 4294967296) - cast(u64, more + 4 - next_chunk)));
    native_skip_end(function.code, complete);
    native_windows_dynamic_close(function);
    usize finished = native_jump(function.code);
    native_skip_end(function.code, raw_missing_mode);
    native_skip_end(function.code, raw_pipe);
    native_skip_end(function.code, raw_missing_writer);
    return finished;
}
