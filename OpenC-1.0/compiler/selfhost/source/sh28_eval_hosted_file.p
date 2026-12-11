import system.memory;
import system.text;

unsafe void sh28_hosted_status(ptr byte destination, i32 code) {
    write_record_field(destination, 0, 0, sh28_bits(cast(i64, code)));
}
unsafe i32 sh28_hosted_io_code(usize error) {
    if error == 2 || error == 3 { return -9; } return -8;
}
unsafe status sh28_hosted_read_handle(ref Sh28Session session, usize handle, out ptr byte output, out usize output_length) {
    Sh28EvalWindowsBinding size_binding = sh28_eval_windows_bind("kernel32.dll", "GetFileSizeEx");
    if size_binding.error != 0 { return status{ code = -11 }; }
    usize length = 0;
    usize sized = sh28_eval_windows_call(size_binding.address, 2, handle, resolution_pointer_encode(reinterpret(ptr byte, &length)), 0, 0, 0, 0, 0, 0);
    sh28_platform_library_close(size_binding.module);
    if sized == 0 { return status{ code = -8 }; }
    if length > 16777216 { return status{ code = -11 }; }
    Sh28EvalWindowsBinding seek = sh28_eval_windows_bind("kernel32.dll", "SetFilePointerEx");
    if seek.error != 0 { return status{ code = -11 }; }
    usize positioned = sh28_eval_windows_call(seek.address, 4, handle, 0, 0, 0, 0, 0, 0, 0);
    sh28_platform_library_close(seek.module);
    if positioned == 0 { return status{ code = -8 }; }
    ptr byte data = sh28_allocate(session, length); if data == null { return status{ code = -2 }; }
    Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("kernel32.dll", "ReadFile");
    if binding.error != 0 { sh28_release_allocation(session, resolution_pointer_encode(data)); return status{ code = -11 }; }
    usize offset = 0; bool ok = true; usize error = 0;
    while offset < length && ok {
        usize chunk = length - offset; if chunk > 1048576 { chunk = 1048576; }
        usize received = 0;
        usize result = sh28_eval_windows_call(binding.address, 5, handle, resolution_pointer_encode(data + offset), chunk, resolution_pointer_encode(reinterpret(ptr byte, &received)), 0, 0, 0, 0);
        error = sh28_eval_windows_error(session); received = received & 4294967295;
        if result == 0 || received > chunk { ok = false; }
        else if received == 0 { break; }
        else { offset = offset + received; }
    }
    sh28_platform_library_close(binding.module); sh28_eval_windows_set_error(session, error);
    if !ok { sh28_release_allocation(session, resolution_pointer_encode(data)); return status{ code = -8 }; }
    output = data; output_length = offset; return status{ code = 0 };
}
unsafe status sh28_hosted_read_path(ref Sh28Session session, text path, out ptr byte output, out usize output_length) {
    ptr byte wide = sh28_platform_utf16(path); if wide == null { return status{ code = -10 }; }
    Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("kernel32.dll", "CreateFileW");
    if binding.error != 0 { memory.free(wide); return status{ code = -11 }; }
    usize handle = sh28_eval_windows_call(binding.address, 7, resolution_pointer_encode(wide), 2147483648, 7, 0, 3, 128, 0, 0);
    usize error = sh28_eval_windows_error(session);
    sh28_platform_library_close(binding.module); memory.free(wide);
    if handle == 0 || handle == ~cast(usize,0) { sh28_eval_windows_set_error(session,error); if error == 2 || error == 3 { return status{code = -9}; } return status{code = -8}; }
    ptr byte data; usize length;
    status read = sh28_hosted_read_handle(session,handle,out data,out length);
    Sh28EvalWindowsBinding close = sh28_eval_windows_bind("kernel32.dll", "CloseHandle");
    if close.error == 0 { sh28_eval_windows_call(close.address,1,handle,0,0,0,0,0,0,0); sh28_platform_library_close(close.module); }
    if !read.ok { return read; }
    output=data; output_length=length; return status{ code = 0 };
}
unsafe bool sh28_hosted_handle_close(ref Sh28Session session, usize opened_handle) {
    if opened_handle == 0 || opened_handle == ~cast(usize, 0) { return false; }
    Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("kernel32.dll", "CloseHandle");
    if binding.error != 0 { return false; }
    usize result = sh28_eval_windows_call(binding.address, 1, opened_handle, 0, 0, 0, 0, 0, 0, 0);
    usize error = sh28_eval_windows_error(session);
    sh28_platform_library_close(binding.module);
    sh28_eval_windows_set_error(session, error);
    if result == 0 { return false; }
    usize index = 0;
    while index < session.hosted_file_count {
        if read_usize(session.hosted_files, index * size_of(usize)) == opened_handle {
            write_usize(session.hosted_files, index * size_of(usize), 0);
            break;
        }
        index = index + 1;
    }
    return true;
}
unsafe void sh28_hosted_close_all(ref Sh28Session session) {
    usize index = 0;
    while index < session.hosted_file_count {
        usize opened_handle = read_usize(session.hosted_files, index * size_of(usize));
        if opened_handle != 0 { sh28_hosted_handle_close(session, opened_handle); }
        index = index + 1;
    }
}
unsafe bool sh28_hosted_file_call(ref Sh28Session session, ref IrContext context, text name,
    ptr byte arguments, usize count, ptr byte destination) {
    ptr byte a = arguments; ptr byte b = arguments + record_stride(); ptr byte c = arguments + 2 * record_stride();
    if name == "oc_file_open_read" || name == "oc_file_open_write" {
        bool write = name == "oc_file_open_write"; usize expected = 2; if write { expected = 3; }
        if count != expected { return false; }
        usize slot = 0;
        while slot < session.hosted_file_count && read_usize(session.hosted_files, slot * size_of(usize)) != 0 { slot = slot + 1; }
        if slot >= 256 { sh28_error(session, "error[SH28-FILE-LIMIT]: 256 live Hosted files"); return false; }
        ptr byte wide = sh28_platform_utf16(sh28_text(a)); if wide == null { sh28_hosted_status(destination, -10); return true; }
        Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("kernel32.dll", "CreateFileW");
        if binding.error != 0 { memory.free(wide); return false; }
        usize access = 2147483648; usize creation = 3; ptr byte output = b;
        if write { access = 1073741824; creation = 4; if sh28_word(b) != 0 { creation = 2; } output = c; }
        usize opened_handle = sh28_eval_windows_call(binding.address, 7, resolution_pointer_encode(wide), access, 7, 0, creation, 128, 0, 0);
        usize error = sh28_eval_windows_error(session);
        sh28_platform_library_close(binding.module); memory.free(wide);
        if opened_handle == ~cast(usize, 0) || opened_handle == 0 { sh28_hosted_status(destination, sh28_hosted_io_code(error)); sh28_eval_windows_set_error(session, error); return true; }
        if write && sh28_word(b) == 0 {
            Sh28EvalWindowsBinding seek = sh28_eval_windows_bind("kernel32.dll", "SetFilePointerEx");
            usize positioned = 0;
            if seek.error == 0 { positioned = sh28_eval_windows_call(seek.address, 4, opened_handle, 0, 0, 2, 0, 0, 0, 0); sh28_platform_library_close(seek.module); }
            if positioned == 0 {
                Sh28EvalWindowsBinding close = sh28_eval_windows_bind("kernel32.dll", "CloseHandle");
                if close.error == 0 { sh28_eval_windows_call(close.address, 1, opened_handle, 0, 0, 0, 0, 0, 0, 0); sh28_platform_library_close(close.module); }
                sh28_hosted_status(destination, -8); return true;
            }
        }
        write_usize(session.hosted_files, slot * size_of(usize), opened_handle);
        if slot == session.hosted_file_count { session.hosted_file_count = slot + 1; }
        if !sh28_hosted_resource(session, context, output) { sh28_hosted_handle_close(session, opened_handle); return false; }
        ptr byte opened_handle_field = sh28_find_field(context, sh28_deref(output), "handle", 0);
        ptr byte opened_open_field = sh28_find_field(context, sh28_deref(output), "open", 0);
        if opened_handle_field == null || opened_open_field == null { sh28_hosted_handle_close(session, opened_handle); return false; }
        write_record_field(opened_handle_field, 0, 0, opened_handle); write_record_field(opened_open_field, 0, 0, 1);
        sh28_eval_windows_set_error(session, error); return true;
    }
    if count == 0 { return false; }
    ptr byte handle_field = sh28_find_field(context, sh28_deref(a), "handle", 0);
    ptr byte open_field = sh28_find_field(context, sh28_deref(a), "open", 0);
    if handle_field == null || open_field == null { return false; }
    usize handle = sh28_word(handle_field);
    if name == "oc_file_close" {
        if count != 1 { return false; }
        if sh28_word(open_field) != 0 { sh28_hosted_handle_close(session, handle); write_record_field(open_field, 0, 0, 0); }
        return true;
    }
    if sh28_word(open_field) == 0 || handle == 0 { sh28_hosted_status(destination, -10); return true; }
    if name == "oc_file_flush" {
        if count != 1 { return false; }
        Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("kernel32.dll", "FlushFileBuffers"); if binding.error != 0 { return false; }
        usize result = sh28_eval_windows_call(binding.address, 1, handle, 0, 0, 0, 0, 0, 0, 0);
        usize error = sh28_eval_windows_error(session); sh28_platform_library_close(binding.module);
        if result == 0 { sh28_hosted_status(destination, -8); }
        sh28_eval_windows_set_error(session, error); return true;
    }
    if name == "oc_file_write_all" {
        if count != 2 { return false; }
        text string = sh28_text(b); ptr byte representation = reinterpret(ptr byte, &string);
        usize data = read_usize(representation, 0); usize length = text.byte_length(string);
        Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("kernel32.dll", "WriteFile"); if binding.error != 0 { return false; }
        usize offset = 0; bool ok = true; usize error = 0;
        while offset < length && ok {
            usize chunk = length - offset; if chunk > 1048576 { chunk = 1048576; }
            usize written = 0;
            usize result = sh28_eval_windows_call(binding.address, 5, handle, data + offset, chunk, resolution_pointer_encode(reinterpret(ptr byte, &written)), 0, 0, 0, 0);
            error = sh28_eval_windows_error(session); written = written & 4294967295;
            if result == 0 || written == 0 || written > chunk { ok = false; }
            else { offset = offset + written; }
        }
        sh28_platform_library_close(binding.module); if !ok { sh28_hosted_status(destination, -8); }
        sh28_eval_windows_set_error(session, error); return true;
    }
    if name == "oc_file_read_all" {
        if count != 2 { return false; }
        ptr byte data; usize length;
        status read = sh28_hosted_read_handle(session, handle, out data, out length);
        sh28_hosted_status(destination, read.code);
        if !read.ok { return session.valid; }
        return sh28_hosted_bytes(session, context, b, data, length);
    }

    sh28_error(session, "error[SH28-HOSTED]: unknown Hosted runtime alias"); return false;
}
