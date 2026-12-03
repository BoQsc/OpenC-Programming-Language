import system.memory;
import system.text;

// Friendly Windows VM bridge. Dispatch before generic scalar DLL FFI:
// sh28_eval_windows_name(name), then sh28_eval_windows(session,name,args,n,dest).
// Session creation calls prepare once; cached Kernel32 error functions stay
// valid because every native compiler image imports Kernel32 for its lifetime.
// No User32 reference or temporary system buffer survives a bridge call.
struct Sh28EvalWindowsBinding { usize module; usize address; usize error; }
struct Sh28EvalWindowsText { ptr byte data; usize length; usize error; }

usize sh28_eval_windows_kind(text name) {
    if name == "win_foundation_encode_runtime" || name == "ocw_utf16_encode" { return 1; }
    if name == "win_foundation_decode_runtime" || name == "ocw_utf16_decode" { return 2; }
    if name == "win_foundation_free_runtime" || name == "ocw_buffer_free" { return 3; }
    if name == "win_foundation_last_error_runtime" || name == "ocw_last_error" { return 4; }
    if name == "win_foundation_format_error_runtime" || name == "ocw_format_error" { return 5; }
    if name == "win_foundation_view_runtime" || name == "ocw_text_view" { return 6; }
    if name == "win_window_desktop_runtime" || name == "ocw_window_desktop" { return 7; }
    if name == "win_window_valid_runtime" || name == "ocw_window_valid" { return 8; }
    if name == "win_window_title_runtime" || name == "ocw_window_title" { return 9; }
    if name == "win_window_message_runtime" || name == "ocw_message_box" { return 10; }
    return 0;
}
unsafe bool sh28_eval_windows_name(text name) { return sh28_eval_windows_kind(name) != 0; }

unsafe usize sh28_eval_windows_call(usize address, usize count,
    usize a, usize b, usize c, usize d, usize e, usize f, usize g, usize h) {
    usize[8] words = { a, b, c, d, e, f, g, h };
    return sh28_platform_call(address, reinterpret(ptr byte, &words), count);
}

unsafe Sh28EvalWindowsBinding sh28_eval_windows_bind(text library, text symbol) {
    usize module;
    status opened = sh28_platform_library_open(library, out module);
    if !opened.ok { return Sh28EvalWindowsBinding{ module = 0, address = 0, error = 127 }; }
    usize address;
    status resolved = sh28_platform_symbol(module, symbol, out address);
    if !resolved.ok {
        sh28_platform_library_close(module);
        return Sh28EvalWindowsBinding{ module = 0, address = 0, error = 127 };
    }
    return Sh28EvalWindowsBinding{ module = module, address = address, error = 0 };
}

unsafe bool sh28_eval_windows_prepare(ref Sh28Session session) {
    if session.windows_get_last_error != 0 && session.windows_set_last_error != 0 { return true; }
    Sh28EvalWindowsBinding get = sh28_eval_windows_bind("kernel32.dll", "GetLastError");
    if get.error != 0 {
        sh28_error(session, "error[SH28-WINDOWS-ABI]: cannot resolve GetLastError"); return false;
    }
    usize set;
    status resolved = sh28_platform_symbol(get.module, "SetLastError", out set);
    sh28_platform_library_close(get.module);
    if !resolved.ok {
        sh28_error(session, "error[SH28-WINDOWS-ABI]: cannot resolve SetLastError"); return false;
    }
    session.windows_get_last_error = get.address;
    session.windows_set_last_error = set;
    return true;
}

unsafe usize sh28_eval_windows_error(ref Sh28Session session) {
    return sh28_platform_call(session.windows_get_last_error, null, 0) & 4294967295;
}
unsafe void sh28_eval_windows_set_error(ref Sh28Session session, usize code) {
    sh28_platform_call(session.windows_set_last_error, reinterpret(ptr byte, &code), 1);
}
unsafe usize sh28_eval_windows_failure(ref Sh28Session session) {
    usize code = sh28_eval_windows_error(session);
    if code == 0 { return 1; }
    return code;
}
unsafe Sh28EvalWindowsText sh28_eval_windows_failed(usize code) {
    return Sh28EvalWindowsText{ data = null, length = 0, error = code };
}
unsafe usize sh28_eval_windows_read16(ptr byte data, usize unit) {
    return cast(usize, *(data + unit * 2)) + cast(usize, *(data + unit * 2 + 1)) * 256;
}

unsafe Sh28EvalWindowsText sh28_eval_windows_convert(ref Sh28Session session,
    usize input, usize count, bool encode) {
    if count > 2147483647 || (input == 0 && count != 0) { return sh28_eval_windows_failed(87); }
    if count == 0 {
        usize empty_bytes = 1; if encode { empty_bytes = 2; }
        ptr byte empty = sh28_allocate(session, empty_bytes);
        if empty == null { return sh28_eval_windows_failed(8); }
        *empty = cast(byte, 0); if encode { *(empty + 1) = cast(byte, 0); }
        return Sh28EvalWindowsText{ data = empty, length = 0, error = 0 };
    }
    text symbol = "WideCharToMultiByte"; usize flags = 128;
    if encode { symbol = "MultiByteToWideChar"; flags = 8; }
    Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("kernel32.dll", symbol);
    if binding.error != 0 { return sh28_eval_windows_failed(binding.error); }
    usize required = sh28_eval_windows_call(binding.address, 8,
        65001, flags, input, count, 0, 0, 0, 0) & 4294967295;
    if required == 0 {
        usize query_error = sh28_eval_windows_failure(session);
        sh28_platform_library_close(binding.module);
        return sh28_eval_windows_failed(query_error);
    }
    usize bytes = required + 1;
    if encode { bytes = required * 2 + 2; }
    if bytes > 16777216 {
        sh28_platform_library_close(binding.module);
        return sh28_eval_windows_failed(8);
    }
    ptr byte data = sh28_allocate(session, bytes);
    if data == null {
        sh28_platform_library_close(binding.module);
        return sh28_eval_windows_failed(8);
    }
    usize converted = sh28_eval_windows_call(binding.address, 8,
        65001, flags, input, count, resolution_pointer_encode(data), required, 0, 0) & 4294967295;
    usize code = 0;
    if converted != required { code = sh28_eval_windows_failure(session); }
    sh28_platform_library_close(binding.module);
    if code != 0 {
        sh28_release_allocation(session, resolution_pointer_encode(data));
        return sh28_eval_windows_failed(code);
    }
    usize end = required; if encode { end = required * 2; }
    *(data + end) = cast(byte, 0);
    if encode { *(data + end + 1) = cast(byte, 0); }
    return Sh28EvalWindowsText{ data = data, length = required, error = 0 };
}

unsafe Sh28EvalWindowsText sh28_eval_windows_format(ref Sh28Session session, usize code) {
    Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("kernel32.dll", "FormatMessageW");
    if binding.error != 0 { return sh28_eval_windows_failed(binding.error); }
    usize release;
    status resolved = sh28_platform_symbol(binding.module, "LocalFree", out release);
    if !resolved.ok {
        sh28_platform_library_close(binding.module);
        return sh28_eval_windows_failed(127);
    }
    usize message = 0;
    usize units = sh28_eval_windows_call(binding.address, 7,
        4864, 0, code & 4294967295, 0,
        resolution_pointer_encode(reinterpret(ptr byte, &message)), 0, 0, 0) & 4294967295;
    if units == 0 {
        usize error = sh28_eval_windows_failure(session);
        sh28_platform_library_close(binding.module);
        return sh28_eval_windows_failed(error);
    }
    ptr byte wide = resolution_pointer_decode(message);
    while units != 0 {
        usize last = sh28_eval_windows_read16(wide, units - 1);
        if last != 10 && last != 13 { break; }
        units = units - 1;
    }
    Sh28EvalWindowsText result = sh28_eval_windows_convert(session, message, units, false);
    sh28_eval_windows_call(release, 1, message, 0, 0, 0, 0, 0, 0, 0);
    sh28_platform_library_close(binding.module);
    return result;
}

unsafe Sh28EvalWindowsText sh28_eval_windows_title(ref Sh28Session session, usize window) {
    Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("user32.dll", "IsWindow");
    if binding.error != 0 { return sh28_eval_windows_failed(binding.error); }
    usize length_address; usize text_address;
    status length_found = sh28_platform_symbol(binding.module, "GetWindowTextLengthW", out length_address);
    status text_found = sh28_platform_symbol(binding.module, "GetWindowTextW", out text_address);
    if !length_found.ok || !text_found.ok {
        sh28_platform_library_close(binding.module); return sh28_eval_windows_failed(127);
    }
    if sh28_eval_windows_call(binding.address, 1, window, 0, 0, 0, 0, 0, 0, 0) == 0 {
        sh28_platform_library_close(binding.module); return sh28_eval_windows_failed(1400);
    }
    sh28_eval_windows_set_error(session, 0);
    usize length = sh28_eval_windows_call(length_address, 1, window, 0, 0, 0, 0, 0, 0, 0) & 4294967295;
    usize error = 0;
    if length == 0 { error = sh28_eval_windows_error(session); }
    if error != 0 || length > 8388606 {
        if error == 0 { error = 8; }
        sh28_platform_library_close(binding.module); return sh28_eval_windows_failed(error);
    }
    ptr byte wide = memory.alloc(length * 2 + 2);
    if wide == null {
        sh28_platform_library_close(binding.module); return sh28_eval_windows_failed(8);
    }
    sh28_eval_windows_set_error(session, 0);
    usize units = sh28_eval_windows_call(text_address, 3,
        window, resolution_pointer_encode(wide), length + 1, 0, 0, 0, 0, 0) & 4294967295;
    if units == 0 { error = sh28_eval_windows_error(session); }
    Sh28EvalWindowsText result = sh28_eval_windows_failed(error);
    if error == 0 { result = sh28_eval_windows_convert(session, resolution_pointer_encode(wide), units, false); }
    memory.free(wide);
    sh28_platform_library_close(binding.module);
    return result;
}

unsafe void sh28_eval_windows_status(ptr byte destination, usize code) {
    // Empty status message: f1=0. Nonempty messages use a packed text record;
    // f4 remains the aggregate-field key and is never a byte count.
    write_record_field(destination, 0, 0, code);
    write_record_field(destination, 0, 1, 0);
}
unsafe void sh28_eval_windows_out(ptr byte arguments, usize index, usize word) {
    write_record_field(sh28_deref(arguments + index * record_stride()), 0, 0, word);
}
unsafe bool sh28_eval_windows_publish(ref Sh28Session session, ptr byte arguments,
    usize data_index, ptr byte destination, ref Sh28EvalWindowsText value) {
    sh28_eval_windows_status(destination, value.error);
    if value.error == 0 {
        sh28_eval_windows_out(arguments, data_index, resolution_pointer_encode(value.data));
        sh28_eval_windows_out(arguments, data_index + 1, value.length);
    }
    if !session.valid {
        sh28_error(session, "error[SH28-WINDOWS-MEMORY]: session allocation failed"); return false;
    }
    return true;
}

unsafe bool sh28_eval_windows(ref Sh28Session session, text name,
    ptr byte arguments, usize count, ptr byte destination) {
    usize kind = sh28_eval_windows_kind(name);
    usize expected = 0;
    if kind == 1 || kind == 5 || kind == 9 { expected = 3; }
    else if kind == 2 { expected = 4; }
    else if kind == 3 || kind == 7 || kind == 8 { expected = 1; }
    else if kind == 6 { expected = 2; }
    else if kind == 10 { expected = 5; }
    if kind == 0 || count != expected {
        sh28_error(session, "error[SH28-WINDOWS-ABI]: wrong runtime alias or argument count"); return false;
    }
    if session.windows_get_last_error == 0 || session.windows_set_last_error == 0 {
        sh28_error(session, "error[SH28-WINDOWS-ABI]: session Windows bridge was not prepared"); return false;
    }
    usize prior_error = sh28_eval_windows_error(session);
    if kind == 4 { write_record_field(destination, 0, 0, prior_error); return true; }
    usize first = 0; if count != 0 { first = sh28_word(arguments); }
    if kind == 6 {
        write_record_field(destination, 0, 0, first);
        write_record_field(destination, 0, 1, sh28_word(arguments + record_stride()));
        return true;
    }
    if kind == 3 {
        bool released = sh28_release_allocation(session, first);
        sh28_eval_windows_set_error(session, prior_error);
        if !released { sh28_error(session, "error[SH28-WINDOWS-OWNERSHIP]: buffer is not owned by this session"); }
        return released;
    }
    if kind == 1 || kind == 2 {
        usize input = first;
        usize length = sh28_word(arguments + record_stride());
        usize data_index = 2;
        if kind == 1 {
            length = read_record_field(sh28_deref(arguments), 0, 1);
            data_index = 1;
        }
        Sh28EvalWindowsText converted = sh28_eval_windows_convert(session, input, length, kind == 1);
        bool published = sh28_eval_windows_publish(session, arguments, data_index, destination, converted);
        usize error = converted.error; if error == 0 { error = prior_error; }
        sh28_eval_windows_set_error(session, error);
        return published;
    }
    if kind == 5 || kind == 9 {
        Sh28EvalWindowsText value = sh28_eval_windows_failed(1);
        if kind == 5 { value = sh28_eval_windows_format(session, first); }
        else { value = sh28_eval_windows_title(session, first); }
        bool published = sh28_eval_windows_publish(session, arguments, 1, destination, value);
        usize error = value.error; if error == 0 { error = prior_error; }
        sh28_eval_windows_set_error(session, error);
        return published;
    }
    text symbol = "MessageBoxW";
    if kind == 7 { symbol = "GetDesktopWindow"; }
    else if kind == 8 { symbol = "IsWindow"; }
    Sh28EvalWindowsBinding binding = sh28_eval_windows_bind("user32.dll", symbol);
    usize returned = 0; usize call_error = binding.error;
    if call_error == 0 {
        if kind == 7 { returned = sh28_eval_windows_call(binding.address, 0, 0, 0, 0, 0, 0, 0, 0, 0); }
        else if kind == 8 { returned = sh28_eval_windows_call(binding.address, 1, first, 0, 0, 0, 0, 0, 0, 0); }
        else {
            returned = sh28_eval_windows_call(binding.address, 4, first,
                sh28_word(arguments + record_stride()), sh28_word(arguments + 2 * record_stride()),
                sh28_word(arguments + 3 * record_stride()) & 4294967295, 0, 0, 0, 0) & 4294967295;
        }
        if returned == 0 && kind != 8 { call_error = sh28_eval_windows_failure(session); }
        sh28_platform_library_close(binding.module);
    }
    if kind == 8 {
        usize valid = 0; if returned != 0 { valid = 1; }
        write_record_field(destination, 0, 0, valid);
    } else {
        sh28_eval_windows_status(destination, call_error);
        if call_error == 0 {
            usize output = 0; if kind == 10 { output = 4; }
            sh28_eval_windows_out(arguments, output, returned);
        }
    }
    if call_error == 0 { call_error = prior_error; }
    sh28_eval_windows_set_error(session, call_error);
    return session.valid;
}
