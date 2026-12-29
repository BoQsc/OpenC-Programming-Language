import system.memory;
import system.text;

struct Sh39ReleaseInput { usize handle; ptr byte buffer; usize cursor; usize available; usize remaining; usize consumed; bool ok; }
struct Sh39ReleaseSink { usize handle; ptr byte buffer; usize filled; usize produced; usize limit; usize crc; Sh39ReleaseHash hash; bool ok; }

unsafe status sh39_release_stream_open(text filename, out usize handle, out usize length) {
    return sh39_release_stream_open_limit(filename, 536870912, out handle, out length);
}

unsafe status sh39_release_stream_open_limit(text filename, usize limit, out usize handle, out usize length) {
    if limit == 0 || limit > 4294967294 { return status{code = 2}; }
    usize attributes = sh39_library_attributes(filename);
    if attributes == 4294967295 || (attributes & 1040) != 0 { return status{code = 2}; }
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return status{code = 3}; } scope memory.free(wide);
    usize[7] arguments = {sh28_platform_word(wide), 2147483648, 1, 0, 3, 136315008, 0}; usize opened = 0;
    status called = sh39_host_call("CreateFileW", reinterpret(ptr byte, &arguments), 7, opened);
    if !called.ok || opened == 0 || opened == ~cast(usize, 0) { return status{code = 3}; }
    u64 size = 0; usize[2] query = {opened, sh28_platform_word(reinterpret(ptr byte, &size))}; usize returned = 0;
    status measured = sh39_host_call("GetFileSizeEx", reinterpret(ptr byte, &query), 2, returned);
    if !measured.ok || returned == 0 || size > cast(u64, limit) { sh39_release_handle_close(opened); return status{code = 2}; }
    handle = opened; length = cast(usize, size); return status{code = 0};
}

unsafe bool sh39_release_stream_seek(usize handle, usize offset) {
    usize[4] arguments = {handle, offset, 0, 0}; usize returned = 0;
    status moved = sh39_host_call("SetFilePointerEx", reinterpret(ptr byte, &arguments), 4, returned);
    return moved.ok && returned != 0;
}

unsafe bool sh39_release_stream_read(usize handle, ptr byte data, usize length) {
    usize cursor = 0;
    while cursor < length {
        usize amount = length - cursor; if amount > 65536 { amount = 65536; } u32 received = 0; usize returned = 0;
        usize[5] arguments = {handle, sh28_platform_word(data + cursor), amount, sh28_platform_word(reinterpret(ptr byte, &received)), 0};
        status read = sh39_host_call("ReadFile", reinterpret(ptr byte, &arguments), 5, returned);
        if !read.ok || returned == 0 || received == 0 || cast(usize, received) > amount { return false; }
        cursor = cursor + cast(usize, received);
    }
    return true;
}

unsafe bool sh39_release_stream_write(usize handle, ptr byte data, usize length) {
    usize cursor = 0;
    while cursor < length {
        u32 written = 0; usize returned = 0;
        usize[5] arguments = {handle, sh28_platform_word(data + cursor), length - cursor, sh28_platform_word(reinterpret(ptr byte, &written)), 0};
        status write = sh39_host_call("WriteFile", reinterpret(ptr byte, &arguments), 5, returned);
        if !write.ok || returned == 0 || written == 0 || cast(usize, written) > length - cursor { return false; }
        cursor = cursor + cast(usize, written);
    }
    return true;
}

unsafe status sh39_release_stream_create(text filename, out usize handle) {
    return sh39_release_stream_create_access(filename, 1073741824, out handle);
}

unsafe status sh39_release_stream_create_access(text filename, usize access, out usize handle) {
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return status{code = 3}; } scope memory.free(wide);
    usize[7] arguments = {sh28_platform_word(wide), access, 0, 0, 1, 128, 0}; usize opened = 0;
    status called = sh39_host_call("CreateFileW", reinterpret(ptr byte, &arguments), 7, opened);
    if !called.ok || opened == 0 || opened == ~cast(usize, 0) { return status{code = 2}; }
    handle = opened; return status{code = 0};
}

unsafe void sh39_release_stream_remove(text filename) {
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return; } scope memory.free(wide);
    usize[1] arguments = {sh28_platform_word(wide)}; usize returned = 0;
    sh39_host_call("DeleteFileW", reinterpret(ptr byte, &arguments), 1, returned);
}

unsafe Sh39ReleaseInput sh39_release_input_create(usize handle, usize length) {
    ptr byte buffer = memory.alloc(65536); bool allocated = buffer != null;
    return Sh39ReleaseInput{handle = handle, own buffer = buffer, cursor = 0, available = 0, remaining = length, consumed = 0, ok = allocated};
}

unsafe void sh39_release_input_destroy_owner(ptr byte owner) {
    ref Sh39ReleaseInput input = *reinterpret(ptr Sh39ReleaseInput, owner);
    if input.buffer != null { memory.free(input.buffer); input.buffer = null; } input.ok = false;
}

unsafe usize sh39_release_input_byte(ref Sh39ReleaseInput input) {
    if !input.ok { return 256; }
    if input.cursor == input.available {
        if input.remaining == 0 { input.ok = false; return 256; }
        usize amount = input.remaining; if amount > 65536 { amount = 65536; }
        if !sh39_release_stream_read(input.handle, input.buffer, amount) { input.ok = false; return 256; }
        input.remaining = input.remaining - amount; input.available = amount; input.cursor = 0;
    }
    usize result = cast(usize, cast(u8, *(input.buffer + input.cursor)));
    input.cursor = input.cursor + 1; input.consumed = input.consumed + 1; return result;
}

unsafe Sh39ReleaseSink sh39_release_sink_create(usize handle, usize limit) {
    ptr byte buffer = memory.alloc(100352); bool allocated = buffer != null;
    if allocated {
        usize index = 0;
        while index < 256 {
            usize crc = index; usize bit = 0;
            while bit < 8 { if (crc & 1) != 0 { crc = (crc >> 1) ^ 3988292384; } else { crc = crc >> 1; } bit = bit + 1; }
            memory.store_usize(buffer + 98304 + index * 8, crc); index = index + 1;
        }
    }
    Sh39ReleaseHash hash = sh39_release_hash_create(); bool ready = allocated && hash.ok;
    return Sh39ReleaseSink{handle = handle, own buffer = buffer, filled = 0, produced = 0, limit = limit, crc = 4294967295, hash = hash, ok = ready};
}

unsafe void sh39_release_sink_destroy_owner(ptr byte owner) {
    ref Sh39ReleaseSink sink = *reinterpret(ptr Sh39ReleaseSink, owner);
    if sink.buffer != null { memory.free(sink.buffer); sink.buffer = null; }
    sh39_release_hash_destroy_owner(reinterpret(ptr byte, &sink.hash)); sink.ok = false;
}

unsafe bool sh39_release_sink_flush(ref Sh39ReleaseSink sink) {
    if !sink.ok { return false; }
    if sink.filled == 0 { return true; }
    bool valid = sh39_release_hash_update(sink.hash, sink.buffer + 32768, sink.filled);
    if valid && sink.handle != 0 { valid = sh39_release_stream_write(sink.handle, sink.buffer + 32768, sink.filled); }
    sink.ok = valid; sink.filled = 0; return valid;
}

unsafe bool sh39_release_sink_byte(ref Sh39ReleaseSink sink, usize value) {
    if !sink.ok || sink.produced >= sink.limit || value > 255 { sink.ok = false; return false; }
    *(sink.buffer + (sink.produced & 32767)) = cast_unchecked(byte, cast(u8, value));
    *(sink.buffer + 32768 + sink.filled) = cast_unchecked(byte, cast(u8, value));
    sink.crc = (sink.crc >> 8) ^ memory.load_usize(sink.buffer + 98304 + ((sink.crc ^ value) & 255) * 8);
    sink.produced = sink.produced + 1; sink.filled = sink.filled + 1;
    if sink.filled == 65536 { return sh39_release_sink_flush(sink); } return true;
}

unsafe bool sh39_release_sink_copy(ref Sh39ReleaseSink sink, usize distance, usize length) {
    if distance == 0 || distance > 32768 || distance > sink.produced || length > sink.limit - sink.produced { sink.ok = false; return false; }
    usize cursor = 0;
    while cursor < length {
        usize value = cast(usize, cast(u8, *(sink.buffer + ((sink.produced - distance) & 32767))));
        if !sh39_release_sink_byte(sink, value) { return false; } cursor = cursor + 1;
    }
    return true;
}
