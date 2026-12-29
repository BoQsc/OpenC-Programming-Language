import system.text;

// First-party Hosted aliases from the embedded library sources. Only ABI-
// compatible operations are normalized; resource/status bridges stay explicit.
text sh28_hosted_alias_name(text name) {
    if name == "oc_text_trim" { return "text.trim"; }
    if name == "oc_text_concat" { return "text.concat"; }
    if name == "oc_text_slice" { return "text.slice"; }
    if name == "oc_io_print_text" || name == "oc_io_print_i64" || name == "oc_io_print_u64" || name == "oc_io_print_bool" { return "io.print"; }
    if name == "oc_io_println_text" { return "io.println"; }
    if name == "oc_io_error_text" { return "io.error"; }
    if name == "oc_memory_allocate" { return "memory.alloc"; }
    if name == "oc_memory_release" { return "memory.free"; }
    if name == "oc_process_argument_count" { return "process.argument_count"; }
    if name == "oc_process_argument" { return "process.argument"; }
    if name == "oc_process_current_directory" { return "process.current_directory"; }
    if name == "oc_process_executable_directory" { return "process.executable_directory"; }
    if name == "oc_process_executable_path" { return "process.executable_path"; }
    if name == "oc_process_run" { return "process.run"; }
    if name == "oc_text_scalar_length" { return "text.length"; }
    if name == "oc_text_equal" { return "text.equal"; }
    if name == "oc_text_copy_utf8_unchecked" { return "text.copy_utf8_unchecked"; }
    if name == "oc_text_copy_utf8_slice_unchecked" { return "text.copy_utf8_slice_unchecked"; }
    if name == "oc_text_from_utf8_view" { return "text.from_utf8"; }
    if name == "oc_file_write_bytes" { return "file.write_bytes"; }
    if name == "oc_file_read_bytes" { return "file.read_bytes"; }
    if name == "oc_file_read_bytes_raw" { return "file.read_bytes_raw"; }
    return "";
}

unsafe void sh28_hosted_byte(ref NativeFunction function, usize base, usize destination) {
    x64_emit_rex(function.code, false, destination, 0, base);
    x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 182);
    x64_emit_memory_modrm(function.code, destination, base, 0);
}

unsafe void sh28_hosted_move(ref NativeFunction function) {
    // R10=destination, R11=source, R9=count. Forward copy is safe unless the
    // destination starts inside the source's remaining extent.
    x64_cmp_r64_r64(function.code, 10, 11);
    usize forward_before = native_skip(function.code, 6);
    x64_mov_r64_r64(function.code, 0, 10); x64_binary_r64_r64(function.code, 41, 0, 11);
    x64_cmp_r64_r64(function.code, 0, 9);
    usize forward_after = native_skip(function.code, 3);
    x64_add_r64_r64(function.code, 10, 9); x64_add_r64_r64(function.code, 11, 9);
    usize backward = function.code.bytes.length;
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 201);
    usize empty = native_skip(function.code, 4);
    x64_alu_r64_imm8(function.code, 5, 10, 1); x64_alu_r64_imm8(function.code, 5, 11, 1);
    sh28_hosted_byte(function, 11, 0); native_runtime_store_byte(function, 10, 0);
    x64_alu_r64_imm8(function.code, 5, 9, 1);
    usize repeat = native_jump(function.code);
    x64_patch_u32(function.code, repeat, cast(u32, cast(u64, 4294967296) - cast(u64, repeat + 4 - backward)));
    native_skip_end(function.code, empty);
    usize complete = native_jump(function.code);
    native_skip_end(function.code, forward_before); native_skip_end(function.code, forward_after);
    native_copy_bytes(function);
    native_skip_end(function.code, complete);
}

unsafe void sh28_hosted_clear(ref NativeFunction function) {
    usize loop = function.code.bytes.length;
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 201);
    usize empty = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    native_runtime_store_byte(function, 10, 0);
    x64_add_r64_imm8(function.code, 10, 1); x64_alu_r64_imm8(function.code, 5, 9, 1);
    usize repeat = native_jump(function.code);
    x64_patch_u32(function.code, repeat, cast(u32, cast(u64, 4294967296) - cast(u64, repeat + 4 - loop)));
    native_skip_end(function.code, empty);
}

unsafe bool sh28_hosted_runtime(ref IrContext context, ref DCompilerCallSpan call,
    ref NativeFunction function, usize instruction, usize result) {
    text name = project_slice(call.source, call.start, call.length);
    usize count = d_operand_count(context, instruction);
    if name == "oc_memory_allocate" {
        if count != 2 { function.code.ok = false; return true; }
        native_load(function, d_operand_value(context, instruction, 1), 0);
        x64_mov_r64_imm64(function.code, 11, cast(u64, 1));
        x64_cmp_r64_r64(function.code, 0, 11); native_require(function.code, 3);
        x64_mov_r64_imm64(function.code, 11, cast(u64, 16777216));
        x64_cmp_r64_r64(function.code, 0, 11); native_require(function.code, 6);
        x64_mov_memory_r64(function.code, 4, 640, 0);
        x64_mov_r64_r64(function.code, 10, 0); x64_alu_r64_imm8(function.code, 5, 10, 1);
        x64_binary_r64_r64(function.code, 33, 0, 10);
        x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
        native_require(function.code, 4);
        x64_mov_r64_memory(function.code, 10, 4, 640);
        x64_mov_r64_imm64(function.code, 11, cast(u64, 16));
        x64_cmp_r64_r64(function.code, 10, 11);
        usize ordinary_alignment = native_skip(function.code, 6);
        // Keep the ordinary heap header intact. The aligned view has a second
        // header whose reserved word points to the original allocation view;
        // every native release path resolves that word before accounting/free.
        native_load(function, d_operand_value(context, instruction, 0), 8);
        x64_add_r64_r64(function.code, 8, 10); native_require(function.code, 3);
        x64_add_r64_imm8(function.code, 8, 15); native_require(function.code, 3);
        native_heap_allocate_r8(function);
        x64_mov_r64_r64(function.code, 10, 0); x64_add_r64_imm8(function.code, 10, 16);
        x64_mov_r64_memory(function.code, 11, 4, 640);
        x64_add_r64_r64(function.code, 10, 11); x64_alu_r64_imm8(function.code, 5, 10, 1);
        x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
        x64_binary_r64_r64(function.code, 41, 9, 11);
        x64_binary_r64_r64(function.code, 33, 10, 9);
        x64_mov_r64_r64(function.code, 11, 10); x64_alu_r64_imm8(function.code, 5, 11, 16);
        x64_mov_memory_r64(function.code, 11, 8, 0);
        x64_mov_r64_imm64(function.code, 9, cast(u64, 0)); x64_mov_memory_r64(function.code, 11, 0, 9);
        native_store(function, result, 10);
        usize aligned_done = native_jump(function.code);
        native_skip_end(function.code, ordinary_alignment);
        native_load(function, d_operand_value(context, instruction, 0), 8);
        native_heap_allocate_r8(function); native_store(function, result, 0);
        native_skip_end(function.code, aligned_done); return true;
    }
    if name == "oc_memory_copy" || name == "oc_memory_move" || name == "oc_memory_clear" {
        usize expected = 3; if name == "oc_memory_clear" { expected = 2; }
        if count != expected { function.code.ok = false; return true; }
        native_load(function, d_operand_value(context, instruction, 0), 10);
        if name == "oc_memory_clear" {
            native_load(function, d_operand_value(context, instruction, 1), 9); sh28_hosted_clear(function);
        } else {
            native_load(function, d_operand_value(context, instruction, 1), 11);
            native_load(function, d_operand_value(context, instruction, 2), 9);
            if name == "oc_memory_move" { sh28_hosted_move(function); } else { native_copy_bytes(function); }
        }
        return true;
    }
    if name == "oc_text_byte_length" || name == "text.byte_length" || name == "system.text.byte_length" {
        if count != 1 { function.code.ok = false; return true; }
        usize value = d_operand_value(context, instruction, 0);
        x64_mov_r64_memory(function.code, 0, 4, native_slot(function, value) + 8);
        native_store(function, result, 0); return true;
    }
    if sh28_hosted_text_runtime(context, call, function, instruction, result) { return true; }
    return sh28_hosted_file_runtime(context, call, function, instruction, result);
}
