import system.io;
import system.memory;
import system.text;

write_prompt("What is your name? ");
text name;
status entered = read_line(out name);
if entered.ok {
    if text.length(name) == 0 {
        io.println("Hello, stranger!");
    } else {
        io.print("Hello, ");
        io.print(name);
        io.println("!");
    }
} else if entered.code == 1 {
    io.println("No input received.");
} else if entered.code == 2 {
    io.println("Input is too long.");
} else {
    io.println("Could not read valid text.");
}

external(c, "GetStdHandle") unsafe usize standard_handle(u32 kind);
external(c, "GetConsoleMode") unsafe i32 console_mode(usize handle, ptr u32 mode);
external(c, "GetLastError") unsafe u32 last_error();
external(c, "ReadConsoleW") unsafe i32 read_console(
    usize handle, ptr byte buffer, u32 capacity, ptr u32 received, ptr byte reserved);
external(c, "ReadFile") unsafe i32 read_file(
    usize handle, ptr byte buffer, u32 capacity, ptr u32 received, ptr byte overlapped);
external(c, "WriteFile") unsafe i32 write_file(
    usize handle, ptr const byte buffer, u32 length, ptr u32 written, ptr byte overlapped);
external(c, "WideCharToMultiByte") unsafe i32 to_utf8(
    u32 page, u32 flags, ptr const byte wide, i32 units,
    ptr byte utf8, i32 capacity, ptr byte fallback, ptr byte used_fallback);

void write_prompt(text message) {
    memory.Bytes bytes;
    status encoded = text.encode_utf8(message, out bytes);
    if !encoded.ok { return; }
    scope memory.bytes_destroy(bytes);
    unsafe {
        usize output = standard_handle(4294967285);
        usize offset = 0;
        while offset < bytes.length {
            u32 written = 0;
            if write_file(output, bytes.data + offset, cast(u32, bytes.length - offset), &written, null) == 0 || written == 0 { return; }
            offset = offset + cast(usize, written);
        }
    }
}

status read_line(out text line) {
    memory.Bytes buffer;
    status allocated = memory.allocate(1024, out buffer);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer);
    usize length = 0;
    unsafe {
        usize input = standard_handle(4294967286);
        u32 mode = 0;
        if console_mode(input, &mode) != 0 {
            memory.Bytes wide;
            status wide_allocated = memory.allocate(2054, out wide);
            if !wide_allocated.ok { return wide_allocated; }
            scope memory.bytes_destroy(wide);
            u32 units = 0;
            if read_console(input, wide.data, 1027, &units, null) == 0 {
                return status{code = 3};
            }
            if units == 0 { return status{code = 1}; }
            if units == 1027 { return status{code = 2}; }
            while units > 0 {
                usize offset = cast(usize, units - 1) * 2;
                byte ending = *(wide.data + offset);
                if *(wide.data + offset + 1) != cast(byte, 0) ||
                    (ending != cast(byte, 10) && ending != cast(byte, 13)) { break; }
                units = units - 1;
            }
            if units > 0 {
                i32 converted = to_utf8(65001, 128, wide.data, cast(i32, units),
                    buffer.data, 1024, null, null);
                if converted <= 0 {
                    if last_error() == 122 { return status{code = 2}; }
                    return status{code = 3};
                }
                length = cast(usize, converted);
            }
        } else {
            while true {
                byte next = cast(byte, 0);
                u32 received = 0;
                if read_file(input, &next, 1, &received, null) == 0 {
                    u32 error = last_error();
                    if error != 109 && error != 38 { return status{code = 3}; }
                    received = 0;
                }
                if received == 0 {
                    if length == 0 { return status{code = 1}; }
                    break;
                }
                if next == cast(byte, 10) { break; }
                if next != cast(byte, 13) {
                    if length == 1024 { return status{code = 2}; }
                    *(buffer.data + length) = next;
                    length = length + 1;
                }
            }
        }
    }
    buffer.length = length;
    status decoded = text.decode_utf8(buffer, out line);
    if !decoded.ok { return status{code = 3}; }
    return status{code = 0};
}
