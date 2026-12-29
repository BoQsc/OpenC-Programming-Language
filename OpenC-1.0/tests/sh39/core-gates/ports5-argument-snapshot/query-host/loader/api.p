import system.memory;
import system.text;
unsafe usize sh28_platform_call(usize address, ptr byte arguments, usize count) { return 0; }

unsafe ptr byte sh28_platform_pointer(usize value) { return null; }

// Small, private Win64 bridge. The native backend replaces these bodies;
// the portable bodies permit bootstrap continuity with a prior OpenC seed.
unsafe usize sh28_platform_word(ptr byte value) { return 0; }

unsafe void sh28_platform_library_close(usize module) {
    if module != 0 { win_resources_close_runtime(module); }
}

external(c, "ocw_library_close") void win_resources_close_runtime(usize module);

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

external(c, "ocw_library_symbol") status win_resources_symbol_runtime(
    usize module, ptr const byte name, out usize address
);

u8 byte_at_or_zero(text source, usize index) {
    if index >= text.byte_length(source) {
        return 0;
    }
    return text.byte_at_unchecked(source, index);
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

external(c, "ocw_library_load_system") status win_resources_load_runtime(
    ptr const byte name, out usize module
);

// Returns owned UTF-16LE storage, including a zero terminator. Decode valid
// UTF-8 explicitly; no narrowing conversion or locale-dependent codepage.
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

unsafe usize argument_api(text name, ptr byte arguments, usize count) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return 0; }
    usize address; status found = sh28_platform_symbol(kernel, name, out address); usize returned = 0; if found.ok { returned = sh28_platform_call(address, arguments, count); } sh28_platform_library_close(kernel); return returned;
}

