import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void native_process_executable_directory(ref NativeFunction function,
    usize result) {
    x64_mov_r64_imm64(function.code, 8, cast(u64, 65544));
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: live allocations exceed 512 MiB in process.executable_directory\n");
    x64_mov_memory_r64(function.code, 4, 480, 0);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 0));
    x64_mov_r64_r64(function.code, 2, 0);
    x64_mov_r64_imm64(function.code, 8, cast(u64, 32768));
    native_import(function, 17); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 488, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 32768));
    x64_cmp_r64_r64(function.code, 0, 11); native_require(function.code, 2);

    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_memory(function.code, 8, 4, 480);
    x64_mov_r64_memory(function.code, 9, 4, 488);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    native_import(function, 13); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 496, 0);
    x64_mov_r64_r64(function.code, 8, 0); x64_add_r64_imm8(function.code, 8, 8);
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: live allocations exceed 512 MiB in process.executable_directory UTF-8 conversion\n");
    x64_mov_memory_r64(function.code, 4, 504, 0);

    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_memory(function.code, 8, 4, 480);
    x64_mov_r64_memory(function.code, 9, 4, 488);
    x64_mov_r64_memory(function.code, 0, 4, 504);
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_r64_memory(function.code, 0, 4, 496);
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    native_import(function, 13); native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 8, 4, 480);
    native_heap_free_r8(function);
    x64_mov_r64_memory(function.code, 11, 4, 504);
    x64_mov_r64_memory(function.code, 10, 4, 496);
    x64_add_r64_r64(function.code, 11, 10);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_memory(function.code, 0, 4, 504); native_store(function, result, 0);
    x64_mov_r64_memory(function.code, 0, 4, 496);
    x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 0);
    native_path_directory(function, result, result);
}

unsafe void native_process_executable_path(ref NativeFunction function,
    usize result) {
    x64_mov_r64_imm64(function.code, 8, cast(u64, 65544));
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: live allocations exceed 512 MiB in process.executable_path\n");
    x64_mov_memory_r64(function.code, 4, 480, 0);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 0));
    x64_mov_r64_r64(function.code, 2, 0);
    x64_mov_r64_imm64(function.code, 8, cast(u64, 32768));
    native_import(function, 17); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 488, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 32768));
    x64_cmp_r64_r64(function.code, 0, 11); native_require(function.code, 2);

    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_memory(function.code, 8, 4, 480);
    x64_mov_r64_memory(function.code, 9, 4, 488);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    native_import(function, 13); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 496, 0);
    x64_mov_r64_r64(function.code, 8, 0); x64_add_r64_imm8(function.code, 8, 8);
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: live allocations exceed 512 MiB in process.executable_path UTF-8 conversion\n");
    x64_mov_memory_r64(function.code, 4, 504, 0);

    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_memory(function.code, 8, 4, 480);
    x64_mov_r64_memory(function.code, 9, 4, 488);
    x64_mov_r64_memory(function.code, 0, 4, 504);
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_r64_memory(function.code, 0, 4, 496);
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    native_import(function, 13); native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 8, 4, 480);
    native_heap_free_r8(function);
    x64_mov_r64_memory(function.code, 11, 4, 504);
    x64_mov_r64_memory(function.code, 10, 4, 496);
    x64_add_r64_r64(function.code, 11, 10);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_memory(function.code, 0, 4, 504); native_store(function, result, 0);
    x64_mov_r64_memory(function.code, 0, 4, 496);
    x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 0);
}

unsafe void native_process_current_directory(ref NativeFunction function,
    usize result) {
    x64_mov_r64_imm64(function.code, 8, cast(u64, 65544));
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: live allocations exceed 512 MiB in process.current_directory\n");
    x64_mov_memory_r64(function.code, 4, 480, 0);
    native_windows_dynamic_prepare(
        function, "kernel32.dll", "GetCurrentDirectoryW"
    );
    x64_mov_r64_imm64(function.code, 1, cast(u64, 32768));
    x64_mov_r64_memory(function.code, 2, 4, 480);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    x64_call_r64(function.code, 0); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 488, 0);
    native_windows_dynamic_close(function);
    x64_mov_r64_memory(function.code, 0, 4, 488);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 32768));
    x64_cmp_r64_r64(function.code, 0, 11); native_require(function.code, 2);

    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_memory(function.code, 8, 4, 480);
    x64_mov_r64_memory(function.code, 9, 4, 488);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    native_import(function, 13); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 496, 0);
    x64_mov_r64_r64(function.code, 8, 0); x64_add_r64_imm8(function.code, 8, 8);
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: live allocations exceed 512 MiB in process.current_directory UTF-8 conversion\n");
    x64_mov_memory_r64(function.code, 4, 504, 0);

    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_memory(function.code, 8, 4, 480);
    x64_mov_r64_memory(function.code, 9, 4, 488);
    x64_mov_r64_memory(function.code, 0, 4, 504);
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_r64_memory(function.code, 0, 4, 496);
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    native_import(function, 13); native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 8, 4, 480);
    native_heap_free_r8(function);
    x64_mov_r64_memory(function.code, 11, 4, 504);
    x64_mov_r64_memory(function.code, 10, 4, 496);
    x64_add_r64_r64(function.code, 11, 10);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_memory(function.code, 0, 4, 504); native_store(function, result, 0);
    x64_mov_r64_memory(function.code, 0, 4, 496);
    x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 0);
}

unsafe void native_command_arguments(ref NativeFunction function) {
    x64_mov_r64_imm64(function.code, 1, cast(u64, 13));
    x64_call_symbol(function.code, cast(usize, 4294967293), 0);
    x64_mov_r64_memory(function.code, 11, 0, 0);
    x64_mov_memory_r64(function.code, 4, 496, 11);
    x64_mov_r64_memory(function.code, 11, 0, 8);
    x64_mov_memory_r64(function.code, 4, 504, 11);
}

unsafe void native_command_arguments_inline(ref NativeFunction function) {
    // .data+16 holds an immutable {argc, argv} snapshot for this image.
    // TLS uses +8, +24 is the image anchor, and heap counters start at +32.
    // Recognized executable winners publish one Shell32 reference at +112.
    // DLL/unknown winners, losers, and a requested release balance their loads.
    // A losing initializer also releases its header and LocalAlloc argv.
    native_data_address(function, 16, 11);
    x64_mov_r64_memory(function.code, 0, 11, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133);
    x64_emit_u8(function.code, 192);
    usize cached = native_skip(function.code, 5);
    native_constant_ascii(function, "shell32.dll", true, 1);
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_imm64(function.code, 8, cast(u64, 2048));
    native_import(function, 19); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 480, 0);
    x64_mov_r64_r64(function.code, 1, 0);
    native_constant_ascii(function, "CommandLineToArgvW", false, 2);
    native_import(function, 20); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 488, 0);
    native_import(function, 4); x64_mov_r64_r64(function.code, 1, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 496, 0);
    x64_emit_rex(function.code, true, 2, 0, 4); x64_emit_u8(function.code, 141);
    x64_emit_memory_modrm(function.code, 2, 4, 496);
    x64_mov_r64_memory(function.code, 11, 4, 488); x64_call_r64(function.code, 11);
    native_runtime_nonzero(function); x64_mov_memory_r64(function.code, 4, 504, 0);
    // Only a recognized executable winner retains Shell32 until process exit.
    // DLL/unknown-image winners and every losing initializer release theirs.
    x64_mov_r64_imm64(function.code, 8, cast(u64, 16));
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: argument snapshot exceeds live allocation budget\n");
    x64_mov_memory_r64(function.code, 4, 544, 0);
    x64_mov_r64_memory(function.code, 11, 4, 496);
    x64_mov_memory_r64(function.code, 0, 0, 11);
    x64_mov_r64_memory(function.code, 11, 4, 504);
    x64_mov_memory_r64(function.code, 0, 8, 11);
    native_data_address(function, 16, 10);
    x64_mov_r64_memory(function.code, 11, 4, 544);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    native_atomic_compare_exchange_r10_r11(function);
    usize lost_race = native_skip(function.code, 5);
    native_arguments_release_non_executable(function);
    x64_mov_r64_memory(function.code, 0, 4, 544);
    usize published = native_jump(function.code);
    native_skip_end(function.code, lost_race);
    x64_mov_memory_r64(function.code, 4, 552, 0);
    x64_mov_r64_memory(function.code, 1, 4, 480); native_import(function, 22);
    x64_mov_r64_memory(function.code, 1, 4, 504); native_import(function, 21);
    x64_mov_r64_memory(function.code, 8, 4, 544);
    native_heap_free_r8(function);
    x64_mov_r64_memory(function.code, 0, 4, 552);
    native_skip_end(function.code, published);
    native_skip_end(function.code, cached);
    x64_mov_r64_memory(function.code, 11, 0, 0);
    x64_mov_memory_r64(function.code, 4, 496, 11);
    x64_mov_r64_memory(function.code, 11, 0, 8);
    x64_mov_memory_r64(function.code, 4, 504, 11);
}

unsafe void native_process_argument_count(ref NativeFunction function, usize result) {
    native_command_arguments(function);
    x64_mov_r64_memory(function.code, 0, 4, 496); native_runtime_nonzero(function);
    x64_alu_r64_imm8(function.code, 5, 0, 1);
    native_store(function, result, 0);
}

unsafe void native_process_argument(ref NativeFunction function, usize value,
    usize result) {
    native_load(function, value, 0); x64_mov_memory_r64(function.code, 4, 472, 0);
    native_command_arguments(function);
    x64_mov_r64_memory(function.code, 10, 4, 472); x64_add_r64_imm8(function.code, 10, 1);
    x64_mov_r64_memory(function.code, 11, 4, 496);
    x64_cmp_r64_r64(function.code, 10, 11); native_require(function.code, 2);
    x64_mov_r64_r64(function.code, 11, 10);
    x64_add_r64_r64(function.code, 11, 11);
    x64_add_r64_r64(function.code, 11, 11);
    x64_add_r64_r64(function.code, 11, 11);
    x64_add_r64_memory(function.code, 11, 4, 504);
    x64_mov_r64_memory(function.code, 8, 11, 0);
    x64_mov_memory_r64(function.code, 4, 512, 8);
    x64_mov_r64_r64(function.code, 10, 8);
    x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    usize length_loop = function.code.bytes.length;
    x64_emit_rex(function.code, false, 0, 0, 10); x64_emit_u8(function.code, 15);
    x64_emit_u8(function.code, 183); x64_emit_memory_modrm(function.code, 0, 10, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133);
    x64_emit_u8(function.code, 192); usize length_done = native_skip(function.code, 4);
    x64_add_r64_imm8(function.code, 10, 2); x64_add_r64_imm8(function.code, 9, 1);
    usize repeat_length = native_jump(function.code);
    x64_patch_u32(function.code, repeat_length,
        cast(u32, cast(u64, 4294967296) - cast(u64, repeat_length + 4 - length_loop)));
    native_skip_end(function.code, length_done);
    x64_mov_memory_r64(function.code, 4, 520, 9);

    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133);
    x64_emit_u8(function.code, 201);
    usize nonempty_argument = native_skip(function.code, 5);
    native_constant_ascii(function, "", false, 0);
    native_store(function, result, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 0);
    usize empty_argument_done = native_jump(function.code);
    native_skip_end(function.code, nonempty_argument);

    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_memory(function.code, 8, 4, 512);
    x64_mov_r64_memory(function.code, 9, 4, 520);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    native_import(function, 13); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 528, 0);
    x64_mov_r64_r64(function.code, 8, 0); x64_add_r64_imm8(function.code, 8, 8);
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: live allocations exceed 512 MiB in process.argument\n");
    x64_mov_memory_r64(function.code, 4, 536, 0);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 0));
    x64_mov_r64_memory(function.code, 8, 4, 512);
    x64_mov_r64_memory(function.code, 9, 4, 520);
    x64_mov_r64_memory(function.code, 0, 4, 536); x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_r64_memory(function.code, 0, 4, 528); x64_mov_memory_r64(function.code, 4, 40, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 48, 0);
    x64_mov_memory_r64(function.code, 4, 56, 0);
    native_import(function, 13); native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 11, 4, 536);
    x64_mov_r64_memory(function.code, 10, 4, 528); x64_add_r64_r64(function.code, 11, 10);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_memory(function.code, 0, 4, 536); native_store(function, result, 0);
    x64_mov_r64_memory(function.code, 0, 4, 528);
    x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 0);
    native_skip_end(function.code, empty_argument_done);
}

unsafe void native_utf8_path(ref NativeFunction function, usize value) {
    native_load(function, value, 2); x64_mov_memory_r64(function.code, 4, 480, 2);
    x64_mov_r64_memory(function.code, 8, 4, native_slot(function, value) + 8);
    x64_mov_memory_r64(function.code, 4, 488, 8);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 16));
    x64_call_symbol(function.code, cast(usize, 4294967293), 0);
    x64_mov_memory_r64(function.code, 4, 504, 0);
    x64_mov_memory_r64(function.code, 4, 496, 2);
}

unsafe void native_utf8_path_inline(ref NativeFunction function) {
    x64_mov_memory_r64(function.code, 4, 480, 2);
    x64_mov_memory_r64(function.code, 4, 488, 8);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 8));
    x64_mov_r64_memory(function.code, 8, 4, 480);
    x64_mov_r64_memory(function.code, 9, 4, 488);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 32, 0); x64_mov_memory_r64(function.code, 4, 40, 0);
    native_import(function, 15); native_runtime_nonzero(function);
    x64_mov_memory_r64(function.code, 4, 496, 0);
    x64_mov_r64_r64(function.code, 8, 0); x64_add_r64_r64(function.code, 8, 8);
    x64_add_r64_imm8(function.code, 8, 8);
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: live allocations exceed 512 MiB in UTF-8 path conversion\n");
    x64_mov_memory_r64(function.code, 4, 504, 0);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 65001));
    x64_mov_r64_imm64(function.code, 2, cast(u64, 8));
    x64_mov_r64_memory(function.code, 8, 4, 480);
    x64_mov_r64_memory(function.code, 9, 4, 488);
    x64_mov_r64_memory(function.code, 0, 4, 504); x64_mov_memory_r64(function.code, 4, 32, 0);
    x64_mov_r64_memory(function.code, 0, 4, 496); x64_mov_memory_r64(function.code, 4, 40, 0);
    native_import(function, 15); native_runtime_nonzero(function);
    x64_mov_r64_memory(function.code, 11, 4, 504);
    x64_mov_r64_memory(function.code, 10, 4, 496); x64_add_r64_r64(function.code, 10, 10);
    x64_add_r64_r64(function.code, 11, 10);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); x64_mov_memory_r64(function.code, 11, 0, 0);
    x64_mov_r64_memory(function.code, 0, 4, 504);
    x64_mov_r64_memory(function.code, 2, 4, 496);
}


// Only the winning initializer may retain a Shell32 reference, and only in
// an executable image. DLLs (including externally linked COFF with a zero
// anchor) release theirs. The normal CAS loser path always releases its load.
unsafe void native_arguments_release_non_executable(ref NativeFunction function) {
    Pe32RuntimeLayout layout = pe32_runtime_layout();
    // Native PE and the internal COFF linker relocate .data+24 to .text.
    // Both use the default text RVA. External COFF leaves this slot zero.
    native_data_address(function, 24, 10);
    x64_mov_r64_memory(function.code, 10, 10, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, layout.text_rva));
    x64_cmp_r64_r64(function.code, 10, 11);
    usize missing_anchor = native_skip(function.code, 6);
    x64_binary_r64_r64(function.code, 41, 10, 11);
    // Require MZ, a bounded PE header, AMD64, PE32+, executable and !DLL.
    x64_emit_rex(function.code, false, 0, 0, 10);
    x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 183);
    x64_emit_memory_modrm(function.code, 0, 10, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 23117));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize missing_mz = native_skip(function.code, 5);
    x64_emit_rex(function.code, false, 11, 0, 10);
    x64_emit_u8(function.code, 139);
    x64_emit_memory_modrm(function.code, 11, 10, 60);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 64));
    x64_cmp_r64_r64(function.code, 11, 0);
    usize short_header = native_skip(function.code, 2);
    x64_mov_r64_imm64(function.code, 0, cast(u64, layout.section_alignment - 26));
    x64_cmp_r64_r64(function.code, 11, 0);
    usize long_header = native_skip(function.code, 7);
    x64_add_r64_r64(function.code, 10, 11);
    x64_emit_rex(function.code, false, 0, 0, 10);
    x64_emit_u8(function.code, 139);
    x64_emit_memory_modrm(function.code, 0, 10, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 17744));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize missing_pe = native_skip(function.code, 5);
    x64_emit_rex(function.code, false, 0, 0, 10);
    x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 183);
    x64_emit_memory_modrm(function.code, 0, 10, 4);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 34404));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize wrong_machine = native_skip(function.code, 5);
    x64_emit_rex(function.code, false, 0, 0, 10);
    x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 183);
    x64_emit_memory_modrm(function.code, 0, 10, 24);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 523));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize wrong_magic = native_skip(function.code, 5);
    x64_emit_rex(function.code, false, 0, 0, 10);
    x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 183);
    x64_emit_memory_modrm(function.code, 0, 10, 22);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 8194));
    x64_binary_r64_r64(function.code, 33, 0, 11);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 2));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize not_executable = native_skip(function.code, 5);
    // .data+112: 0 = not published, 1 = release requested, otherwise owned
    // HMODULE. A release request racing this publication prevents retention.
    native_data_address(function, 112, 10);
    x64_mov_r64_memory(function.code, 11, 4, 480);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    native_atomic_compare_exchange_r10_r11(function);
    usize retained = native_skip(function.code, 4);
    native_skip_end(function.code, missing_anchor);
    native_skip_end(function.code, missing_mz);
    native_skip_end(function.code, short_header);
    native_skip_end(function.code, long_header);
    native_skip_end(function.code, missing_pe);
    native_skip_end(function.code, wrong_machine);
    native_skip_end(function.code, wrong_magic);
    native_skip_end(function.code, not_executable);
    x64_mov_r64_memory(function.code, 1, 4, 480);
    native_import(function, 22);
    native_skip_end(function.code, retained);
}

// Older bootstrap compilers execute this portable no-op. A native compiler
// recognizes the private zero-argument hook only in openc.selfhost.main.
unsafe void compiler_release_argument_library() { }

unsafe void native_release_argument_library(ref NativeFunction function) {
    native_data_address(function, 112, 10);
    usize retry = function.code.bytes.length;
    x64_mov_r64_memory(function.code, 0, 10, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 1));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize already_released = native_skip(function.code, 4);
    native_atomic_compare_exchange_r10_r11(function);
    native_atomic_retry(function, retry);
    // The successful CAS installs a permanent release request. Taking zero
    // handles a not-yet-published winner; taking HMODULE releases it once.
    x64_cmp_r64_r64(function.code, 0, 11);
    usize no_handle = native_skip(function.code, 6);
    x64_mov_r64_r64(function.code, 1, 0);
    native_import(function, 22);
    native_skip_end(function.code, no_handle);
    native_skip_end(function.code, already_released);
}

// Read one Content-Length-framed JSON-RPC request from standard input. The
// hosted C runtime used this internal file name as a transport hook; the native
// compiler owns the equivalent pipe reader so `openc lsp --stdio` has no CRT.
