import system.memory;
import system.text;

external(c, "oc_io_print_text") void runtime_print_text(text value);
external(c, "oc_io_println_text") void runtime_println_text(text value);
external(c, "oc_io_print_i64") void runtime_print_i64(i64 value);
external(c, "oc_io_print_u64") void runtime_print_u64(u64 value);
external(c, "oc_io_print_bool") void runtime_print_bool(bool value);
external(c, "oc_io_error_text") void runtime_error_text(text value);

export void print(text value) {
    runtime_print_text(value);
}

export void println(text value) {
    runtime_println_text(value);
}

export void print(i8 value) { runtime_print_i64(value); }
export void print(i16 value) { runtime_print_i64(value); }
export void print(i32 value) { runtime_print_i64(value); }
export void print(i64 value) { runtime_print_i64(value); }
export void print(u8 value) { runtime_print_u64(value); }
export void print(u16 value) { runtime_print_u64(value); }
export void print(u32 value) { runtime_print_u64(value); }
export void print(u64 value) { runtime_print_u64(value); }
export void print(isize value) { runtime_print_i64(value); }
export void print(usize value) { runtime_print_u64(value); }
export void print(bool value) { runtime_print_bool(value); }
export void print(f64 value) {
    text formatted; status converted = text.format_f64(value, out formatted);
    if converted.ok { runtime_print_text(formatted); } else { runtime_error_text("Could not format floating-point value\n"); }
}
export void print(f32 value) { print(cast(f64, value)); }

export void error(text value) {
    runtime_error_text(value);
}

external(c, "GetStdHandle") unsafe usize input_handle(u32 kind);
external(c, "GetConsoleMode") unsafe i32 input_mode(usize handle, ptr u32 mode);
external(c, "ReadFile") unsafe i32 input_read(usize handle, ptr byte buffer, u32 capacity, ptr u32 received, ptr byte overlapped);
external(c, "ReadConsoleW") unsafe i32 input_read_wide(usize handle, ptr byte buffer, u32 capacity, ptr u32 received, ptr byte reserved);
external(c, "WideCharToMultiByte") unsafe i32 input_utf8(u32 page, u32 flags, ptr const byte wide, i32 units, ptr byte buffer, i32 capacity, ptr byte fallback, ptr byte used_fallback);
external(c, "GetLastError") unsafe u32 input_error();
external(c, "WriteFile") unsafe i32 output_write(usize handle, ptr const byte buffer, u32 count, ptr u32 written, ptr byte overlapped);

export status write_chunk(ref const memory.Bytes buffer, usize count, bool diagnostic) {
    if count > buffer.length || count > 1048576 { return status{code = 2}; }
    unsafe {
        u32 kind = 4294967285; if diagnostic { kind = 4294967284; }
        usize handle = input_handle(kind); u32 mode = 0;
        if input_mode(handle, &mode) != 0 { return status{code = 4}; }
        usize offset = 0;
        while offset < count {
            u32 written = 0;
            if output_write(handle, buffer.data + offset, cast(u32, count - offset), &written, null) == 0 || written == 0 { return status{code = 3}; }
            offset = offset + cast(usize, written);
        }
        return status{code = 0};
    }
}

export status read_chunk(ref memory.Bytes buffer, out usize received) {
    if buffer.length == 0 || buffer.length > 1048576 { return status{code = 2}; }
    unsafe {
        usize handle = input_handle(4294967286);
        u32 mode = 0;
        if input_mode(handle, &mode) != 0 { return status{code = 4}; }
        u32 count = 0;
        if input_read(handle, buffer.data, cast(u32, buffer.length), &count, null) == 0 {
            u32 error_code = input_error();
            if error_code == 109 || error_code == 38 { received = 0; return status{code = 0}; }
            return status{code = 3};
        }
        received = cast(usize, count);
        return status{code = 0};
    }
}

export status read_line(out text value) {
    memory.Bytes buffer;
    status allocated = memory.allocate(65536, out buffer);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer);
    usize length = 0;
    unsafe {
        usize handle = input_handle(4294967286);
        u32 mode = 0;
        if input_mode(handle, &mode) != 0 {
            memory.Bytes wide;
            status wide_allocated = memory.allocate(131074, out wide);
            if !wide_allocated.ok { return wide_allocated; }
            scope memory.bytes_destroy(wide);
            usize units = 0;
            while true {
                u32 count = 0;
                ptr byte unit = wide.data + units * 2;
                if input_read_wide(handle, unit, 1, &count, null) == 0 { return status{code = 3}; }
                if count == 0 { if units == 0 { return status{code = 1}; } break; }
                if *unit == cast(byte, 10) && *(unit + 1) == cast(byte, 0) { break; }
                if units == 65536 { return status{code = 2}; }
                units = units + 1;
            }
            if units > 0 && *(wide.data + (units - 1) * 2) == cast(byte, 13) && *(wide.data + (units - 1) * 2 + 1) == cast(byte, 0) { units = units - 1; }
            if units > 0 {
                i32 converted = input_utf8(65001, 128, wide.data, cast(i32, units), buffer.data, 65536, null, null);
                if converted <= 0 { if input_error() == 122 { return status{code = 2}; } return status{code = 3}; }
                length = cast(usize, converted);
            }
        } else {
            while true {
                byte next = cast(byte, 0); u32 count = 0;
                if input_read(handle, &next, 1, &count, null) == 0 {
                    u32 error_code = input_error();
                    if error_code != 109 && error_code != 38 { return status{code = 3}; }
                    count = 0;
                }
                if count == 0 { if length == 0 { return status{code = 1}; } break; }
                if next == cast(byte, 10) { break; }
                if length == 65536 { return status{code = 2}; }
                *(buffer.data + length) = next; length = length + 1;
            }
            if length > 0 && *(buffer.data + length - 1) == cast(byte, 13) { length = length - 1; }
        }
    }
    buffer.length = length;
    status decoded = text.decode_utf8(buffer, out value);
    if !decoded.ok { return status{code = 3}; }
    return status{code = 0};
}
