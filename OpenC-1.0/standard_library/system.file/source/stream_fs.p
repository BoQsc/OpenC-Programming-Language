import system.memory;
import system.text;

external(c, "SetFilePointerEx") unsafe i32 stream_seek(usize handle, i64 offset, ptr u64 position, u32 origin);

usize stream_handle(ref const File file) {
    ptr byte handle = file.handle;
    unsafe { return *reinterpret(ptr usize, &handle); }
}

export status read_chunk(ref File file, ref memory.Bytes buffer, out usize received) {
    if !file.open || file.handle == null || buffer.length == 0 || buffer.length > 1048576 { return status{code = 2}; }
    u32 count = 0;
    unsafe {
        if transfer_read(stream_handle(file), buffer.data, cast(u32, buffer.length), &count, null) == 0 { return directory_failure(directory_error()); }
    }
    if cast(usize, count) > buffer.length { return status{code = 1001}; }
    received = cast(usize, count); return status{code = 0};
}

export status write_chunk(ref File file, ref const memory.Bytes buffer, usize count) {
    if !file.open || file.handle == null || count > buffer.length || count > 1048576 { return status{code = 2}; }
    usize cursor = 0;
    unsafe {
        while cursor < count {
            u32 written = 0;
            if transfer_write(stream_handle(file), buffer.data + cursor, cast(u32, count - cursor), &written, null) == 0 { return directory_failure(directory_error()); }
            if written == 0 || cast(usize, written) > count - cursor { return status{code = 1001}; }
            cursor = cursor + cast(usize, written);
        }
    }
    return status{code = 0};
}

export status seek(ref File file, i64 offset, u32 origin, out u64 position) {
    if !file.open || file.handle == null || origin > 2 || (origin == 0 && offset < 0) { return status{code = 2}; }
    u64 selected = 0;
    unsafe { if stream_seek(stream_handle(file), offset, &selected, origin) == 0 { return directory_failure(directory_error()); } }
    position = selected; return status{code = 0};
}

export resource Lines {
    own ptr byte data;
    usize handle;
    usize capacity;
    usize line_limit;
    usize cursor;
    usize available;
    bool eof;
    bool failed;
}

export status open_lines(text path, usize chunk_bytes, usize line_limit, out Lines result) {
    if !transfer_path_valid(path) || chunk_bytes == 0 || chunk_bytes > 1048576 || line_limit > 1048576 { return status{code = 2}; }
    memory.Bytes wide; status encoded = windows_path(path, out wide); if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(wide);
    usize handle; unsafe { handle = transfer_open(wide.data, 2147483648, 1, null, 3, 128, 0); }
    if handle == ~cast(usize, 0) { unsafe { return directory_failure(directory_error()); } }
    ptr byte data = directory_allocate(chunk_bytes + line_limit + 1, 8);
    result = Lines{own data = data, handle = handle, capacity = chunk_bytes, line_limit = line_limit, cursor = 0, available = 0, eof = false, failed = false};
    return status{code = 0};
}

export void close_lines(own Lines lines) {
    transfer_handle_close(lines.handle); directory_release(lines.data);
}

export status next_line(ref Lines lines, out text result) {
    if lines.failed { return status{code = 2}; }
    usize count = 0; bool terminated = false;
    unsafe {
        while true {
            if lines.cursor == lines.available {
                if lines.eof { break; }
                u32 received = 0;
                if transfer_read(lines.handle, lines.data, cast(u32, lines.capacity), &received, null) == 0 {
                    lines.failed = true; return directory_failure(directory_error());
                }
                if cast(usize, received) > lines.capacity { lines.failed = true; return status{code = 1001}; }
                lines.cursor = 0; lines.available = cast(usize, received);
                if received == 0 { lines.eof = true; break; }
            }
            byte character = *(lines.data + lines.cursor); lines.cursor = lines.cursor + 1;
            if character == cast(byte, 10) { terminated = true; break; }
            if count == lines.line_limit + 1 { lines.failed = true; return status{code = 2}; }
            *(lines.data + lines.capacity + count) = character; count = count + 1;
        }
        if !terminated && count == 0 { return status{code = 1}; }
        if terminated && count > 0 && *(lines.data + lines.capacity + count - 1) == cast(byte, 13) { count = count - 1; }
    }
    if count > lines.line_limit { lines.failed = true; return status{code = 2}; }
    memory.Bytes buffer; status allocated = memory.allocate(count, out buffer);
    if !allocated.ok { lines.failed = true; return allocated; }
    scope memory.bytes_destroy(buffer);
    unsafe { usize cursor = 0; while cursor < count { *(buffer.data + cursor) = *(lines.data + lines.capacity + cursor); cursor = cursor + 1; } }
    status decoded = text.decode_utf8(buffer, out result);
    if !decoded.ok { lines.failed = true; return status{code = 3}; }
    return status{code = 0};
}
