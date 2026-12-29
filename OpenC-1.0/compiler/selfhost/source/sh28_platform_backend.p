import system.text;

unsafe bool sh28_native_call_immediate(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    NativeCompilerConstant count = native_compiler_immediate(function, d_operand_value(context, instruction, 2));
    if !count.found || count.value > 16 { return false; }
    native_load(function, d_operand_value(context, instruction, 0), 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    native_require(function.code, 5);
    x64_mov_memory_r64(function.code, 4, 600, 0);
    native_load(function, d_operand_value(context, instruction, 1), 10);
    usize argument = 4;
    while argument < 16 {
        if argument < count.value { x64_mov_r64_memory(function.code, 0, 10, argument * 8); }
        else { x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); }
        x64_mov_memory_r64(function.code, 4, 32 + (argument - 4) * 8, 0);
        argument = argument + 1;
    }
    argument = 0;
    while argument < 4 {
        usize target_register = 1;
        if argument == 1 { target_register = 2; }
        if argument == 2 { target_register = 8; }
        if argument == 3 { target_register = 9; }
        if argument < count.value { x64_mov_r64_memory(function.code, target_register, 10, argument * 8); }
        else { x64_mov_r64_imm64(function.code, target_register, cast(u64, 0)); }
        argument = argument + 1;
    }
    x64_mov_r64_memory(function.code, 0, 4, 600);
    x64_call_r64(function.code, 0);
    native_store(function, result, 0); return true;
}

unsafe void sh28_native_call_emit(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    if sh28_native_call_immediate(context, function, instruction, result) { return; }
    native_load(function, d_operand_value(context, instruction, 0), 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    native_require(function.code, 5);
    x64_mov_memory_r64(function.code, 4, 600, 0);
    native_load(function, d_operand_value(context, instruction, 1), 0);
    x64_mov_memory_r64(function.code, 4, 608, 0);
    native_load(function, d_operand_value(context, instruction, 2), 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 16));
    x64_cmp_r64_r64(function.code, 0, 11);
    native_require(function.code, 6);
    x64_mov_memory_r64(function.code, 4, 616, 0);
    usize argument = 0;
    while argument < 16 {
        x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
        x64_mov_r64_memory(function.code, 10, 4, 616);
        x64_mov_r64_imm64(function.code, 11, cast(u64, argument));
        x64_cmp_r64_r64(function.code, 10, 11);
        usize absent = native_skip(function.code, 6);
        x64_mov_r64_memory(function.code, 10, 4, 608);
        x64_mov_r64_memory(function.code, 0, 10, argument * 8);
        native_skip_end(function.code, absent);
        // Stage arguments separately from the callee's outgoing stack area.
        x64_mov_memory_r64(function.code, 4, 640 + argument * 8, 0);
        argument = argument + 1;
    }
    argument = 4;
    while argument < 16 {
        x64_mov_r64_memory(function.code, 0, 4, 640 + argument * 8);
        x64_mov_memory_r64(function.code, 4, 32 + (argument - 4) * 8, 0);
        argument = argument + 1;
    }
    x64_mov_r64_memory(function.code, 1, 4, 640);
    x64_mov_r64_memory(function.code, 2, 4, 648);
    x64_mov_r64_memory(function.code, 8, 4, 656);
    x64_mov_r64_memory(function.code, 9, 4, 664);
    x64_mov_r64_memory(function.code, 0, 4, 600);
    x64_call_r64(function.code, 0);
    native_store(function, result, 0);
}

unsafe void sh28_native_read_byte_emit(ref NativeFunction function, usize result) {
    x64_mov_r64_imm64(function.code, 1, pe32_u64_minus_eleven() + cast(u64, 1));
    native_import(function, 8);
    x64_mov_r64_r64(function.code, 1, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 632, 0);
    x64_mov_memory_r64(function.code, 4, 640, 0);
    native_stack_address(function, 640, 2);
    x64_mov_r64_imm64(function.code, 8, cast(u64, 1));
    native_stack_address(function, 632, 9);
    x64_mov_memory_r64(function.code, 4, 32, 0);
    native_import(function, 12);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize failed = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 0, 4, 632);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 1));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize eof = native_skip(function.code, 5);
    x64_mov_r64_memory(function.code, 0, 4, 640);
    usize complete = native_jump(function.code);
    native_skip_end(function.code, failed);
    native_skip_end(function.code, eof);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 256));
    native_skip_end(function.code, complete);
    native_store(function, result, 0);
}

unsafe void sh28_native_terminal_emit(ref NativeFunction function, usize result) {
    x64_mov_r64_imm64(function.code, 1, pe32_u64_minus_eleven() + cast(u64, 1));
    native_import(function, 8);
    x64_mov_memory_r64(function.code, 4, 624, 0);
    native_windows_dynamic_prepare(function, "kernel32.dll", "GetConsoleMode");
    x64_mov_r64_memory(function.code, 1, 4, 624);
    native_stack_address(function, 632, 2);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize unavailable = native_skip(function.code, 4);
    x64_call_r64(function.code, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize missing = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
    usize complete = native_jump(function.code);
    native_skip_end(function.code, unavailable);
    native_skip_end(function.code, missing);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    native_skip_end(function.code, complete);
    native_store(function, result, 0);
    native_windows_dynamic_close(function);
}

unsafe bool sh28_native_intrinsic(ref IrContext context, ref DCompilerCallSpan call_span,
    ref NativeFunction function, usize instruction, usize result) {
    if native_compiler_span_is(call_span, "sh28_platform_word") ||
        native_compiler_span_is(call_span, "sh28_platform_pointer") {
        if d_operand_count(context, instruction) != 1 { function.code.ok = false; return true; }
        native_load(function, d_operand_value(context, instruction, 0), 0);
        native_store(function, result, 0); return true;
    }
    if native_compiler_span_is(call_span, "sh39_native_pool_phase_address") {
        if d_operand_count(context, instruction) != 1 { function.code.ok = false; return true; }
        native_load(function, d_operand_value(context, instruction, 0), 10);
        text[5] names = {"resolution_parse_sources_parallel", "flow_validate_project_parallel", "c_emit_native_sources_chunked", "native_object_cache_write_image", "native_frontend_begin_identity"};
        usize[5] completed = {0, 0, 0, 0, 0}; usize index = 0;
        while index < 5 {
            usize symbol = native_compiler_named_function(context, names[index]);
            if symbol >= context.symbols.length { function.code.ok = false; return true; }
            x64_mov_r64_imm64(function.code, 11, cast(u64, index));
            x64_cmp_r64_r64(function.code, 10, 11); usize absent = native_skip(function.code, 5);
            native_symbol_address(function, symbol, 0); completed[index] = native_jump(function.code);
            native_skip_end(function.code, absent); index = index + 1;
        }
        x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); index = 0;
        while index < 5 { native_skip_end(function.code, completed[index]); index = index + 1; }
        native_store(function, result, 0); return true;
    }
    if native_compiler_span_is(call_span, "sh28_platform_call") {
        if d_operand_count(context, instruction) != 3 { function.code.ok = false; return true; }
        sh28_native_call_emit(context, function, instruction, result); return true;
    }
    if native_compiler_span_is(call_span, "sh28_platform_read_byte") {
        if d_operand_count(context, instruction) != 0 { function.code.ok = false; return true; }
        sh28_native_read_byte_emit(function, result); return true;
    }
    if native_compiler_span_is(call_span, "sh28_platform_is_terminal") {
        if d_operand_count(context, instruction) != 0 { function.code.ok = false; return true; }
        sh28_native_terminal_emit(function, result); return true;
    }
    bool gui_callback = native_compiler_span_is(call_span, "sh28_gui_callback_address");
    bool dialog_callback = native_compiler_span_is(call_span, "sh39_hosted_windows_dialog_address");
    if native_compiler_span_is(call_span,"sh28_gui_cached_context") {
        if d_operand_count(context,instruction)!=1 {function.code.ok=false;return true;}
        native_cache_prepare_address(function,120,"user32.dll","GetPropW");
        x64_mov_r64_memory(function.code,0,4,608);x64_mov_r64_imm64(function.code,11,cast(u64,1));x64_cmp_r64_r64(function.code,0,11);
        usize unavailable=native_skip(function.code,4);
        native_load(function,d_operand_value(context,instruction,0),1);native_constant_ascii(function,"OpenC.Context.v1",true,2);x64_call_r64(function.code,0);
        usize complete=native_jump(function.code);native_skip_end(function.code,unavailable);x64_mov_r64_imm64(function.code,0,cast(u64,0));native_skip_end(function.code,complete);
        native_store(function,result,0);return true;
    }
    if gui_callback || dialog_callback || native_compiler_span_is(call_span, "sh28_terminal_callback_address") {
        if d_operand_count(context, instruction) != 0 { function.code.ok = false; return true; }
        text callback_name = "sh28_terminal_control_proc";
        if gui_callback { callback_name = "sh28_gui_window_proc"; }
        if dialog_callback { callback_name = "sh39_hosted_windows_dialog_callback"; }
        usize callback = native_compiler_named_function(context, callback_name);
        if callback >= context.symbols.length { function.code.ok = false; return true; }
        native_symbol_address(function, callback, 0);
        native_store(function, result, 0); return true;
    }
    return false;
}
