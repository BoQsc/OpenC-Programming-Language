import system.text;

unsafe void sh28_hosted_path_join(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    // The intrinsic path cache owns its view. Publish an independent allocation
    // for the public Bytes resource so its destructor cannot invalidate a cache.
    native_path_join(function, d_operand_value(context, instruction, 0), d_operand_value(context, instruction, 1), result);
    x64_mov_r64_memory(function.code, 0, 4, native_slot(function, result)); x64_mov_memory_r64(function.code, 4, 640, 0);
    x64_mov_r64_memory(function.code, 0, 4, native_slot(function, result) + 8); x64_mov_memory_r64(function.code, 4, 648, 0);
    x64_mov_r64_r64(function.code, 8, 0); x64_add_r64_imm8(function.code, 8, 1); native_heap_allocate_r8(function);
    x64_mov_memory_r64(function.code, 4, 656, 0); x64_mov_r64_r64(function.code, 10, 0);
    x64_mov_r64_memory(function.code, 11, 4, 640); x64_mov_r64_memory(function.code, 9, 4, 648); native_copy_bytes(function);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); native_runtime_store_byte(function, 10, 0);
    native_output_address(context, function, d_operand_value(context, instruction, 2), 11);
    x64_mov_r64_memory(function.code, 0, 4, 656); x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_memory(function.code, 0, 4, 648); x64_mov_memory_r64(function.code, 11, 8, 0);
    native_status_success(function, result);
}

unsafe void sh28_hosted_text_scalar_at(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    usize value = d_operand_value(context, instruction, 0);
    native_load(function, value, 0); x64_mov_memory_r64(function.code, 4, 640, 0);
    x64_mov_r64_memory(function.code, 0, 4, native_slot(function, value) + 8); x64_mov_memory_r64(function.code, 4, 648, 0);
    native_load(function, d_operand_value(context, instruction, 1), 0); x64_mov_memory_r64(function.code, 4, 680, 0);
    sh28_windows_convert(function, true);
    x64_mov_r64_memory(function.code, 0, 4, 672);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize invalid = native_skip(function.code, 5);
    x64_mov_r64_memory(function.code, 10, 4, 656); x64_mov_r64_memory(function.code, 9, 4, 664); x64_mov_r64_memory(function.code, 8, 4, 680);
    usize loop = function.code.bytes.length;
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 201);
    usize outside = native_skip(function.code, 4);
    x64_emit_rex(function.code, false, 0, 0, 10); x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 183); x64_emit_memory_modrm(function.code, 0, 10, 0);
    x64_add_r64_imm8(function.code, 10, 2); x64_alu_r64_imm8(function.code, 5, 9, 1);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 55296)); x64_cmp_r64_r64(function.code, 0, 11); usize scalar_low = native_skip(function.code, 2);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 56319)); x64_cmp_r64_r64(function.code, 0, 11); usize scalar_high = native_skip(function.code, 7);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 55296)); x64_binary_r64_r64(function.code, 41, 0, 11); x64_shift_r64_imm8(function.code, 4, 0, 10);
    x64_emit_rex(function.code, false, 2, 0, 10); x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 183); x64_emit_memory_modrm(function.code, 2, 10, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 56320)); x64_binary_r64_r64(function.code, 41, 2, 11); x64_add_r64_r64(function.code, 0, 2);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 65536)); x64_add_r64_r64(function.code, 0, 11);
    x64_add_r64_imm8(function.code, 10, 2); x64_alu_r64_imm8(function.code, 5, 9, 1);
    native_skip_end(function.code, scalar_low); native_skip_end(function.code, scalar_high);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize found = native_skip(function.code, 4);
    x64_alu_r64_imm8(function.code, 5, 8, 1); usize again = native_jump(function.code);
    x64_patch_u32(function.code, again, cast(u32, cast(u64, 4294967296) - cast(u64, again + 4 - loop)));
    native_skip_end(function.code, found);
    native_output_address(context, function, d_operand_value(context, instruction, 2), 11);
    x64_emit_rex(function.code, false, 0, 0, 11); x64_emit_u8(function.code, 137); x64_emit_memory_modrm(function.code, 0, 11, 0);
    x64_mov_r64_memory(function.code, 8, 4, 656); native_heap_free_r8(function); native_status_success(function, result);
    usize done = native_jump(function.code);
    native_skip_end(function.code, outside);
    x64_mov_r64_memory(function.code, 8, 4, 656); native_heap_free_r8(function);
    native_status_failure(function, result, ~cast(usize, 0) - 3); usize bounds_done = native_jump(function.code);
    native_skip_end(function.code, invalid); native_status_failure(function, result, ~cast(usize, 0) - 2);
    native_skip_end(function.code, bounds_done); native_skip_end(function.code, done);
}

unsafe void sh28_hosted_text_bytes(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, bool decode) {
    usize value = d_operand_value(context, instruction, 0);
    native_load(function, value, 0);
    if decode {
        x64_mov_r64_memory(function.code, 10, 0, 8);
        x64_mov_r64_memory(function.code, 0, 0, 0);
    } else { x64_mov_r64_memory(function.code, 10, 4, native_slot(function, value) + 8); }
    x64_mov_memory_r64(function.code, 4, 640, 0);
    x64_mov_memory_r64(function.code, 4, 648, 10);
    usize invalid = 0;
    if decode {
        x64_mov_r64_imm64(function.code, 11, cast(u64, 2147483647));
        x64_cmp_r64_r64(function.code, 10, 11);
        usize length_ok = native_skip(function.code, 6);
        native_status_failure(function, result, ~cast(usize, 0) - 9);
        invalid = native_jump(function.code);
        native_skip_end(function.code, length_ok);
    }
    usize invalid_utf8 = 0;
    if decode {
        x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 210);
        usize empty = native_skip(function.code, 4);
        x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
        x64_mov_r64_imm64(function.code, 2, cast(u64, 8));
        x64_mov_r64_memory(function.code, 8, 4, 640); x64_mov_r64_memory(function.code, 9, 4, 648);
        x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
        x64_mov_memory_r64(function.code, 4, 32, 0); x64_mov_memory_r64(function.code, 4, 40, 0);
        native_import(function, 15);
        x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
        invalid_utf8 = native_skip(function.code, 4);
        native_skip_end(function.code, empty);
    }
    x64_mov_r64_memory(function.code, 8, 4, 648); x64_add_r64_imm8(function.code, 8, 1);
    native_heap_allocate_r8(function); x64_mov_memory_r64(function.code, 4, 656, 0);
    x64_mov_r64_r64(function.code, 10, 0);
    x64_mov_r64_memory(function.code, 11, 4, 640); x64_mov_r64_memory(function.code, 9, 4, 648);
    native_copy_bytes(function);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); native_runtime_store_byte(function, 10, 0);
    native_output_address(context, function, d_operand_value(context, instruction, 1), 11);
    x64_mov_r64_memory(function.code, 0, 4, 656); x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_memory(function.code, 0, 4, 648); x64_mov_memory_r64(function.code, 11, 8, 0);
    native_status_success(function, result);
    if decode {
        usize done = native_jump(function.code);
        native_skip_end(function.code, invalid_utf8);
        native_status_failure(function, result, ~cast(usize, 0) - 2);
        native_skip_end(function.code, done); native_skip_end(function.code, invalid);
    }
}

unsafe void sh28_hosted_text_compare(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    usize left = d_operand_value(context, instruction, 0); usize right = d_operand_value(context, instruction, 1);
    native_load(function, left, 10); native_load(function, right, 11);
    x64_mov_r64_memory(function.code, 8, 4, native_slot(function, left) + 8);
    x64_mov_r64_memory(function.code, 9, 4, native_slot(function, right) + 8);
    usize loop = function.code.bytes.length;
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize left_empty = native_skip(function.code, 4);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 201);
    usize right_empty = native_skip(function.code, 4);
    sh28_hosted_byte(function, 10, 0); sh28_hosted_byte(function, 11, 2);
    x64_cmp_r64_r64(function.code, 0, 2);
    usize less = native_skip(function.code, 2); usize greater = native_skip(function.code, 7);
    x64_add_r64_imm8(function.code, 10, 1); x64_add_r64_imm8(function.code, 11, 1);
    x64_alu_r64_imm8(function.code, 5, 8, 1); x64_alu_r64_imm8(function.code, 5, 9, 1);
    usize again = native_jump(function.code);
    x64_patch_u32(function.code, again, cast(u32, cast(u64, 4294967296) - cast(u64, again + 4 - loop)));
    native_skip_end(function.code, left_empty);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 201);
    usize equal = native_skip(function.code, 4);
    native_skip_end(function.code, less);
    x64_mov_r64_imm64(function.code, 0, ~cast(u64, 0));
    usize done_less = native_jump(function.code);
    native_skip_end(function.code, right_empty); native_skip_end(function.code, greater);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
    usize done_greater = native_jump(function.code);
    native_skip_end(function.code, equal);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    native_skip_end(function.code, done_less); native_skip_end(function.code, done_greater);
    native_store(function, result, 0);
}

unsafe void sh28_hosted_path_absolute(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    usize value = d_operand_value(context, instruction, 0);
    native_load(function, value, 10);
    x64_mov_r64_memory(function.code, 8, 4, native_slot(function, value) + 8);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize empty = native_skip(function.code, 4);
    sh28_hosted_byte(function, 10, 0);
    x64_alu_r64_imm8(function.code, 7, 0, 47); usize slash = native_skip(function.code, 4);
    x64_alu_r64_imm8(function.code, 7, 0, 92); usize backslash = native_skip(function.code, 4);
    x64_alu_r64_imm8(function.code, 7, 8, 3); usize short_path = native_skip(function.code, 2);
    x64_alu_r64_imm8(function.code, 1, 0, 32);
    x64_alu_r64_imm8(function.code, 7, 0, 97); usize not_letter_low = native_skip(function.code, 2);
    x64_alu_r64_imm8(function.code, 7, 0, 122); usize not_letter_high = native_skip(function.code, 7);
    x64_add_r64_imm8(function.code, 10, 1); sh28_hosted_byte(function, 10, 0);
    x64_alu_r64_imm8(function.code, 7, 0, 58); usize no_drive = native_skip(function.code, 5);
    x64_add_r64_imm8(function.code, 10, 1); sh28_hosted_byte(function, 10, 0);
    x64_alu_r64_imm8(function.code, 7, 0, 47); usize drive_slash = native_skip(function.code, 4);
    x64_alu_r64_imm8(function.code, 7, 0, 92); usize drive_backslash = native_skip(function.code, 4);
    native_skip_end(function.code, empty); native_skip_end(function.code, short_path);
    native_skip_end(function.code, not_letter_low); native_skip_end(function.code, not_letter_high); native_skip_end(function.code, no_drive);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); usize done = native_jump(function.code);
    native_skip_end(function.code, slash); native_skip_end(function.code, backslash);
    native_skip_end(function.code, drive_slash); native_skip_end(function.code, drive_backslash);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1)); native_skip_end(function.code, done);
    native_store(function, result, 0);
}

// The returned text owns process-lifetime storage, like the existing native
// text/path results. Explicit lengths preserve embedded NUL and UTF-8 bytes.
unsafe void sh28_hosted_text_concat(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    usize left = d_operand_value(context, instruction, 0);
    usize right = d_operand_value(context, instruction, 1);
    native_load(function, left, 8); native_load(function, right, 9);
    x64_mov_r64_memory(function.code, 10, 4, native_slot(function, left) + 8);
    x64_mov_r64_memory(function.code, 11, 4, native_slot(function, right) + 8);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 14));
    x64_call_symbol(function.code, cast(usize, 4294967293), 0);
    native_store(function, result, 0);
    x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 2);
}

unsafe void sh28_hosted_text_concat_inline(ref NativeFunction function) {
    x64_mov_memory_r64(function.code, 4, 656, 8);
    x64_mov_memory_r64(function.code, 4, 664, 9);
    x64_mov_memory_r64(function.code, 4, 672, 10);
    x64_mov_memory_r64(function.code, 4, 680, 11);
    x64_mov_r64_r64(function.code, 8, 10);
    x64_add_r64_r64(function.code, 8, 11); native_require(function.code, 3);
    x64_mov_memory_r64(function.code, 4, 640, 8);
    x64_add_r64_imm8(function.code, 8, 1); native_require(function.code, 3);
    native_heap_allocate_r8(function); x64_mov_memory_r64(function.code, 4, 648, 0);
    x64_mov_r64_r64(function.code, 10, 0);
    x64_mov_r64_memory(function.code, 11, 4, 656);
    x64_mov_r64_memory(function.code, 9, 4, 672);
    native_copy_bytes_inline(function);
    x64_mov_r64_memory(function.code, 11, 4, 664);
    x64_mov_r64_memory(function.code, 9, 4, 680);
    native_copy_bytes_inline(function);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); native_runtime_store_byte(function, 10, 0);
    x64_mov_r64_memory(function.code, 0, 4, 648);
    x64_mov_r64_memory(function.code, 2, 4, 640);
}

unsafe bool sh28_hosted_text_runtime(ref IrContext context, ref DCompilerCallSpan call,
    ref NativeFunction function, usize instruction, usize result) {
    text name = project_slice(call.source, call.start, call.length);
    usize count = d_operand_count(context, instruction);
    if name == "text.concat" || name == "system.text.concat" {
        if count != 2 { function.code.ok = false; return true; }
        sh28_hosted_text_concat(context, function, instruction, result); return true;
    }
    if name == "oc_path_join" {
        if count != 3 { function.code.ok = false; return true; }
        sh28_hosted_path_join(context, function, instruction, result); return true;
    }
    if name == "oc_text_scalar_at" || name == "text.scalar_at" || name == "system.text.scalar_at" {
        if count != 3 { function.code.ok = false; return true; }
        sh28_hosted_text_scalar_at(context, function, instruction, result); return true;
    }
    if name == "oc_text_from_owned_bytes" || name == "oc_text_to_utf8" {
        if count != 2 { function.code.ok = false; return true; }
        sh28_hosted_text_bytes(context, function, instruction, result, name == "oc_text_from_owned_bytes"); return true;
    }
    if name == "oc_text_compare" || name == "text.compare" || name == "system.text.compare" {
        if count != 2 { function.code.ok = false; return true; }
        sh28_hosted_text_compare(context, function, instruction, result); return true;
    }
    if name == "oc_path_is_absolute" || name == "path.is_absolute" || name == "path.absolute" || name == "system.path.is_absolute" || name == "system.path.absolute" {
        if count != 1 { function.code.ok = false; return true; }
        sh28_hosted_path_absolute(context, function, instruction, result); return true;
    }
    if name == "oc_text_byte_at" || name == "text.byte_at" || name == "system.text.byte_at" {
        if count != 3 { function.code.ok = false; return true; }
        usize value = d_operand_value(context, instruction, 0);
        native_load(function, d_operand_value(context, instruction, 1), 0);
        x64_mov_r64_memory(function.code, 10, 4, native_slot(function, value) + 8);
        x64_cmp_r64_r64(function.code, 0, 10); usize outside = native_skip(function.code, 3);
        native_load(function, value, 10); x64_add_r64_r64(function.code, 10, 0);
        sh28_hosted_byte(function, 10, 0);
        native_output_address(context, function, d_operand_value(context, instruction, 2), 11);
        native_runtime_store_byte(function, 11, 0); native_status_success(function, result);
        usize done = native_jump(function.code); native_skip_end(function.code, outside);
        native_status_failure(function, result, ~cast(usize, 0) - 3);
        native_skip_end(function.code, done); return true;
    }
    return false;
}
