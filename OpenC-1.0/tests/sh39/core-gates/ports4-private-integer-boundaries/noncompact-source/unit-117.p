import system.memory;
import system.text;

struct Sh38SystemApi { text library; text name; usize arity; }

usize sh38_system_count() { return 46; }

Sh38SystemApi sh38_system_api(usize index) {
    if index == 0 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpOpen", arity = 5}; }
    if index == 1 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpCrackUrl", arity = 4}; }
    if index == 2 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpConnect", arity = 4}; }
    if index == 3 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpOpenRequest", arity = 7}; }
    if index == 4 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpSetTimeouts", arity = 5}; }
    if index == 5 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpSetOption", arity = 4}; }
    if index == 6 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpSendRequest", arity = 7}; }
    if index == 7 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpReceiveResponse", arity = 2}; }
    if index == 8 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpQueryHeaders", arity = 6}; }
    if index == 9 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpReadData", arity = 4}; }
    if index == 10 { return Sh38SystemApi{library = "winhttp.dll", name = "WinHttpCloseHandle", arity = 1}; }
    if index == 11 { return Sh38SystemApi{library = "ws2_32.dll", name = "WSAStartup", arity = 2}; }
    if index == 12 { return Sh38SystemApi{library = "ws2_32.dll", name = "WSACleanup", arity = 0}; }
    if index == 13 { return Sh38SystemApi{library = "ws2_32.dll", name = "WSASocketW", arity = 6}; }
    if index == 14 { return Sh38SystemApi{library = "ws2_32.dll", name = "bind", arity = 3}; }
    if index == 15 { return Sh38SystemApi{library = "ws2_32.dll", name = "listen", arity = 2}; }
    if index == 16 { return Sh38SystemApi{library = "ws2_32.dll", name = "setsockopt", arity = 5}; }
    if index == 17 { return Sh38SystemApi{library = "ws2_32.dll", name = "getsockname", arity = 3}; }
    if index == 18 { return Sh38SystemApi{library = "ws2_32.dll", name = "closesocket", arity = 1}; }
    if index == 19 { return Sh38SystemApi{library = "ws2_32.dll", name = "WSAGetLastError", arity = 0}; }
    if index == 20 { return Sh38SystemApi{library = "ws2_32.dll", name = "WSARecv", arity = 7}; }
    if index == 21 { return Sh38SystemApi{library = "ws2_32.dll", name = "WSASend", arity = 7}; }
    if index == 22 { return Sh38SystemApi{library = "mswsock.dll", name = "AcceptEx", arity = 8}; }
    if index == 23 { return Sh38SystemApi{library = "kernel32.dll", name = "CreateIoCompletionPort", arity = 4}; }
    if index == 24 { return Sh38SystemApi{library = "kernel32.dll", name = "GetQueuedCompletionStatus", arity = 5}; }
    if index == 25 { return Sh38SystemApi{library = "kernel32.dll", name = "FlushFileBuffers", arity = 1}; }
    if index == 26 { return Sh38SystemApi{library = "kernel32.dll", name = "GetCurrentProcessId", arity = 0}; }
    if index == 27 { return Sh38SystemApi{library = "kernel32.dll", name = "DeleteFileW", arity = 1}; }
    if index == 28 { return Sh38SystemApi{library = "kernel32.dll", name = "MoveFileExW", arity = 3}; }
    if index == 29 { return Sh38SystemApi{library = "kernel32.dll", name = "CreateEventW", arity = 4}; }
    if index == 30 { return Sh38SystemApi{library = "kernel32.dll", name = "GetSystemTimeAsFileTime", arity = 1}; }
    if index == 31 { return Sh38SystemApi{library = "kernel32.dll", name = "Sleep", arity = 1}; }
    if index == 32 { return Sh38SystemApi{library = "bcrypt.dll", name = "BCryptGenRandom", arity = 4}; }
    if index == 33 { return Sh38SystemApi{library = "kernel32.dll", name = "CreateNamedPipeW", arity = 8}; }
    if index == 34 { return Sh38SystemApi{library = "kernel32.dll", name = "ConnectNamedPipe", arity = 2}; }
    if index == 35 { return Sh38SystemApi{library = "kernel32.dll", name = "ResetEvent", arity = 1}; }
    if index == 36 { return Sh38SystemApi{library = "kernel32.dll", name = "GetOverlappedResult", arity = 4}; }
    if index == 37 { return Sh38SystemApi{library = "kernel32.dll", name = "CancelIoEx", arity = 2}; }
    if index == 38 { return Sh38SystemApi{library = "kernel32.dll", name = "SetEndOfFile", arity = 1}; }
    if index == 39 { return Sh38SystemApi{library = "kernel32.dll", name = "GetProcessHandleCount", arity = 2}; }
    if index == 40 { return Sh38SystemApi{library = "kernel32.dll", name = "OpenEventW", arity = 3}; }
    if index == 41 { return Sh38SystemApi{library = "kernel32.dll", name = "GetFileInformationByHandle", arity = 2}; }
    if index == 42 { return Sh38SystemApi{library = "kernel32.dll", name = "QueryPerformanceCounter", arity = 1}; }
    if index == 43 { return Sh38SystemApi{library = "kernel32.dll", name = "QueryPerformanceFrequency", arity = 1}; }
    if index == 44 { return Sh38SystemApi{library = "kernel32.dll", name = "GetNativeSystemInfo", arity = 1}; }
    if index == 45 { return Sh38SystemApi{library = "kernel32.dll", name = "K32GetProcessMemoryInfo", arity = 3}; }
    return Sh38SystemApi{library = "", name = "", arity = 255};
}

usize sh38_system_id(text name) {
    usize index = 0;
    while index < sh38_system_count() { Sh38SystemApi api = sh38_system_api(index); if api.name == name { return index; } index = index + 1; }
    return sh38_system_count();
}

unsafe ptr byte sh38_ffi_cache() { return null; }

unsafe usize sh38_ffi_publish(ptr byte slot, usize value) { return value; }

unsafe usize sh38_system_pin_address(ptr byte cache) {
    if cache != null { usize cached = memory.load_usize(cache + 8); if cached != 0 { return cached; } }
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return 0; }
    usize address; status resolved = sh28_platform_symbol(kernel, "GetModuleHandleExW", out address);
    sh28_platform_library_close(kernel); if !resolved.ok { return 0; }
    if cache != null { return sh38_ffi_publish(cache + 8, address); }
    return address;
}

unsafe usize sh38_system_resolve(ref Sh28Session session, usize index) {
    if index >= sh38_system_count() { return 0; }
    ptr byte cache = sh38_ffi_cache();
    ptr byte slot = null;
    if cache != null { slot = cache + 16 + index * 8; usize cached = memory.load_usize(slot); if cached != 0 { return cached; } }
    usize saved_error = sh28_eval_windows_error(session);
    usize pin = sh38_system_pin_address(cache);
    if pin == 0 { sh28_eval_windows_set_error(session, saved_error); return 0; }
    Sh38SystemApi api = sh38_system_api(index);
    usize library; status opened = sh28_platform_library_open(api.library, out library);
    if !opened.ok { sh28_eval_windows_set_error(session, saved_error); return 0; }
    usize address; status resolved = sh28_platform_symbol(library, api.name, out address);
    if !resolved.ok { sh28_platform_library_close(library); sh28_eval_windows_set_error(session, saved_error); return 0; }
    usize pinned = 0;
    usize[3] arguments = {5, library, resolution_pointer_encode(reinterpret(ptr byte, &pinned))};
    usize retained = sh28_platform_call(pin, reinterpret(ptr byte, &arguments), 3);
    sh28_platform_library_close(library);
    if retained == 0 { sh28_eval_windows_set_error(session, saved_error); return 0; }
    usize result = address; if slot != null { result = sh38_ffi_publish(slot, address); }
    sh28_eval_windows_set_error(session, saved_error); return result;
}

unsafe usize sh38_system_resolve_legacy(ref Sh28Session session, text name) {
    usize saved_error = sh28_eval_windows_error(session); usize pin = sh38_system_pin_address(sh38_ffi_cache());
    if pin == 0 { sh28_eval_windows_set_error(session, saved_error); return 0; }
    usize index = 0;
    while index < 9 {
        usize library; status opened = sh28_platform_library_open(sh28_ffi_library(index), out library);
        if opened.ok {
            usize address; status resolved = sh28_platform_symbol(library, name, out address);
            if resolved.ok {
                usize pinned = 0; usize[3] arguments = {5, library, resolution_pointer_encode(reinterpret(ptr byte, &pinned))};
                usize retained = sh28_platform_call(pin, reinterpret(ptr byte, &arguments), 3);
                sh28_platform_library_close(library); sh28_eval_windows_set_error(session, saved_error);
                if retained != 0 { return address; } return 0;
            }
            sh28_platform_library_close(library);
        }
        index = index + 1;
    }
    sh28_eval_windows_set_error(session, saved_error); return 0;
}

unsafe void sh38_native_system_prepare(ref NativeFunction function, usize index) {
    if index >= sh38_system_count() || 144 + index * 8 > 504 { function.code.ok = false; return; }
    Sh38SystemApi api = sh38_system_api(index);
    native_data_address(function, 144 + index * 8, 10);
    x64_mov_r64_memory(function.code, 0, 10, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize cached = native_skip(function.code, 5);
    native_import(function, 6); x64_mov_memory_r64(function.code, 4, 624, 0);
    native_cache_prepare_address(function, 128, "kernel32.dll", "SetLastError");
    x64_mov_r64_memory(function.code, 0, 4, 608); x64_mov_r64_imm64(function.code, 11, cast(u64, 1));
    x64_cmp_r64_r64(function.code, 0, 11); native_require(function.code, 7);
    native_cache_prepare_address(function, 136, "kernel32.dll", "GetModuleHandleExW");
    x64_mov_r64_memory(function.code, 0, 4, 608); x64_mov_r64_imm64(function.code, 11, cast(u64, 1));
    x64_cmp_r64_r64(function.code, 0, 11); native_require(function.code, 7);
    native_windows_dynamic_prepare(function, api.library, api.name);
    x64_mov_r64_memory(function.code, 0, 4, 608); native_runtime_nonzero(function);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0)); x64_mov_memory_r64(function.code, 4, 640, 0);
    x64_mov_r64_imm64(function.code, 1, cast(u64, 5));
    x64_mov_r64_memory(function.code, 2, 4, 600); native_stack_address(function, 640, 8);
    native_data_address(function, 136, 10); x64_mov_r64_memory(function.code, 0, 10, 0); x64_call_r64(function.code, 0);
    x64_mov_memory_r64(function.code, 4, 648, 0);
    native_windows_dynamic_close(function);
    x64_mov_r64_memory(function.code, 0, 4, 648); native_runtime_nonzero(function);
    native_data_address(function, 144 + index * 8, 10);
    x64_mov_r64_memory(function.code, 11, 4, 608); x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    native_atomic_compare_exchange_r10_r11(function);
    usize published = native_skip(function.code, 5);
    x64_mov_r64_r64(function.code, 0, 11); native_skip_end(function.code, published);
    x64_mov_memory_r64(function.code, 4, 608, 0);
    x64_mov_r64_memory(function.code, 1, 4, 624);
    native_data_address(function, 128, 10); x64_mov_r64_memory(function.code, 0, 10, 0); x64_call_r64(function.code, 0);
    x64_mov_r64_memory(function.code, 0, 4, 608);
    native_skip_end(function.code, cached); x64_mov_memory_r64(function.code, 4, 608, 0);
}

unsafe bool sh38_system_invoke(ref Sh28Session session, ref IrContext context, usize target, usize address,
    ptr byte arguments, usize count, ptr byte destination) {
    usize saved_error = sh28_eval_windows_error(session);
    ptr byte packed = memory.alloc(16 * size_of(usize));
    ptr byte references = memory.alloc(16 * size_of(usize));
    ptr byte native_storage = memory.alloc(16 * size_of(usize));
    if packed == null || references == null || native_storage == null {
        memory.free(packed); memory.free(references); memory.free(native_storage); return false;
    }
    usize index = 0;
    while index < count {
        ptr byte value = arguments + index * record_stride();
        usize parameter = ir_parameter_at(context, target, index);
        usize expected = read_record_field(context.symbol_data, parameter, 4);
        bool reference = read_record_field(context.type_data, expected, 0) == 12 || read_record_field(context.detail_data, parameter, 3) == 1 || read_record_field(value, 0, 3) != 0;
        usize word = sh28_word(value); write_usize(references, index * size_of(usize), 0);
        if reference {
            ptr byte scalar = sh28_deref(value); write_usize(references, index * size_of(usize), resolution_pointer_encode(scalar));
            write_usize(native_storage, index * size_of(usize), word); word = resolution_pointer_encode(native_storage + index * size_of(usize));
        }
        write_usize(packed, index * size_of(usize), word); index = index + 1;
    }
    sh28_eval_windows_set_error(session, saved_error);
    usize returned = sh28_platform_call(address, packed, count);
    usize last_error = sh28_eval_windows_error(session);
    index = 0;
    while index < count {
        usize pointer = read_usize(references, index * size_of(usize));
        if pointer != 0 { write_record_field(resolution_pointer_decode(pointer), 0, 0, read_usize(native_storage, index * size_of(usize))); }
        index = index + 1;
    }
    memory.free(packed); memory.free(references); memory.free(native_storage);
    usize result_type = read_record_field(context.symbol_data, target, 4);
    usize width = read_record_field(context.type_data, result_type, 3); usize kind = read_record_field(context.type_data, result_type, 0);
    if kind == 5 { returned = returned & 255; }
    if width != 0 && width < 64 {
        usize mask = (cast(usize, 1) << width) - 1; returned = returned & mask;
        if kind == 2 && returned >= (cast(usize, 1) << (width - 1)) { returned = returned | ~mask; }
    }
    write_record_field(destination, 0, 0, returned);
    sh28_eval_windows_set_error(session, last_error); return true;
}
