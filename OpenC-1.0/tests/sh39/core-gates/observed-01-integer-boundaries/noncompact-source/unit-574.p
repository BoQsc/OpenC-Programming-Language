import system.text;

unsafe void sh28_hosted_file_address(ref IrContext context, ref NativeFunction function, usize instruction) {
    usize value = d_operand_value(context, instruction, 0);
    // Direct external calls may carry an address-valued borrow whose recorded
    // type is still File. Wrapper ref parameters carry a reference type. Both
    // represent the same existing resource storage, not a copied frame slot.
    native_value_address(context, function, value, 11);
}

unsafe void sh28_hosted_file_write(ref IrContext context, ref NativeFunction function, usize instruction, usize result) {
    sh28_hosted_file_write_emit(context, function, instruction, result, 0, false);
}

unsafe void sh28_hosted_file_write_emit(ref IrContext context, ref NativeFunction function, usize instruction, usize result, usize scratch_file, bool raw) {
    if scratch_file == 0 { sh28_hosted_file_address(context, function, instruction); }
    else { native_stack_address(function, scratch_file, 11); }
    x64_mov_r64_memory(function.code, 0, 11, 8);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize closed = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 0, 11, 0); x64_mov_memory_r64(function.code, 4, 640, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize null_handle = native_skip(function.code, 4);
    usize value = d_operand_value(context, instruction, 1);
    native_load(function, value, 0); x64_mov_memory_r64(function.code, 4, 648, 0);
    if raw { native_load(function, d_operand_value(context, instruction, 2), 0); }
    else { x64_mov_r64_memory(function.code, 0, 4, native_slot(function, value) + 8); }
    x64_mov_memory_r64(function.code, 4, 656, 0);
    usize loop = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 8, 4, 656);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize empty = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 1048576)); x64_cmp_r64_r64(function.code, 8, 11);
    usize small = native_skip(function.code, 6); x64_mov_r64_r64(function.code, 8, 11); native_skip_end(function.code, small);
    x64_mov_memory_r64(function.code, 4, 664, 8);
    x64_mov_r64_memory(function.code, 1, 4, 640); x64_mov_r64_memory(function.code, 2, 4, 648);
    native_stack_address(function, 672, 9);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 32, 0); x64_mov_memory_r64(function.code, 4, 672, 0);
    native_import(function, 14);
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize failed = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 0, 4, 672);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize no_progress = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 11, 4, 664); x64_cmp_r64_r64(function.code, 0, 11); usize overrun = native_skip(function.code, 7);
    x64_mov_r64_memory(function.code, 10, 4, 648); x64_add_r64_r64(function.code, 10, 0); x64_mov_memory_r64(function.code, 4, 648, 10);
    x64_mov_r64_memory(function.code, 10, 4, 656); x64_binary_r64_r64(function.code, 41, 10, 0); x64_mov_memory_r64(function.code, 4, 656, 10);
    usize again = native_jump(function.code);
    x64_patch_u32(function.code, again, cast(u32, cast(u64, 4294967296) - cast(u64, again + 4 - loop)));
    native_skip_end(function.code, empty); native_status_success(function, result); usize done = native_jump(function.code);
    native_skip_end(function.code, failed); native_skip_end(function.code, no_progress); native_skip_end(function.code, overrun);
    native_status_failure(function, result, ~cast(usize, 0) - 7); usize io_done = native_jump(function.code);
    native_skip_end(function.code, closed); native_skip_end(function.code, null_handle);
    native_status_failure(function, result, ~cast(usize, 0) - 9);
    native_skip_end(function.code, io_done); native_skip_end(function.code, done);
}

unsafe void sh28_hosted_file_read_all(ref IrContext context, ref NativeFunction function, usize instruction, usize result) {
    sh28_hosted_file_read_all_emit(context, function, instruction, result, 0, 0);
}

unsafe void sh28_hosted_file_read_all_emit(ref IrContext context, ref NativeFunction function, usize instruction, usize result, usize scratch_file, usize scratch_bytes) {
    if scratch_file == 0 { sh28_hosted_file_address(context, function, instruction); }
    else { native_stack_address(function, scratch_file, 11); }
    x64_mov_r64_memory(function.code, 0, 11, 8);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize closed = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 0, 11, 0); x64_mov_memory_r64(function.code, 4, 640, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize null_handle = native_skip(function.code, 4);
    x64_mov_r64_r64(function.code, 1, 0); native_stack_address(function, 736, 2);
    native_import(function, 18);
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize size_failed = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 0, 4, 736); x64_mov_r64_imm64(function.code, 11, cast(u64, 268435455));
    x64_cmp_r64_r64(function.code, 0, 11); usize over_limit = native_skip(function.code, 7);
    x64_mov_r64_memory(function.code, 1, 4, 640);
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0)); x64_mov_r64_imm64(function.code, 8, cast(u64, 0)); x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    native_import(function, 29);
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize seek_failed = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 8, 4, 736); x64_add_r64_imm8(function.code, 8, 1); native_heap_allocate_r8(function);
    x64_mov_memory_r64(function.code, 4, 720, 0); x64_mov_memory_r64(function.code, 4, 728, 0);
    x64_mov_r64_memory(function.code, 0, 4, 736); x64_mov_memory_r64(function.code, 4, 744, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); x64_mov_memory_r64(function.code, 4, 760, 0);
    usize loop = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 8, 4, 744);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize full = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 1048576)); x64_cmp_r64_r64(function.code, 8, 11);
    usize small = native_skip(function.code, 6); x64_mov_r64_r64(function.code, 8, 11); native_skip_end(function.code, small);
    x64_mov_memory_r64(function.code, 4, 768, 8);
    x64_mov_r64_memory(function.code, 1, 4, 640); x64_mov_r64_memory(function.code, 2, 4, 728); native_stack_address(function, 752, 9);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); x64_mov_memory_r64(function.code, 4, 752, 0); x64_mov_memory_r64(function.code, 4, 32, 0);
    native_import(function, 12);
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize read_failed = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 0, 4, 752);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize eof = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 11, 4, 768); x64_cmp_r64_r64(function.code, 0, 11); usize overrun = native_skip(function.code, 7);
    x64_mov_r64_memory(function.code, 10, 4, 728); x64_add_r64_r64(function.code, 10, 0); x64_mov_memory_r64(function.code, 4, 728, 10);
    x64_mov_r64_memory(function.code, 10, 4, 760); x64_add_r64_r64(function.code, 10, 0); x64_mov_memory_r64(function.code, 4, 760, 10);
    x64_mov_r64_memory(function.code, 10, 4, 744); x64_binary_r64_r64(function.code, 41, 10, 0); x64_mov_memory_r64(function.code, 4, 744, 10);
    usize again = native_jump(function.code);
    x64_patch_u32(function.code, again, cast(u32, cast(u64, 4294967296) - cast(u64, again + 4 - loop)));
    native_skip_end(function.code, full); native_skip_end(function.code, eof);
    x64_mov_r64_memory(function.code, 10, 4, 728); x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); native_runtime_store_byte(function, 10, 0);
    if scratch_bytes == 0 { native_output_address(context, function, d_operand_value(context, instruction, 1), 11); }
    else { native_stack_address(function, scratch_bytes, 11); }
    x64_mov_r64_memory(function.code, 0, 4, 720); x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_memory(function.code, 0, 4, 760); x64_mov_memory_r64(function.code, 11, 8, 0);
    native_status_success(function, result); usize done = native_jump(function.code);
    native_skip_end(function.code, read_failed); native_skip_end(function.code, overrun);
    x64_mov_r64_memory(function.code, 8, 4, 720); native_heap_free_r8(function);
    native_skip_end(function.code, size_failed); native_skip_end(function.code, seek_failed);
    native_status_failure(function, result, ~cast(usize, 0) - 7); usize io_done = native_jump(function.code);
    native_skip_end(function.code, over_limit); native_status_failure(function, result, ~cast(usize, 0) - 1); usize memory_done = native_jump(function.code);
    native_skip_end(function.code, closed); native_skip_end(function.code, null_handle);
    native_status_failure(function, result, ~cast(usize, 0) - 9);
    native_skip_end(function.code, memory_done); native_skip_end(function.code, io_done); native_skip_end(function.code, done);
}

unsafe void sh28_hosted_file_flush(ref IrContext context, ref NativeFunction function, usize instruction, usize result) {
    sh28_hosted_file_flush_emit(context, function, instruction, result, 0);
}

unsafe void sh28_hosted_file_flush_emit(ref IrContext context, ref NativeFunction function, usize instruction, usize result, usize scratch_file) {
    if scratch_file == 0 { sh28_hosted_file_address(context, function, instruction); }
    else { native_stack_address(function, scratch_file, 11); }
    x64_mov_r64_memory(function.code, 0, 11, 8);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize closed = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 0, 11, 0); x64_mov_memory_r64(function.code, 4, 640, 0);
    native_windows_dynamic_prepare(function, "kernel32.dll", "FlushFileBuffers");
    usize available = native_windows_dynamic_available(function);
    native_windows_dynamic_close(function); native_status_failure(function, result, ~cast(usize, 0) - 10); usize missing = native_jump(function.code);
    native_skip_end(function.code, available);
    x64_mov_r64_memory(function.code, 1, 4, 640); x64_mov_r64_memory(function.code, 0, 4, 608); x64_call_r64(function.code, 0);
    x64_mov_memory_r64(function.code, 4, 648, 0); native_windows_dynamic_close(function);
    x64_mov_r64_memory(function.code, 0, 4, 648);
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize failed = native_skip(function.code, 4);
    native_status_success(function, result); usize done = native_jump(function.code);
    native_skip_end(function.code, failed); native_status_failure(function, result, ~cast(usize, 0) - 7); usize io_done = native_jump(function.code);
    native_skip_end(function.code, closed); native_status_failure(function, result, ~cast(usize, 0) - 9);
    native_skip_end(function.code, io_done); native_skip_end(function.code, done); native_skip_end(function.code, missing);
}

unsafe void sh28_hosted_file_open(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, bool write) {
    sh28_hosted_file_open_emit(context, function, instruction, result, write, 0, false);
}

unsafe void sh28_hosted_file_open_emit(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, bool write, usize scratch_file, bool force_truncate) {
    usize path = d_operand_value(context, instruction, 0);
    x64_mov_r64_memory(function.code, 0, 4, native_slot(function, path) + 8);
    x64_mov_memory_r64(function.code, 4, 640, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 1048576));
    x64_cmp_r64_r64(function.code, 0, 11); usize too_long = native_skip(function.code, 7);
    native_load(function, path, 10); x64_mov_r64_r64(function.code, 9, 0);
    usize scan = function.code.bytes.length;
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 201);
    usize scanned = native_skip(function.code, 4);
    sh28_hosted_byte(function, 10, 0); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize nul = native_skip(function.code, 4);
    x64_add_r64_imm8(function.code, 10, 1); x64_alu_r64_imm8(function.code, 5, 9, 1);
    usize again = native_jump(function.code);
    x64_patch_u32(function.code, again, cast(u32, cast(u64, 4294967296) - cast(u64, again + 4 - scan)));
    native_skip_end(function.code, scanned);
    x64_mov_r64_memory(function.code, 0, 4, 640);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize empty = native_skip(function.code, 4);
    native_utf8_path(function, path);
    x64_mov_r64_memory(function.code, 1, 4, 504);
    usize access = 2147483648; usize share = 7; usize disposition = 3;
    if write { access = 1073741824; share = 0; disposition = 2; }
    x64_mov_r64_imm64(function.code, 2, cast(u64, access));
    x64_mov_r64_imm64(function.code, 8, cast(u64, share));
    x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    x64_mov_r64_imm64(function.code, 0, cast(u64, disposition));
    if write && !force_truncate {
        native_load(function, d_operand_value(context, instruction, 1), 10);
        x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 210);
        usize truncate = native_skip(function.code, 5);
        x64_mov_r64_imm64(function.code, 0, cast(u64, 4)); native_skip_end(function.code, truncate);
    }
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 128)); x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); x64_mov_memory_r64(function.code, 4, 48, 0);
    native_import(function, 1); x64_mov_memory_r64(function.code, 4, 656, 0);
    native_import(function, 6); x64_mov_memory_r64(function.code, 4, 664, 0);
    x64_mov_r64_memory(function.code, 8, 4, 504); native_heap_free_r8(function);
    x64_mov_r64_memory(function.code, 0, 4, 656);
    x64_mov_r64_imm64(function.code, 11, ~cast(u64, 0)); x64_cmp_r64_r64(function.code, 0, 11);
    usize failed = native_skip(function.code, 4);
    usize seek_failed = 0;
    if write && !force_truncate {
        native_load(function, d_operand_value(context, instruction, 1), 0);
        x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
        usize truncated = native_skip(function.code, 5);
        x64_mov_r64_memory(function.code, 1, 4, 656);
        x64_mov_r64_imm64(function.code, 2, cast(u64, 0)); x64_mov_r64_imm64(function.code, 8, cast(u64, 0));
        x64_mov_r64_imm64(function.code, 9, cast(u64, 2)); native_import(function, 29);
        x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
        usize sought = native_skip(function.code, 5);
        x64_mov_r64_memory(function.code, 1, 4, 656); native_import(function, 0);
        native_status_failure(function, result, ~cast(usize, 0) - 7); seek_failed = native_jump(function.code);
        native_skip_end(function.code, sought); native_skip_end(function.code, truncated);
    }
    usize output = 1; if write { output = 2; }
    if scratch_file == 0 { native_output_address(context, function, d_operand_value(context, instruction, output), 11); }
    else { native_stack_address(function, scratch_file, 11); }
    x64_mov_r64_memory(function.code, 0, 4, 656); x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1)); x64_mov_memory_r64(function.code, 11, 8, 0);
    native_status_success(function, result); usize done = native_jump(function.code);
    native_skip_end(function.code, failed);
    if !write {
        x64_mov_r64_memory(function.code, 0, 4, 664);
        x64_alu_r64_imm8(function.code, 7, 0, 2); usize not_found = native_skip(function.code, 4);
        x64_alu_r64_imm8(function.code, 7, 0, 3); usize no_parent = native_skip(function.code, 4);
        native_status_failure(function, result, ~cast(usize, 0) - 7); usize io_done = native_jump(function.code);
        native_skip_end(function.code, not_found); native_skip_end(function.code, no_parent);
        native_skip_end(function.code, empty);
        native_status_failure(function, result, ~cast(usize, 0) - 8); native_skip_end(function.code, io_done);
    } else {
        native_skip_end(function.code, empty); native_status_failure(function, result, ~cast(usize, 0) - 7);
    }
    usize error_done = native_jump(function.code);
    native_skip_end(function.code, too_long); native_skip_end(function.code, nul);
    native_status_failure(function, result, ~cast(usize, 0) - 9);
    native_skip_end(function.code, error_done); native_skip_end(function.code, done);
    if write && !force_truncate { native_skip_end(function.code, seek_failed); }
}

unsafe void sh28_hosted_file_path_read(ref IrContext context, ref NativeFunction function, usize instruction, usize result, bool raw) {
    sh28_hosted_file_open_emit(context, function, instruction, result, false, 832, false);
    x64_mov_r64_memory(function.code, 0, 4, native_slot(function, result));
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize open_failed = native_skip(function.code, 5);
    sh28_hosted_file_read_all_emit(context, function, instruction, result, 832, 864);
    x64_mov_r64_memory(function.code, 1, 4, 832); native_import(function, 0);
    x64_mov_r64_memory(function.code, 0, 4, native_slot(function, result));
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize read_failed = native_skip(function.code, 5);
    native_output_address(context, function, d_operand_value(context, instruction, 1), 11);
    x64_mov_r64_memory(function.code, 0, 4, 864); x64_mov_memory_r64(function.code, 11, 0, 0);
    if raw { native_output_address(context, function, d_operand_value(context, instruction, 2), 11); }
    else { x64_add_r64_imm8(function.code, 11, 8); }
    x64_mov_r64_memory(function.code, 0, 4, 872); x64_mov_memory_r64(function.code, 11, 0, 0);
    native_skip_end(function.code, read_failed); native_skip_end(function.code, open_failed);
}

unsafe void sh28_hosted_file_path_write(ref IrContext context, ref NativeFunction function, usize instruction, usize result) {
    sh28_hosted_file_open_emit(context, function, instruction, result, true, 832, true);
    x64_mov_r64_memory(function.code, 0, 4, native_slot(function, result));
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize open_failed = native_skip(function.code, 5);
    sh28_hosted_file_write_emit(context, function, instruction, result, 832, true);
    x64_mov_r64_memory(function.code, 0, 4, native_slot(function, result));
    x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize write_failed = native_skip(function.code, 5);
    sh28_hosted_file_flush_emit(context, function, instruction, result, 832);
    native_skip_end(function.code, write_failed);
    x64_mov_r64_memory(function.code, 1, 4, 832); native_import(function, 0);
    native_skip_end(function.code, open_failed);
}

unsafe bool sh28_hosted_file_runtime(ref IrContext context, ref DCompilerCallSpan call,
    ref NativeFunction function, usize instruction, usize result) {
    text name = project_slice(call.source, call.start, call.length);
    if name == "oc_file_read_bytes" || name == "oc_file_read_bytes_raw" {
        usize expected = 2; if name == "oc_file_read_bytes_raw" { expected = 3; }
        if d_operand_count(context, instruction) != expected { function.code.ok = false; return true; }
        sh28_hosted_file_path_read(context, function, instruction, result, name == "oc_file_read_bytes_raw"); return true;
    }
    if name == "oc_file_write_bytes" {
        if d_operand_count(context, instruction) != 3 { function.code.ok = false; return true; }
        sh28_hosted_file_path_write(context, function, instruction, result); return true;
    }
    if name == "oc_file_close" {
        if d_operand_count(context, instruction) != 1 { function.code.ok = false; return true; }
        sh28_hosted_file_address(context, function, instruction);
        x64_mov_r64_memory(function.code, 0, 11, 8);
        x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); usize closed = native_skip(function.code, 4);
        x64_mov_r64_memory(function.code, 1, 11, 0); native_import(function, 0); native_skip_end(function.code, closed); return true;
    }
    if name == "oc_file_read_all" || name == "oc_file_write_all" || name == "oc_file_flush" {
        usize expected = 2; if name == "oc_file_flush" { expected = 1; }
        if d_operand_count(context, instruction) != expected { function.code.ok = false; return true; }
        if name == "oc_file_read_all" { sh28_hosted_file_read_all(context, function, instruction, result); }
        else if name == "oc_file_write_all" { sh28_hosted_file_write(context, function, instruction, result); }
        else { sh28_hosted_file_flush(context, function, instruction, result); }
        return true;
    }
    if name == "oc_file_open_read" || name == "oc_file_open_write" {
        usize expected = 2; if name == "oc_file_open_write" { expected = 3; }
        if d_operand_count(context, instruction) != expected { function.code.ok = false; return true; }
        sh28_hosted_file_open(context, function, instruction, result, name == "oc_file_open_write"); return true;
    }
    return false;
}
