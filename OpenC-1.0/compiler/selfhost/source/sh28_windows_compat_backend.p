import system.text;

// Friendly Windows ABI leaves used by the complete SH-18 native fixture.
// These emit Win64 calls; they do not compile C or link a CRT/provider DLL.
// Dynamic loader state: 600/608. Status: 672/680. Owned temporaries: 800.
// Startup/PI scratch: 832..967. Nothing persists in frame scratch across calls.
unsafe void sh28_wc_arg(ref IrContext context, ref NativeFunction function,
    usize instruction, usize argument, usize reg) {
    native_load(function, d_operand_value(context, instruction, argument), reg);
}

unsafe void sh28_wc_out(ref IrContext context, ref NativeFunction function,
    usize instruction, usize argument, usize reg, usize width) {
    native_output_address(context, function, d_operand_value(context, instruction, argument), 11);
    if width == 8 { x64_mov_memory_r64(function.code, 11, 0, reg); }
    else {
        x64_emit_rex(function.code, false, reg, 0, 11);
        usize opcode = 137; if width == 1 { opcode = 136; }
        x64_emit_u8(function.code, opcode); x64_emit_memory_modrm(function.code, reg, 11, 0);
    }
}

unsafe void sh28_wc_call(ref NativeFunction function) {
    x64_mov_r64_memory(function.code, 0, 4, 608); x64_call_r64(function.code, 0);
}

unsafe void sh28_wc_error(ref NativeFunction function, usize result) {
    native_import(function, 6);
    usize nonzero = sh28_windows_zero(function);
    usize done = native_jump(function.code);
    native_skip_end(function.code, nonzero);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
    native_skip_end(function.code, done);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    sh28_windows_error_status(function, result);
}

unsafe void sh28_wc_bool_result(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, usize output, usize width) {
    x64_mov_memory_r64(function.code, 4, 680, 0);
    usize failed = sh28_windows_zero(function);
    if output != 99 {
        sh28_wc_out(context, function, instruction, output, 0, width);
    }
    native_status_success(function, result); usize done = native_jump(function.code);
    native_skip_end(function.code, failed); sh28_wc_error(function, result);
    native_skip_end(function.code, done);
}

// R10=terminated UTF-16 input, R9=length on exit. Bound every terminator scan.
unsafe void sh28_wc_wide_length(ref NativeFunction function, usize maximum) {
    x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    usize loop = function.code.bytes.length;
    x64_mov_r64_imm64(function.code, 11, cast(u64, maximum));
    x64_cmp_r64_r64(function.code, 9, 11); native_require(function.code, 2);
    x64_emit_rex(function.code, false, 0, 0, 10); x64_emit_u8(function.code, 15);
    x64_emit_u8(function.code, 183); x64_emit_memory_modrm(function.code, 0, 10, 0);
    usize finished = sh28_windows_zero(function);
    x64_add_r64_imm8(function.code, 9, 1); x64_add_r64_imm8(function.code, 10, 2);
    usize again = native_jump(function.code);
    x64_patch_u32(function.code, again, cast(u32, cast(u64, 4294967296) - cast(u64, again + 4 - loop)));
    native_skip_end(function.code, finished);
}

unsafe bool sh28_wc_simple(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, text name) {
    text library = "kernel32.dll"; text symbol = "";
    usize count = 1; usize output = 99; usize mode = 1;
    // mode: 0 void, 1 BOOL/status, 2 returned handle/status, 3 scalar.
    if name == "ocw_close_handle" { symbol = "CloseHandle"; mode = 0; }
    else if name == "ocw_file_flush" { symbol = "FlushFileBuffers"; }
    else if name == "ocw_file_remove" { symbol = "DeleteFileW"; }
    else if name == "ocw_heap_create" { symbol = "HeapCreate"; output = 0; mode = 2; }
    else if name == "ocw_process_heap" { symbol = "GetProcessHeap"; count = 0; mode = 3; }
    else if name == "ocw_heap_allocate" { symbol = "HeapAlloc"; count = 3; output = 2; mode = 2; }
    else if name == "ocw_heap_resize" { symbol = "HeapReAlloc"; count = 4; output = 3; mode = 2; }
    else if name == "ocw_heap_free" { symbol = "HeapFree"; count = 2; mode = 0; }
    else if name == "ocw_heap_destroy" { symbol = "HeapDestroy"; mode = 0; }
    else if name == "ocw_event_create" { symbol = "CreateEventW"; count = 3; output = 2; mode = 2; }
    else if name == "ocw_event_set" { symbol = "SetEvent"; }
    else if name == "ocw_sleep" { symbol = "Sleep"; mode = 0; }
    else if name == "ocw_current_thread_id" { symbol = "GetCurrentThreadId"; count = 0; mode = 3; }
    else if name == "ocw_process_exit_code" { symbol = "GetExitCodeProcess"; count = 2; }
    else if name == "ocw_dc_acquire" { library = "user32.dll"; symbol = "GetDC"; count = 2; output = 1; mode = 2; }
    else if name == "ocw_dc_release" { library = "user32.dll"; symbol = "ReleaseDC"; count = 2; mode = 0; }
    else if name == "ocw_brush_create" { library = "gdi32.dll"; symbol = "CreateSolidBrush"; count = 2; output = 1; mode = 2; }
    else if name == "ocw_gdi_delete" { library = "gdi32.dll"; symbol = "DeleteObject"; mode = 0; }
    else if name == "ocw_registry_close" { library = "advapi32.dll"; symbol = "RegCloseKey"; mode = 0; }
    else { return false; }
    if d_operand_count(context, instruction) != count { function.code.ok = false; return true; }
    if mode == 1 || mode == 2 { native_status_failure(function, result, 127); }
    native_windows_dynamic_prepare(function, library, symbol);
    usize missing = sh28_windows_zero(function);
    if symbol == "HeapCreate" {
        x64_mov_r64_imm64(function.code, 1, cast(u64, 0));
        x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
        x64_mov_r64_imm64(function.code, 8, cast(u64, 0));
    } else if symbol == "HeapAlloc" || symbol == "HeapReAlloc" {
        sh28_wc_arg(context, function, instruction, 0, 1);
        x64_mov_r64_imm64(function.code, 2, cast(u64, 8));
        usize length_reg = 8; usize length_arg = 1;
        if symbol == "HeapReAlloc" { sh28_wc_arg(context, function, instruction, 1, 8); length_reg = 9; length_arg = 2; }
        sh28_wc_arg(context, function, instruction, length_arg, 0);
        usize empty = sh28_windows_zero(function); usize sized = native_jump(function.code);
        native_skip_end(function.code, empty); x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
        native_skip_end(function.code, sized); x64_mov_r64_r64(function.code, length_reg, 0);
    } else if symbol == "HeapFree" {
        sh28_wc_arg(context, function, instruction, 0, 1);
        x64_mov_r64_imm64(function.code, 2, cast(u64, 0)); sh28_wc_arg(context, function, instruction, 1, 8);
    } else if symbol == "CreateEventW" {
        x64_mov_r64_imm64(function.code, 1, cast(u64, 0));
        sh28_wc_arg(context, function, instruction, 0, 2); sh28_wc_arg(context, function, instruction, 1, 8);
        x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    } else if symbol == "GetExitCodeProcess" {
        native_output_address(context, function, d_operand_value(context, instruction, 1), 2);
        sh28_wc_arg(context, function, instruction, 0, 1);
    } else {
        if count > 0 { sh28_wc_arg(context, function, instruction, 0, 1); }
        if count > 1 && output != 1 { sh28_wc_arg(context, function, instruction, 1, 2); }
    }
    sh28_wc_call(function);
    if mode == 3 { native_store(function, result, 0); }
    else if mode != 0 { sh28_wc_bool_result(context, function, instruction, result, output, 8); }
    native_skip_end(function.code, missing); native_windows_dynamic_close(function); return true;
}

unsafe void sh28_wc_file_open(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    // Match OpenOptions rather than reducing create/truncate/exclusive to one
    // replacement mode. CreateFileW's invalid handle is -1, not NULL.
    sh28_windows_word(function, 816, 3);
    sh28_wc_arg(context, function, instruction, 3, 0); usize no_truncate = sh28_windows_zero(function);
    sh28_windows_word(function, 816, 5); native_skip_end(function.code, no_truncate);
    sh28_wc_arg(context, function, instruction, 2, 0); usize no_create = sh28_windows_zero(function);
    sh28_windows_word(function, 816, 4);
    sh28_wc_arg(context, function, instruction, 3, 0); usize no_create_truncate = sh28_windows_zero(function);
    sh28_windows_word(function, 816, 2); native_skip_end(function.code, no_create_truncate);
    sh28_wc_arg(context, function, instruction, 4, 0); usize not_exclusive = sh28_windows_zero(function);
    sh28_windows_word(function, 816, 1); native_skip_end(function.code, not_exclusive);
    native_skip_end(function.code, no_create);
    x64_mov_r64_memory(function.code, 0, 4, 816); x64_mov_memory_r64(function.code, 4, 32, 0);
    sh28_windows_word(function, 40, 128); sh28_windows_word(function, 48, 0);
    x64_mov_r64_imm64(function.code, 2, cast(u64, 2147483648));
    sh28_wc_arg(context, function, instruction, 1, 0); usize read_only = sh28_windows_zero(function);
    x64_mov_r64_imm64(function.code, 2, cast(u64, 3221225472)); native_skip_end(function.code, read_only);
    x64_mov_r64_imm64(function.code, 8, cast(u64, 7));
    sh28_wc_arg(context, function, instruction, 4, 0); usize shared = sh28_windows_zero(function);
    x64_mov_r64_imm64(function.code, 8, cast(u64, 0)); native_skip_end(function.code, shared);
    sh28_wc_arg(context, function, instruction, 0, 1); x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    native_import(function, 1);
    x64_mov_r64_imm64(function.code, 11, ~cast(u64, 0)); x64_cmp_r64_r64(function.code, 0, 11);
    usize failed = native_skip(function.code, 4);
    sh28_wc_out(context, function, instruction, 5, 0, 8); native_status_success(function, result);
    usize done = native_jump(function.code);
    native_skip_end(function.code, failed); sh28_wc_error(function, result); native_skip_end(function.code, done);
}

unsafe void sh28_wc_file_io(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, text name) {
    sh28_wc_arg(context, function, instruction, 0, 0); x64_mov_memory_r64(function.code, 4, 832, 0);
    sh28_windows_word(function, 840, 1);
    if name == "ocw_file_read" {
        sh28_hosted_file_read_all_emit(context, function, instruction, result, 832, 864);
        native_load(function, result, 0); usize success = sh28_windows_zero(function);
        sh28_wc_error(function, result); usize done = native_jump(function.code);
        native_skip_end(function.code, success);
        x64_mov_r64_memory(function.code, 0, 4, 864); sh28_wc_out(context, function, instruction, 1, 0, 8);
        x64_mov_r64_memory(function.code, 0, 4, 872); sh28_wc_out(context, function, instruction, 2, 0, 8);
        native_skip_end(function.code, done);
    } else {
        if name == "ocw_file_write_byte" {
            // Write one byte from independent frame storage, not a byte treated
            // as an address. The generic raw write path below has a real span.
            sh28_wc_arg(context, function, instruction, 1, 0); x64_mov_memory_r64(function.code, 4, 880, 0);
            sh28_windows_word(function, 648, 0);
            native_status_failure(function, result, 127);
            native_windows_dynamic_prepare(function, "kernel32.dll", "WriteFile");
            usize missing = sh28_windows_zero(function);
            x64_mov_r64_memory(function.code, 1, 4, 832); native_stack_address(function, 880, 2);
            x64_mov_r64_imm64(function.code, 8, cast(u64, 1)); native_stack_address(function, 888, 9);
            sh28_windows_word(function, 888, 0); sh28_windows_word(function, 32, 0);
            sh28_wc_call(function); sh28_wc_bool_result(context, function, instruction, result, 99, 8);
            native_skip_end(function.code, missing); native_windows_dynamic_close(function);
        } else {
            sh28_hosted_file_write_emit(context, function, instruction, result, 832, name == "ocw_file_write");
            native_load(function, result, 0); usize success = sh28_windows_zero(function);
            sh28_wc_error(function, result); native_skip_end(function.code, success);
        }
    }
}

unsafe void sh28_wc_wait(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, "kernel32.dll", "WaitForSingleObject");
    usize missing = sh28_windows_zero(function);
    sh28_wc_arg(context, function, instruction, 1, 2);
    sh28_wc_arg(context, function, instruction, 2, 0); usize finite = sh28_windows_zero(function);
    x64_mov_r64_imm64(function.code, 2, cast(u64, 4294967295)); native_skip_end(function.code, finite);
    sh28_wc_arg(context, function, instruction, 0, 1); sh28_wc_call(function);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 4294967295)); x64_cmp_r64_r64(function.code, 0, 11);
    usize failed = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 258)); x64_cmp_r64_r64(function.code, 0, 11);
    usize timed_out = native_skip(function.code, 4);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); usize selected = native_jump(function.code);
    native_skip_end(function.code, timed_out); x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
    native_skip_end(function.code, selected); sh28_wc_out(context, function, instruction, 3, 0, 1);
    native_status_success(function, result); usize done = native_jump(function.code);
    native_skip_end(function.code, failed); sh28_wc_error(function, result);
    native_skip_end(function.code, done); native_skip_end(function.code, missing); native_windows_dynamic_close(function);
}

unsafe void sh28_wc_process_start(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, "kernel32.dll", "CreateProcessW");
    usize missing = sh28_windows_zero(function);
    sh28_wc_arg(context, function, instruction, 0, 10); sh28_wc_wide_length(function, 32768);
    x64_add_r64_imm8(function.code, 9, 1); x64_add_r64_r64(function.code, 9, 9);
    x64_mov_memory_r64(function.code, 4, 808, 9); x64_mov_r64_r64(function.code, 8, 9);
    native_heap_allocate_r8(function); x64_mov_memory_r64(function.code, 4, 800, 0);
    x64_mov_r64_r64(function.code, 10, 0); sh28_wc_arg(context, function, instruction, 0, 11);
    x64_mov_r64_memory(function.code, 9, 4, 808); native_copy_bytes(function);
    usize slot = 832; while slot < 968 { sh28_windows_word(function, slot, 0); slot = slot + 8; }
    sh28_windows_word(function, 832, 104); sh28_windows_word(function, 816, 1024);
    sh28_wc_arg(context, function, instruction, 3, 0); usize visible = sh28_windows_zero(function);
    sh28_windows_word(function, 892, 1); sh28_windows_word(function, 816, 134218752);
    native_skip_end(function.code, visible);
    sh28_windows_word(function, 32, 0); sh28_windows_word(function, 48, 0); sh28_windows_word(function, 56, 0);
    x64_mov_r64_memory(function.code, 0, 4, 816); x64_mov_memory_r64(function.code, 4, 40, 0);
    sh28_wc_arg(context, function, instruction, 2, 0); usize no_directory = sh28_windows_zero(function);
    sh28_wc_arg(context, function, instruction, 1, 0); x64_mov_memory_r64(function.code, 4, 56, 0);
    native_skip_end(function.code, no_directory);
    native_stack_address(function, 832, 0); x64_mov_memory_r64(function.code, 4, 64, 0);
    native_stack_address(function, 944, 0); x64_mov_memory_r64(function.code, 4, 72, 0);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 0)); x64_mov_r64_memory(function.code, 2, 4, 800);
    x64_mov_r64_imm64(function.code, 8, cast(u64, 0)); x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    sh28_wc_call(function); x64_mov_memory_r64(function.code, 4, 680, 0);
    native_import(function, 6); x64_mov_memory_r64(function.code, 4, 672, 0);
    x64_mov_r64_memory(function.code, 8, 4, 800); native_heap_free_r8(function);
    x64_mov_r64_memory(function.code, 0, 4, 680); usize failed = sh28_windows_zero(function);
    x64_mov_r64_memory(function.code, 0, 4, 944); sh28_wc_out(context, function, instruction, 4, 0, 8);
    x64_mov_r64_memory(function.code, 0, 4, 952); sh28_wc_out(context, function, instruction, 5, 0, 8);
    x64_mov_r64_memory(function.code, 0, 4, 960); sh28_wc_out(context, function, instruction, 6, 0, 4);
    native_status_success(function, result); usize done = native_jump(function.code);
    native_skip_end(function.code, failed); sh28_windows_error_status(function, result);
    native_skip_end(function.code, done); native_skip_end(function.code, missing); native_windows_dynamic_close(function);
}

unsafe void sh28_wc_fill(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, "user32.dll", "FillRect"); usize missing = sh28_windows_zero(function);
    usize index = 0;
    while index < 4 {
        sh28_wc_arg(context, function, instruction, index + 1, 0);
        x64_emit_u8(function.code, 137); x64_emit_memory_modrm(function.code, 0, 4, 816 + index * 4);
        index = index + 1;
    }
    sh28_wc_arg(context, function, instruction, 0, 1); native_stack_address(function, 816, 2);
    sh28_wc_arg(context, function, instruction, 5, 8); sh28_wc_call(function);
    sh28_wc_bool_result(context, function, instruction, result, 99, 8);
    native_skip_end(function.code, missing); native_windows_dynamic_close(function);
}

unsafe void sh28_wc_registry_open(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, "advapi32.dll", "RegOpenKeyExW"); usize missing = sh28_windows_zero(function);
    sh28_windows_word(function, 816, 0); native_stack_address(function, 816, 0); x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_r64_imm64(function.code, 9, cast(u64, 131097));
    sh28_wc_arg(context, function, instruction, 1, 0); usize readonly = sh28_windows_zero(function);
    x64_mov_r64_imm64(function.code, 9, cast(u64, 131103)); native_skip_end(function.code, readonly);
    x64_mov_r64_imm64(function.code, 1, ~cast(u64, 2147483646));
    sh28_wc_arg(context, function, instruction, 0, 2); x64_mov_r64_imm64(function.code, 8, cast(u64, 0));
    sh28_wc_call(function); x64_mov_memory_r64(function.code, 4, 680, 0);
    usize success = sh28_windows_zero(function); usize failed = native_jump(function.code);
    native_skip_end(function.code, success);
    x64_mov_r64_memory(function.code, 0, 4, 816); sh28_wc_out(context, function, instruction, 2, 0, 8);
    native_skip_end(function.code, failed);
    native_status_success(function, result); x64_mov_r64_memory(function.code, 0, 4, 680); native_store(function, result, 0);
    native_skip_end(function.code, missing); native_windows_dynamic_close(function);
}

// Decode an owned wide scratch buffer at 800, whose length is in R9. The
// published UTF-8 allocation uses the same header as foundation.text_destroy.
unsafe void sh28_wc_decode(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, usize data_output) {
    x64_mov_memory_r64(function.code, 4, 648, 9);
    x64_mov_r64_memory(function.code, 0, 4, 800); x64_mov_memory_r64(function.code, 4, 640, 0);
    sh28_windows_convert(function, false);
    x64_mov_r64_memory(function.code, 8, 4, 800); native_heap_free_r8(function);
    sh28_windows_publish(context, function, instruction, result, data_output, data_output + 1);
}

unsafe void sh28_wc_path(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, bool shell) {
    text library = "kernel32.dll"; text symbol = "GetModuleFileNameW"; usize capacity = 32768;
    if shell { library = "shell32.dll"; symbol = "SHGetFolderPathW"; capacity = 260; }
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, library, symbol); usize missing = sh28_windows_zero(function);
    x64_mov_r64_imm64(function.code, 8, cast(u64, capacity * 2)); native_heap_allocate_r8(function);
    x64_mov_memory_r64(function.code, 4, 800, 0);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 0));
    if shell {
        x64_mov_r64_imm64(function.code, 2, cast(u64, 28));
        x64_mov_r64_imm64(function.code, 8, cast(u64, 0)); x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
        x64_mov_memory_r64(function.code, 4, 32, 0);
    } else {
        x64_mov_r64_r64(function.code, 2, 0); x64_mov_r64_imm64(function.code, 8, cast(u64, capacity));
    }
    sh28_wc_call(function);
    usize failed = 0;
    if shell {
        x64_mov_memory_r64(function.code, 4, 672, 0);
        x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192); failed = native_skip(function.code, 8);
        x64_mov_r64_memory(function.code, 10, 4, 800); sh28_wc_wide_length(function, capacity);
    } else {
        failed = sh28_windows_zero(function); x64_mov_r64_r64(function.code, 9, 0);
    }
    sh28_wc_decode(context, function, instruction, result, 0); usize done = native_jump(function.code);
    native_skip_end(function.code, failed);
    if !shell { native_import(function, 6); x64_mov_memory_r64(function.code, 4, 672, 0); }
    x64_mov_r64_memory(function.code, 8, 4, 800); native_heap_free_r8(function);
    sh28_windows_error_status(function, result);
    native_skip_end(function.code, done); native_skip_end(function.code, missing); native_windows_dynamic_close(function);
}

unsafe void sh28_wc_network(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result, text name) {
    if name == "ocw_network_start" {
        native_status_failure(function, result, 127);
        native_windows_dynamic_prepare(function, "ws2_32.dll", "WSAStartup"); usize missing = sh28_windows_zero(function);
        x64_mov_r64_imm64(function.code, 8, cast(u64, 512)); native_heap_allocate_r8(function);
        x64_mov_memory_r64(function.code, 4, 800, 0);
        x64_mov_r64_r64(function.code, 2, 0); x64_mov_r64_imm64(function.code, 1, cast(u64, 514)); sh28_wc_call(function);
        x64_mov_memory_r64(function.code, 4, 680, 0);
        x64_mov_r64_memory(function.code, 8, 4, 800); native_heap_free_r8(function);
        x64_mov_r64_memory(function.code, 0, 4, 680); usize success = sh28_windows_zero(function);
        native_status_success(function, result); x64_mov_r64_memory(function.code, 0, 4, 680); native_store(function, result, 0);
        usize failed = native_jump(function.code);
        native_skip_end(function.code, success);
        x64_mov_r64_memory(function.code, 0, 4, 600); sh28_wc_out(context, function, instruction, 0, 0, 8);
        sh28_windows_word(function, 600, 0); native_status_success(function, result);
        native_skip_end(function.code, failed); native_skip_end(function.code, missing); native_windows_dynamic_close(function);
    } else {
        sh28_wc_arg(context, function, instruction, 0, 0); x64_mov_memory_r64(function.code, 4, 600, 0);
        if name == "ocw_network_stop" {
            sh28_windows_symbol(function, "WSACleanup"); usize missing = sh28_windows_zero(function);
            sh28_wc_call(function); native_skip_end(function.code, missing); native_windows_dynamic_close(function);
        } else {
            native_status_failure(function, result, 127); sh28_windows_symbol(function, "GetHostNameW");
            usize missing = sh28_windows_zero(function);
            x64_mov_r64_imm64(function.code, 8, cast(u64, 512)); native_heap_allocate_r8(function);
            x64_mov_memory_r64(function.code, 4, 800, 0);
            x64_mov_r64_r64(function.code, 1, 0); x64_mov_r64_imm64(function.code, 2, cast(u64, 256)); sh28_wc_call(function);
            usize success = sh28_windows_zero(function);
            sh28_windows_symbol(function, "WSAGetLastError"); sh28_wc_call(function);
            x64_mov_memory_r64(function.code, 4, 672, 0);
            x64_mov_r64_memory(function.code, 8, 4, 800); native_heap_free_r8(function); sh28_windows_error_status(function, result);
            usize done = native_jump(function.code);
            native_skip_end(function.code, success);
            x64_mov_r64_memory(function.code, 10, 4, 800); sh28_wc_wide_length(function, 256);
            sh28_wc_decode(context, function, instruction, result, 1);
            native_skip_end(function.code, done); native_skip_end(function.code, missing);
        }
    }
}

unsafe void sh28_wc_registry_read_call(ref IrContext context, ref NativeFunction function,
    usize instruction, bool output) {
    sh28_windows_word(function, 32, 0);
    if output { x64_mov_r64_memory(function.code, 0, 4, 800); x64_mov_memory_r64(function.code, 4, 32, 0); }
    native_stack_address(function, 824, 0); x64_mov_memory_r64(function.code, 4, 40, 0);
    sh28_wc_arg(context, function, instruction, 0, 1); sh28_wc_arg(context, function, instruction, 1, 2);
    x64_mov_r64_imm64(function.code, 8, cast(u64, 0)); native_stack_address(function, 816, 9); sh28_wc_call(function);
}

unsafe void sh28_wc_registry_read(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, "advapi32.dll", "RegQueryValueExW"); usize missing = sh28_windows_zero(function);
    sh28_windows_word(function, 816, 0); sh28_windows_word(function, 824, 0);
    sh28_wc_registry_read_call(context, function, instruction, false);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    usize queried = sh28_windows_zero(function); usize query_failed = native_jump(function.code);
    native_skip_end(function.code, queried);
    sh28_windows_word(function, 672, 1804);
    x64_mov_r64_memory(function.code, 0, 4, 816);
    x64_alu_r64_imm8(function.code, 7, 0, 1); usize string_kind = native_skip(function.code, 4);
    x64_alu_r64_imm8(function.code, 7, 0, 2); usize wrong_kind = native_skip(function.code, 5);
    native_skip_end(function.code, string_kind);
    x64_mov_r64_memory(function.code, 8, 4, 824); x64_add_r64_imm8(function.code, 8, 2);
    native_heap_allocate_r8(function); x64_mov_memory_r64(function.code, 4, 800, 0);
    sh28_wc_registry_read_call(context, function, instruction, true);
    x64_mov_memory_r64(function.code, 4, 672, 0);
    usize read = sh28_windows_zero(function);
    x64_mov_r64_memory(function.code, 8, 4, 800); native_heap_free_r8(function);
    usize read_failed = native_jump(function.code);
    native_skip_end(function.code, read);
    x64_mov_r64_memory(function.code, 9, 4, 824); x64_shift_r64_imm8(function.code, 5, 9, 1);
    usize trim = function.code.bytes.length;
    x64_mov_r64_r64(function.code, 0, 9); usize empty = sh28_windows_zero(function);
    x64_mov_r64_r64(function.code, 10, 9); x64_add_r64_r64(function.code, 10, 10);
    x64_alu_r64_imm8(function.code, 5, 10, 2); x64_add_r64_memory(function.code, 10, 4, 800);
    x64_emit_rex(function.code, false, 0, 0, 10); x64_emit_u8(function.code, 15);
    x64_emit_u8(function.code, 183); x64_emit_memory_modrm(function.code, 0, 10, 0);
    usize terminated = sh28_windows_zero(function); usize trimmed = native_jump(function.code);
    native_skip_end(function.code, terminated); x64_alu_r64_imm8(function.code, 5, 9, 1);
    usize again = native_jump(function.code);
    x64_patch_u32(function.code, again, cast(u32, cast(u64, 4294967296) - cast(u64, again + 4 - trim)));
    native_skip_end(function.code, empty); native_skip_end(function.code, trimmed);
    sh28_wc_decode(context, function, instruction, result, 2); usize done = native_jump(function.code);
    native_skip_end(function.code, query_failed); native_skip_end(function.code, wrong_kind); native_skip_end(function.code, read_failed);
    sh28_windows_error_status(function, result);
    native_skip_end(function.code, done); native_skip_end(function.code, missing); native_windows_dynamic_close(function);
}

unsafe void sh28_wc_shell_open(ref IrContext context, ref NativeFunction function,
    usize instruction, usize result) {
    native_status_failure(function, result, 127);
    native_windows_dynamic_prepare(function, "shell32.dll", "ShellExecuteW"); usize missing = sh28_windows_zero(function);
    sh28_windows_word(function, 32, 0); sh28_windows_word(function, 40, 1);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 0)); native_constant_ascii(function, "open", true, 2);
    sh28_wc_arg(context, function, instruction, 0, 8); x64_mov_r64_imm64(function.code, 9, cast(u64, 0)); sh28_wc_call(function);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 32)); x64_cmp_r64_r64(function.code, 0, 11);
    usize failed = native_skip(function.code, 6);
    native_status_success(function, result); usize done = native_jump(function.code);
    native_skip_end(function.code, failed); x64_mov_memory_r64(function.code, 4, 672, 0); sh28_windows_error_status(function, result);
    native_skip_end(function.code, done); native_skip_end(function.code, missing); native_windows_dynamic_close(function);
}

unsafe bool sh28_windows_compat_runtime(ref IrContext context, ref DCompilerCallSpan call,
    ref NativeFunction function, usize instruction, usize result) {
    text name = project_slice(call.source, call.start, call.length);
    if sh28_wc_simple(context, function, instruction, result, name) { return true; }
    if name == "ocw_console_write" {
        if d_operand_count(context, instruction) != 4 { function.code.ok = false; return true; }
        // The shared writer handles console UTF-16 and redirected UTF-8 with
        // exact writes. Its arguments are RCX=channel,RDX=data,R8=byte length.
        sh28_wc_arg(context, function, instruction, 3, 1);
        sh28_wc_arg(context, function, instruction, 2, 2);
        usize text_value = d_operand_value(context, instruction, 2);
        x64_mov_r64_memory(function.code, 8, 4, native_slot(function, text_value) + 8);
        x64_call_symbol(function.code, cast(usize, 4294967293), 0);
        native_status_success(function, result); return true;
    }
    usize count = 0;
    if name == "ocw_file_open" { count = 6; }
    else if name == "ocw_file_read" || name == "ocw_file_write" { count = 3; }
    else if name == "ocw_file_write_text" || name == "ocw_file_write_byte" { count = 2; }
    else if name == "ocw_wait_handle" { count = 4; }
    else if name == "ocw_process_start" { count = 7; }
    else if name == "ocw_fill_rectangle" { count = 6; }
    else if name == "ocw_registry_open_current_user" { count = 3; }
    else if name == "ocw_registry_read_text" { count = 4; }
    else if name == "ocw_shell_open" { count = 1; }
    else if name == "ocw_module_path" || name == "ocw_shell_local_app_data" { count = 2; }
    else if name == "ocw_network_start" || name == "ocw_network_stop" { count = 1; }
    else if name == "ocw_network_host_name" { count = 3; }
    else { return false; }
    if d_operand_count(context, instruction) != count { function.code.ok = false; return true; }
    if name == "ocw_file_open" { sh28_wc_file_open(context, function, instruction, result); }
    else if name == "ocw_wait_handle" { sh28_wc_wait(context, function, instruction, result); }
    else if name == "ocw_process_start" { sh28_wc_process_start(context, function, instruction, result); }
    else if name == "ocw_fill_rectangle" { sh28_wc_fill(context, function, instruction, result); }
    else if name == "ocw_registry_open_current_user" { sh28_wc_registry_open(context, function, instruction, result); }
    else if name == "ocw_registry_read_text" { sh28_wc_registry_read(context, function, instruction, result); }
    else if name == "ocw_shell_open" { sh28_wc_shell_open(context, function, instruction, result); }
    else if name == "ocw_module_path" || name == "ocw_shell_local_app_data" { sh28_wc_path(context, function, instruction, result, name == "ocw_shell_local_app_data"); }
    else if name == "ocw_network_start" || name == "ocw_network_stop" || name == "ocw_network_host_name" { sh28_wc_network(context, function, instruction, result, name); }
    else { sh28_wc_file_io(context, function, instruction, result, name); }
    return true;
}
