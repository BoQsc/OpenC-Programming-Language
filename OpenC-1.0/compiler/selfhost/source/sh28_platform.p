import system.io;
import system.memory;
import system.text;

// Small, private Win64 bridge. The native backend replaces these bodies;
// the portable bodies permit bootstrap continuity with a prior OpenC seed.
unsafe usize sh28_platform_word(ptr byte value) { return 0; }
unsafe ptr byte sh28_platform_pointer(usize value) { return null; }
unsafe usize sh28_platform_call(usize address, ptr byte arguments, usize count) { return 0; }
unsafe usize sh28_gui_callback_address() { return 0; }
unsafe usize sh28_gui_cached_context(usize window) { return 0; }
unsafe usize sh28_platform_read_byte() { return 256; }
unsafe bool sh28_platform_is_terminal() { return false; }

unsafe void sh28_platform_prepare_console() {
    usize kernel;
    status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return; }
    scope sh28_platform_library_close(kernel);
    usize get_handle; usize get_type; usize attach; usize set_handle;
    status got = sh28_platform_symbol(kernel, "GetStdHandle", out get_handle);
    status typed = sh28_platform_symbol(kernel, "GetFileType", out get_type);
    status attached = sh28_platform_symbol(kernel, "AttachConsole", out attach);
    status setter = sh28_platform_symbol(kernel, "SetStdHandle", out set_handle);
    if !got.ok || !typed.ok || !attached.ok || !setter.ok { return; }
    ptr byte saved = memory.alloc(24);
    ptr byte valid = memory.alloc(24);
    ptr byte args = memory.alloc(24);
    scope memory.free(saved); scope memory.free(valid); scope memory.free(args);
    if saved == null || valid == null || args == null { return; }
    usize index = 0;
    bool needs_attachment = false;
    while index < 3 {
        memory.store_usize(args, 4294967286 - index);
        usize handle = sh28_platform_call(get_handle, args, 1);
        memory.store_usize(saved + index * 8, handle);
        memory.store_usize(args, handle);
        usize type = sh28_platform_call(get_type, args, 1);
        usize exists = 0;
        if handle != 0 && handle != ~cast(usize, 0) && type != 0 {
            exists = 1;
        } else { needs_attachment = true; }
        if type == 2 { needs_attachment = true; }
        memory.store_usize(valid + index * 8, exists);
        index = index + 1;
    }
    if !needs_attachment { return; }
    memory.store_usize(args, 4294967295);
    if sh28_platform_call(attach, args, 1) == 0 { return; }
    index = 0;
    while index < 3 {
        if memory.load_usize(valid + index * 8) != 0 {
            memory.store_usize(args, 4294967286 - index);
            memory.store_usize(args + 8, memory.load_usize(saved + index * 8));
            sh28_platform_call(set_handle, args, 2);
        }
        index = index + 1;
    }
}

// Implicit Windows launch: 0 = redirected/help, 1 = existing console/help,
// 2 = a newly allocated console/GUI. A one-entry query is sufficient: the
// documented result is the required process count when the buffer is small.
// Check all standard handles so redirecting any stream stays noninteractive.
unsafe usize sh28_platform_default_host() {
    usize kernel;
    status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return 0; }
    scope sh28_platform_library_close(kernel);
    usize get_handle; usize get_mode; usize get_processes;usize get_type;
    status found_handle = sh28_platform_symbol(kernel, "GetStdHandle", out get_handle);
    status found_mode = sh28_platform_symbol(kernel, "GetConsoleMode", out get_mode);
    status found_processes = sh28_platform_symbol(kernel, "GetConsoleProcessList", out get_processes);
    status found_type=sh28_platform_symbol(kernel,"GetFileType",out get_type);
    if !found_handle.ok || !found_mode.ok || !found_processes.ok || !found_type.ok {
        return 0;
    }
    ptr byte args = memory.alloc(24);
    if args == null { return 0; }
    scope memory.free(args);
    ptr byte result = memory.alloc(8);
    if result == null { return 0; }
    scope memory.free(result);
    usize stream = 0;
    while stream < 3 {
        write_usize(args, 0, 4294967286 - stream);
        usize handle = sh28_platform_call(get_handle, args, 1);
        write_usize(args, 0, handle);
        write_usize(args, 8, sh28_platform_word(result));
        if sh28_platform_call(get_mode, args, 2) == 0 {
            write_usize(args,0,handle);if sh28_platform_call(get_type,args,1)!=0 {return 0;}
        }
        stream = stream + 1;
    }
    write_usize(args, 0, sh28_platform_word(result));
    write_usize(args, 8, 1);
    usize clients = sh28_platform_call(get_processes, args, 2);
    if clients == 0 || clients == 1 { return 2; }
    // Unknown console ownership must never detach an existing terminal.
    return 1;
}

unsafe void sh28_platform_detach_owned_console() {
    // Recheck ownership immediately before detaching. Never close or hide a
    // window belonging to a terminal host or another attached client.
    if sh28_platform_default_host() != 2 { return; }
    usize kernel;
    status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return; }
    scope sh28_platform_library_close(kernel);
    usize detach;
    status found = sh28_platform_symbol(kernel, "FreeConsole", out detach);
    if found.ok {
        sh28_platform_call(detach, null, 0);
    }
}

external(c, "ocw_library_load_system") status win_resources_load_runtime(
    ptr const byte name, out usize module
);
external(c, "ocw_library_symbol") status win_resources_symbol_runtime(
    usize module, ptr const byte name, out usize address
);
external(c, "ocw_library_close") void win_resources_close_runtime(usize module);

// Returns owned UTF-16LE storage, including a zero terminator. Decode valid
// UTF-8 explicitly; no narrowing conversion or locale-dependent codepage.
unsafe ptr byte sh28_platform_path_utf16(text value) {
    if text.byte_length(value) < 248 { return sh28_platform_utf16(value); }
    DBuffer name = coff_io_path(value); ptr byte result = null;
    if name.ok { result = sh28_platform_utf16(d_buffer_text(name)); }
    d_buffer_destroy(name); return result;
}

unsafe ptr byte sh28_platform_utf16(text value) {
    usize length = text.byte_length(value);
    if length > 1048576 { return null; }
    ptr byte data = memory.alloc(length * 2 + 10);
    if data == null { return null; }
    usize index = 0;
    usize output = 0;
    bool valid = true;
    while index < length && valid {
        usize first = cast(usize, byte_at_or_zero(value, index));
        usize scalar = first;
        usize count = 1;
        usize minimum = 0;
        if first >= 194 && first <= 223 { scalar = first & 31; count = 2; minimum = 128; }
        else if first >= 224 && first <= 239 { scalar = first & 15; count = 3; minimum = 2048; }
        else if first >= 240 && first <= 244 { scalar = first & 7; count = 4; minimum = 65536; }
        else if first >= 128 { valid = false; }
        if count > length - index { valid = false; }
        usize at = 1;
        while valid && at < count {
            usize continuation = cast(usize, byte_at_or_zero(value, index + at));
            if continuation < 128 || continuation > 191 { valid = false; }
            else { scalar = scalar * 64 + (continuation & 63); }
            at = at + 1;
        }
        if scalar < minimum || scalar > 1114111 ||
            (scalar >= 55296 && scalar <= 57343) || scalar == 0 { valid = false; }
        if valid {
            if scalar > 65535 {
                scalar = scalar - 65536;
                usize high = 55296 + (scalar >> 10);
                *(data + output) = cast(byte, high & 255);
                *(data + output + 1) = cast(byte, high >> 8);
                output = output + 2;
                scalar = 56320 + (scalar & 1023);
            }
            *(data + output) = cast(byte, scalar & 255);
            *(data + output + 1) = cast(byte, scalar >> 8);
            output = output + 2;
            index = index + count;
        }
    }
    if !valid { memory.free(data); return null; }
    *(data + output) = cast(byte, 0);
    *(data + output + 1) = cast(byte, 0);
    return data;
}

unsafe status sh28_platform_library_open(text name, out usize module) {
    ptr byte wide = sh28_platform_utf16(name);
    if wide == null { return status{ code = 1 }; }
    scope memory.free(wide);
    usize handle;
    status loaded = win_resources_load_runtime(wide, out handle);
    if !loaded.ok { return loaded; }
    module = handle;
    return status{ code = 0 };
}

unsafe status sh28_platform_symbol(usize module, text name, out usize address) {
    usize length = text.byte_length(name);
    if length == 0 || length > 255 || module == 0 { return status{ code = 1 }; }
    ptr byte ascii = memory.alloc(length + 1);
    if ascii == null { return status{ code = 1 }; }
    scope memory.free(ascii);
    usize index = 0;
    while index < length {
        u8 value = byte_at_or_zero(name, index);
        if value == 0 || value > 127 { return status{ code = 1 }; }
        *(ascii + index) = cast(byte, value);
        index = index + 1;
    }
    *(ascii + length) = cast(byte, 0);
    usize resolved_address;
    status resolved = win_resources_symbol_runtime(module, ascii, out resolved_address);
    if !resolved.ok { return resolved; }
    address = resolved_address;
    return status{ code = 0 };
}

unsafe void sh28_platform_library_close(usize module) {
    if module != 0 { win_resources_close_runtime(module); }
}

// On success the returned text owns its buffer. Call release_text after use.
unsafe status sh28_platform_read_line(out text line) {
    text result;
    if sh28_platform_is_terminal() {
        text console_line;
        status read = sh28_platform_read_console_line(out console_line);
        if !read.ok { return read; }
        result = console_line;
    } else {
        text pipe_line;
        status pipe_read = sh28_platform_read_pipe_line(out pipe_line);
        if !pipe_read.ok { return pipe_read; }
        result = pipe_line;
    }
    line = result; return status{code = 0};
}

unsafe status sh28_platform_read_pipe_line(out text line) {
    DBuffer buffer = d_buffer_create(65537);
    while buffer.ok && buffer.length < 65537 {
        usize value = sh28_platform_read_byte();
        if value >= 256 {
            if buffer.length == 0 { d_buffer_destroy(buffer); return status{ code = 1 }; }
            break;
        }
        if value == 10 { break; }
        if value != 13 { d_put_byte(buffer, cast(u8, value)); }
    }
    if !buffer.ok || buffer.length >= 65537 { d_buffer_destroy(buffer); return status{ code = 2 }; }
    line = d_buffer_text(buffer);
    return status{ code = 0 };
}

unsafe void sh28_platform_put_scalar(ref DBuffer buffer, usize scalar) {
    if scalar < 128 { d_put_byte(buffer, cast(u8, scalar)); }
    else if scalar < 2048 {
        d_put_byte(buffer, cast(u8, (scalar >> 6) | cast(usize, 192)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    } else if scalar < 65536 {
        d_put_byte(buffer, cast(u8, (scalar >> 12) | cast(usize, 224)));
        d_put_byte(buffer, cast(u8, ((scalar >> 6) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    } else {
        d_put_byte(buffer, cast(u8, (scalar >> 18) | cast(usize, 240)));
        d_put_byte(buffer, cast(u8, ((scalar >> 12) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, ((scalar >> 6) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    }
}

// ReadConsoleW keeps input Unicode independent of the console's code page.
// Pipes retain their exact UTF-8 bytes. No shared console settings are changed.
unsafe status sh28_platform_read_console_line(out text line) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return status{code = 1}; }
    scope sh28_platform_library_close(kernel);
    usize get_input; status found_input = sh28_platform_symbol(kernel, "GetStdHandle", out get_input);
    usize read_console; status found_read = sh28_platform_symbol(kernel, "ReadConsoleW", out read_console);
    if !found_input.ok || !found_read.ok { return status{code = 1}; }
    ptr byte arguments = memory.alloc(48); scope memory.free(arguments);
    ptr byte wide = memory.alloc(65536); scope memory.free(wide);
    if arguments == null || wide == null { return status{code = 1}; }
    write_usize(arguments, 0, ~cast(usize, 9));
    usize handle = sh28_platform_call(get_input, arguments, 1);
    DBuffer buffer = d_buffer_create(65537);
    usize failure = 0; usize pending = 0; bool complete = false;
    while buffer.ok && !complete && failure == 0 {
        write_usize(arguments, 0, handle);
        write_usize(arguments, 8, sh28_platform_word(wide));
        write_usize(arguments, 16, 32768);
        write_usize(arguments, 24, sh28_platform_word(arguments + 40));
        write_usize(arguments, 32, 0); write_usize(arguments, 40, 0);
        usize received = sh28_platform_call(read_console, arguments, 5);
        usize units = read_usize(arguments, 40);
        if (received & 4294967295) == 0 || units == 0 {
            if buffer.length == 0 { failure = 1; } else { complete = true; }
        } else if units > 32768 { failure = 2; }
        usize index = 0;
        while failure == 0 && !complete && index < units && buffer.ok {
            usize scalar = cast(usize, *(wide + index * 2)) | (cast(usize, *(wide + index * 2 + 1)) << 8);
            index = index + 1;
            if pending != 0 {
                if scalar >= 56320 && scalar <= 57343 {
                    scalar = 65536 + (pending - 55296) * 1024 + scalar - 56320;
                } else { sh28_platform_put_scalar(buffer, 65533); }
                pending = 0;
            }
            if scalar >= 55296 && scalar <= 56319 { pending = scalar; }
            else if scalar == 13 || scalar == 10 { complete = true; }
            else if scalar == 26 && buffer.length == 0 { failure = 1; }
            else {
                if scalar >= 56320 && scalar <= 57343 { scalar = 65533; }
                sh28_platform_put_scalar(buffer, scalar);
            }
        }
    }
    if !buffer.ok || buffer.length > 65536 { failure = 2; }
    if failure != 0 {
        d_buffer_destroy(buffer);
        if failure == 1 { return status{code = 1}; }
        return status{code = 2};
    }
    line = d_buffer_text(buffer); return status{code = 0};
}

unsafe void sh28_platform_release_text(text value) {
    ptr byte representation = reinterpret(ptr byte, &value);
    usize address = read_usize(representation, 0);
    if address != 0 { memory.free(sh28_platform_pointer(address)); }
}
