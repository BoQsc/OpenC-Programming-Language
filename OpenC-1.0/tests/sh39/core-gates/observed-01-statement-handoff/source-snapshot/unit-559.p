import system.text;

// First-party Win64 emission for the embedded friendly Windows modules.
// Integrate sh28_windows_runtime before native_runtime_call's detail_kind == 3
// allowlist. No source runtime DLL, CRT, or private platform probe is required.
// Scratch: 600/608 loader; 640 input, 648 count, 656 owned output, 664 count,
// 672 Win32 error; 696 temporary wide buffer; 720/728 saved loader state.
// All storage stays below the native frame's 1024-byte scope area. Allocation
// and release use the same header/accounting ABI as system.memory.

unsafe usize sh28_windows_zero(ref NativeFunction function) {
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133);
    x64_emit_u8(function.code, 192);
    return native_skip(function.code, 4);
}

unsafe void sh28_windows_word(ref NativeFunction function, usize slot, usize value) {
    x64_mov_r64_imm64(function.code, 0, cast(u64, value));
    x64_mov_memory_r64(function.code, 4, slot, 0);
}

unsafe void sh28_windows_symbol(ref NativeFunction function, text name) {
    x64_mov_r64_memory(function.code, 1, 4, 600);
    native_constant_ascii(function, name, false, 2);
    native_import(function, 20);
    x64_mov_memory_r64(function.code, 4, 608, 0);
}

unsafe void sh28_windows_error_status(ref NativeFunction function, usize result) {
    // Error has been saved before cleanup calls can replace GetLastError.
    native_status_success(function, result);
    x64_mov_r64_memory(function.code, 0, 4, 672);
    native_store(function, result, 0);
}

unsafe void sh28_windows_conversion_call(ref NativeFunction function,
    bool encode, bool output) {
    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    usize flags = 128;
    if encode { flags = 8; }
    x64_mov_r64_imm64(function.code, 2, cast(u64, flags));
    x64_mov_r64_memory(function.code, 8, 4, 640);
    x64_mov_r64_memory(function.code, 9, 4, 648);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    if output {
        x64_mov_r64_memory(function.code, 0, 4, 656);
        x64_mov_memory_r64(function.code, 4, 32, 0);
        x64_mov_r64_memory(function.code, 0, 4, 664);
        x64_mov_memory_r64(function.code, 4, 40, 0);
    }
    usize api = 13;
    if encode { api = 15; }
    native_import(function, api);
}

unsafe void sh28_windows_convert(ref NativeFunction function, bool encode) {
    // Strict conversion of an explicit length; embedded NUL is data. Empty
    // input has its own owned, terminated buffer (Win32 rejects zero counts).
    sh28_windows_word(function, 656, 0);
    sh28_windows_word(function, 664, 0);
    sh28_windows_word(function, 672, 87);
    x64_mov_r64_memory(function.code, 0, 4, 648);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 2147483647));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize too_long = native_skip(function.code, 7);
    usize empty = sh28_windows_zero(function);
    x64_mov_r64_memory(function.code, 0, 4, 640);
    usize null_input = sh28_windows_zero(function);
    sh28_windows_conversion_call(function, encode, false);
    usize query_failed = sh28_windows_zero(function);
    x64_mov_memory_r64(function.code, 4, 664, 0);
    sh28_windows_word(function, 672, 8);
    x64_mov_r64_memory(function.code, 0, 4, 664);
    usize maximum = 268435448;
    if encode { maximum = 134217724; }
    x64_mov_r64_imm64(function.code, 11, cast(u64, maximum));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize too_large = native_skip(function.code, 7);
    native_skip_end(function.code, empty);
    x64_mov_r64_memory(function.code, 8, 4, 664);
    if encode { x64_add_r64_r64(function.code, 8, 8); }
    // Extra zeroed bytes provide the one/two-byte terminator, even for empty.
    x64_add_r64_imm8(function.code, 8, 8);
    native_heap_allocate_r8(function);
    x64_mov_memory_r64(function.code, 4, 656, 0);
    sh28_windows_word(function, 672, 0);
    x64_mov_r64_memory(function.code, 0, 4, 648);
    usize empty_done = sh28_windows_zero(function);
    sh28_windows_conversion_call(function, encode, true);
    x64_mov_r64_memory(function.code, 11, 4, 664);
    x64_cmp_r64_r64(function.code, 0, 11);
    usize converted = native_skip(function.code, 4);
    native_import(function, 6);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    x64_mov_r64_memory(function.code, 8, 4, 656);
    native_heap_free_r8(function);
    sh28_windows_word(function, 656, 0);
    usize failed_done = native_jump(function.code);
    native_skip_end(function.code, query_failed);
    native_import(function, 6);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    native_skip_end(function.code, too_long);
    native_skip_end(function.code, null_input);
    native_skip_end(function.code, too_large);
    native_skip_end(function.code, empty_done);
    native_skip_end(function.code, converted);
    native_skip_end(function.code, failed_done);
}

unsafe void sh28_windows_publish(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, usize data_argument, usize length_argument) {
    sh28_windows_error_status(function, result);
    x64_mov_r64_memory(function.code, 0, 4, 672);
    usize success = sh28_windows_zero(function);
    usize done = native_jump(function.code);
    native_skip_end(function.code, success);
    native_output_address(context, function, d_operand_value(context, instruction, data_argument), 11);
    x64_mov_r64_memory(function.code, 0, 4, 656);
    x64_mov_memory_r64(function.code, 11, 0, 0);
    native_output_address(context, function, d_operand_value(context, instruction, length_argument), 11);
    x64_mov_r64_memory(function.code, 0, 4, 664);
    x64_mov_memory_r64(function.code, 11, 0, 0);
    native_skip_end(function.code, done);
}

unsafe void sh28_windows_encoding(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, bool encode) {
    native_load(function, d_operand_value(context, instruction, 0), 0);
    x64_mov_memory_r64(function.code, 4, 640, 0);
    if encode {
        usize value = d_operand_value(context, instruction, 0);
        x64_mov_r64_memory(function.code, 0, 4, native_slot(function, value) + 8);
    } else { native_load(function, d_operand_value(context, instruction, 1), 0); }
    x64_mov_memory_r64(function.code, 4, 648, 0);
    sh28_windows_convert(function, encode);
    usize data_argument = 2;
    if encode { data_argument = 1; }
    sh28_windows_publish(context, function, instruction, result, data_argument, data_argument + 1);
}

unsafe void sh28_windows_format(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, "kernel32.dll", "FormatMessageW");
    usize missing = sh28_windows_zero(function);
    sh28_windows_word(function, 696, 0);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 4864));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    native_load(function, d_operand_value(context, instruction, 0), 8);
    x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    native_stack_address(function, 696, 0);
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_call_r64(function.code, 0);
    x64_mov_memory_r64(function.code, 4, 648, 0);
    usize failed = sh28_windows_zero(function);
    x64_mov_r64_memory(function.code, 0, 4, 696);
    x64_mov_memory_r64(function.code, 4, 640, 0);
    // Match the source runtime: remove only trailing CR/LF, not other spaces.
    usize trim = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 0, 4, 648);
    usize trimmed_empty = sh28_windows_zero(function);
    x64_alu_r64_imm8(function.code, 5, 0, 1);
    x64_mov_r64_r64(function.code, 10, 0);
    x64_add_r64_r64(function.code, 0, 0);
    x64_mov_r64_memory(function.code, 11, 4, 640);
    x64_add_r64_r64(function.code, 11, 0);
    x64_emit_u8(function.code, 65); x64_emit_u8(function.code, 15);
    x64_emit_u8(function.code, 183); x64_emit_u8(function.code, 3);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 13));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize cr = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 10));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize trimmed = native_skip(function.code, 5);
    native_skip_end(function.code, cr);
    x64_mov_memory_r64(function.code, 4, 648, 10);
    usize repeat = native_jump(function.code);
    x64_patch_u32(function.code, repeat, cast(u32, cast(u64, 4294967296) -
        cast(u64, repeat + 4 - trim)));
    native_skip_end(function.code, trimmed);
    native_skip_end(function.code, trimmed_empty);
    sh28_windows_convert(function, false);
    x64_mov_r64_memory(function.code, 1, 4, 696);
    native_import(function, 21);
    sh28_windows_publish(context, function, instruction, result, 1, 2);
    usize complete = native_jump(function.code);
    native_skip_end(function.code, failed);
    native_import(function, 6);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    sh28_windows_error_status(function, result);
    native_skip_end(function.code, complete);
    native_skip_end(function.code, missing);
    native_windows_dynamic_close(function);
}

unsafe void sh28_windows_simple(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, bool desktop) {
    if desktop { native_status_failure(function, result, 1); }
    else {
        x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
        native_store(function, result, 0);
    }
    text symbol = "IsWindow";
    if desktop { symbol = "GetDesktopWindow"; }
    native_windows_dynamic_prepare(function, "user32.dll", symbol);
    usize missing = sh28_windows_zero(function);
    if !desktop { native_load(function, d_operand_value(context, instruction, 0), 1); }
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_call_r64(function.code, 0);
    usize failed = sh28_windows_zero(function);
    if desktop {
        native_output_address(context, function, d_operand_value(context, instruction, 0), 11);
        x64_mov_memory_r64(function.code, 11, 0, 0);
        native_status_success(function, result);
    } else {
        x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
        native_store(function, result, 0);
    }
    native_skip_end(function.code, failed);
    native_skip_end(function.code, missing);
    native_windows_dynamic_close(function);
}

unsafe void sh28_windows_clear_error(ref NativeFunction function) {
    x64_mov_r64_memory(function.code, 0, 4, 600);
    x64_mov_memory_r64(function.code, 4, 720, 0);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_mov_memory_r64(function.code, 4, 728, 0);
    native_windows_dynamic_prepare(function, "kernel32.dll", "SetLastError");
    usize missing = sh28_windows_zero(function);
    // Release the loader reference before clearing the error.
    native_windows_dynamic_close(function);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 0));
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_call_r64(function.code, 0);
    usize complete = native_jump(function.code);
    native_skip_end(function.code, missing);
    native_windows_dynamic_close(function);
    native_skip_end(function.code, complete);
    x64_mov_r64_memory(function.code, 0, 4, 720);
    x64_mov_memory_r64(function.code, 4, 600, 0);
    x64_mov_r64_memory(function.code, 0, 4, 728);
    x64_mov_memory_r64(function.code, 4, 608, 0);
}

unsafe void sh28_windows_title(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 1400);
    native_windows_dynamic_prepare(function, "user32.dll", "IsWindow");
    usize missing_valid = sh28_windows_zero(function);
    native_load(function, d_operand_value(context, instruction, 0), 1);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_call_r64(function.code, 0);
    usize invalid = sh28_windows_zero(function);
    sh28_windows_symbol(function, "GetWindowTextLengthW");
    usize missing_length = sh28_windows_zero(function);
    sh28_windows_clear_error(function);
    native_load(function, d_operand_value(context, instruction, 0), 1);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_call_r64(function.code, 0);
    x64_mov_memory_r64(function.code, 4, 688, 0);
    native_import(function, 6);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    sh28_windows_error_status(function, result);
    x64_mov_r64_memory(function.code, 0, 4, 672);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 0));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize length_failed = native_skip(function.code, 5);
    native_status_failure(function, result, 8);
    x64_mov_r64_memory(function.code, 8, 4, 688);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 134217724));
    x64_cmp_r64_r64(function.code, 8, 11);
    usize too_large = native_skip(function.code, 7);
    x64_add_r64_r64(function.code, 8, 8);
    x64_add_r64_imm8(function.code, 8, 8);
    native_heap_allocate_r8(function);
    x64_mov_memory_r64(function.code, 4, 696, 0);
    sh28_windows_symbol(function, "GetWindowTextW");
    native_status_failure(function, result, 127);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    usize missing_text = sh28_windows_zero(function);
    sh28_windows_clear_error(function);
    native_load(function, d_operand_value(context, instruction, 0), 1);
    x64_mov_r64_memory(function.code, 2, 4, 696);
    x64_mov_r64_memory(function.code, 8, 4, 688);
    x64_add_r64_imm8(function.code, 8, 1);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_call_r64(function.code, 0);
    x64_mov_memory_r64(function.code, 4, 648, 0);
    native_import(function, 6);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    sh28_windows_error_status(function, result);
    x64_mov_r64_memory(function.code, 0, 4, 672);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 0));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize read_failed = native_skip(function.code, 5);
    x64_mov_r64_memory(function.code, 0, 4, 696);
    x64_mov_memory_r64(function.code, 4, 640, 0);
    sh28_windows_convert(function, false);
    sh28_windows_publish(context, function, instruction, result, 1, 2);
    native_skip_end(function.code, read_failed);
    native_skip_end(function.code, missing_text);
    x64_mov_r64_memory(function.code, 8, 4, 696);
    native_heap_free_r8(function);
    native_skip_end(function.code, too_large);
    native_skip_end(function.code, length_failed);
    native_skip_end(function.code, invalid);
    native_skip_end(function.code, missing_length);
    native_skip_end(function.code, missing_valid);
    native_windows_dynamic_close(function);
}

unsafe void sh28_windows_message(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, "user32.dll", "MessageBoxW");
    usize missing = sh28_windows_zero(function);
    native_load(function, d_operand_value(context, instruction, 0), 1);
    native_load(function, d_operand_value(context, instruction, 1), 2);
    native_load(function, d_operand_value(context, instruction, 2), 8);
    native_load(function, d_operand_value(context, instruction, 3), 9);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_call_r64(function.code, 0);
    usize failed = sh28_windows_zero(function);
    native_output_address(context, function, d_operand_value(context, instruction, 4), 11);
    // selection is i32; an eight-byte store would corrupt adjacent storage.
    x64_emit_rex(function.code, false, 0, 0, 11);
    x64_emit_u8(function.code, 137);
    x64_emit_memory_modrm(function.code, 0, 11, 0);
    native_status_success(function, result);
    usize complete = native_jump(function.code);
    native_skip_end(function.code, failed);
    native_import(function, 6);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    sh28_windows_error_status(function, result);
    native_skip_end(function.code, complete);
    native_skip_end(function.code, missing);
    native_windows_dynamic_close(function);
}

unsafe bool sh28_windows_runtime(ref IrContext context, ref DCompilerCallSpan call_span,
    ref NativeFunction function, usize instruction, usize result) {
    usize kind = 0;
    usize count = 0;
    if native_runtime_name(call_span, "win_foundation_encode_runtime", "ocw_utf16_encode") { kind = 1; count = 3; }
    else if native_runtime_name(call_span, "win_foundation_decode_runtime", "ocw_utf16_decode") { kind = 2; count = 4; }
    else if native_runtime_name(call_span, "win_foundation_free_runtime", "ocw_buffer_free") { kind = 3; count = 1; }
    else if native_runtime_name(call_span, "win_foundation_last_error_runtime", "ocw_last_error") { kind = 4; count = 0; }
    else if native_runtime_name(call_span, "win_foundation_format_error_runtime", "ocw_format_error") { kind = 5; count = 3; }
    else if native_runtime_name(call_span, "win_foundation_view_runtime", "ocw_text_view") { kind = 6; count = 2; }
    else if native_runtime_name(call_span, "win_window_desktop_runtime", "ocw_window_desktop") { kind = 7; count = 1; }
    else if native_runtime_name(call_span, "win_window_valid_runtime", "ocw_window_valid") { kind = 8; count = 1; }
    else if native_runtime_name(call_span, "win_window_title_runtime", "ocw_window_title") { kind = 9; count = 3; }
    else if native_runtime_name(call_span, "win_window_message_runtime", "ocw_message_box") { kind = 10; count = 5; }
    else { return sh28_windows_compat_runtime(context, call_span, function, instruction, result); }
    if d_operand_count(context, instruction) != count { function.code.ok = false; return true; }
    if kind == 1 || kind == 2 { sh28_windows_encoding(context, function, instruction, result, kind == 1); }
    else if kind == 3 {
        native_load(function, d_operand_value(context, instruction, 0), 8);
        native_heap_free_r8(function);
    } else if kind == 4 { native_import(function, 6); native_store(function, result, 0); }
    else if kind == 5 { sh28_windows_format(context, function, instruction, result); }
    else if kind == 6 {
        native_load(function, d_operand_value(context, instruction, 0), 0);
        native_store(function, result, 0);
        native_load(function, d_operand_value(context, instruction, 1), 0);
        x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 0);
    } else if kind == 7 || kind == 8 { sh28_windows_simple(context, function, instruction, result, kind == 7); }
    else if kind == 9 { sh28_windows_title(context, function, instruction, result); }
    else if kind == 10 { sh28_windows_message(context, function, instruction, result); }
    return true;
}
