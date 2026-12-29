import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct DBuffer {
    ptr byte data;
    usize length;
    usize capacity;
    bool ok;
}

struct DScopeState {
    usize next;
}

struct DCompilerCallSpan {
    bool found;
    text source;
    usize start;
    usize length;
}

struct WinmdSha256 { u32 a; u32 b; u32 c; u32 d; u32 e; u32 f; u32 g; u32 h; }

unsafe usize read_usize(ptr byte data, usize offset) { return memory.load_usize(data + offset); }
unsafe void write_usize(ptr byte data, usize offset, usize value) { memory.store_usize(data + offset, value); }

unsafe DBuffer d_buffer_create(usize capacity) {
    return DBuffer{
        data = memory.alloc(capacity),
        length = 0,
        capacity = capacity,
        ok = true
    };
}

unsafe void d_buffer_destroy(ref DBuffer buffer) {
    memory.free(buffer.data);
    buffer.length = 0;
    buffer.capacity = 0;
    buffer.ok = false;
}

unsafe void d_buffer_destroy_owner(ptr byte owner) {
    ref DBuffer buffer = *(reinterpret(ptr DBuffer, owner));
    d_buffer_destroy(buffer);
}

unsafe void d_put_byte(ref DBuffer buffer, u8 value) {
    if !buffer.ok || buffer.length >= buffer.capacity {
        buffer.ok = false;
        return;
    }
    *(buffer.data + buffer.length) = cast(byte, value);
    buffer.length = buffer.length + 1;
}

unsafe void d_put(ref DBuffer buffer, text value) {
    usize length = text.byte_length(value);
    if !buffer.ok || buffer.length > buffer.capacity ||
        length > buffer.capacity - buffer.length {
        buffer.ok = false;
        return;
    }
    text.copy_utf8_unchecked(buffer.data + buffer.length, value);
    buffer.length = buffer.length + length;
}

unsafe void d_put_raw(
    ref DBuffer buffer,
    ptr byte source,
    usize length
) {
    if !buffer.ok || buffer.length > buffer.capacity ||
        length > buffer.capacity - buffer.length {
        buffer.ok = false;
        return;
    }
    text.copy_utf8_unchecked(
        buffer.data + buffer.length,
        text.from_utf8(source, length)
    );
    buffer.length = buffer.length + length;
}

unsafe void d_put_slice(
    ref DBuffer buffer,
    text value,
    usize start,
    usize length
) {
    if !buffer.ok || buffer.length > buffer.capacity ||
        length > buffer.capacity - buffer.length {
        buffer.ok = false;
        return;
    }
    text.copy_utf8_slice_unchecked(
        buffer.data + buffer.length, value, start, length
    );
    buffer.length = buffer.length + length;
}

unsafe void d_put_mangled_slice(
    ref DBuffer buffer,
    text value,
    usize start,
    usize length
) {
    usize index = 0;
    while index < length {
        u8 octet = byte_at_or_zero(value, start + index);
        if octet == 46 { octet = 95; }
        d_put_byte(buffer, octet);
        index = index + 1;
    }
}

unsafe void d_put_usize(ref DBuffer buffer, usize value) {
    if value == 0 {
        d_put_byte(buffer, 48);
        return;
    }
    usize divisor = 1;
    usize remaining = value;
    while remaining >= 10 {
        divisor = divisor * 10;
        remaining = remaining / 10;
    }
    while divisor != 0 {
        d_put_byte(buffer, cast(u8, 48 + (value / divisor) % 10));
        divisor = divisor / 10;
    }
}

unsafe text d_buffer_text(ref DBuffer buffer) {
    return text.from_utf8(buffer.data, buffer.length);
}


u8 byte_at_or_zero(text value, usize index) { if index >= text.byte_length(value) { return 0; } unsafe { return text.byte_at_unchecked(value, index); } }

bool starts_with_ascii(text source, usize start, text expected) { if start > text.byte_length(source) || text.byte_length(expected) > text.byte_length(source) - start { return false; } usize index = 0; while index < text.byte_length(expected) { if byte_at_or_zero(source, start + index) != byte_at_or_zero(expected, index) { return false; } index = index + 1; } return true; }

unsafe void native_put_quoted(ref DBuffer output, text value) { d_put(output, "\""); d_put(output, value); d_put(output, "\""); }

unsafe usize sh28_platform_word(ptr byte value) { return 0; }
unsafe ptr byte sh28_platform_pointer(usize value) { return null; }
unsafe usize sh28_platform_call(usize address, ptr byte arguments, usize count) { return 0; }

external(c, "ocw_library_load_system") status win_resources_load_runtime(
    ptr const byte name, out usize module
);
external(c, "ocw_library_symbol") status win_resources_symbol_runtime(
    usize module, ptr const byte name, out usize address
);
external(c, "ocw_library_close") void win_resources_close_runtime(usize module);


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


unsafe usize sh28_address(ptr byte value) { return memory.load_usize(reinterpret(ptr byte, &value)); }
unsafe ptr byte sh28_pointer(usize value) { ptr byte result = null; memory.store_usize(reinterpret(ptr byte, &result), value); return result; }
unsafe void sh28_u32(ptr byte value, usize offset, usize number) { usize index = 0; while index < 4 { *(value + offset + index) = cast(byte, number % 256); number = number / 256; index = index + 1; } }
