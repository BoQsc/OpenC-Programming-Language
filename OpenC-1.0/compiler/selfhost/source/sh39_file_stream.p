import system.memory;
import system.text;
import system.utility;

struct Sh39FileStream {
    usize handle; usize length; usize position; usize reads; usize writes;
    usize largest_read; usize largest_write; usize read_bytes; usize written_bytes; bool open; bool okay;
}

unsafe Sh39FileStream sh39_stream_open(text filename, bool fresh) {
    Sh39FileStream stream = Sh39FileStream{handle = 0, length = 0, position = 0, reads = 0, writes = 0, largest_read = 0, largest_write = 0, read_bytes = 0, written_bytes = 0, open = false, okay = false};
    ptr byte wide = sh28_platform_utf16(filename); scope memory.free(wide); if wide == null { return stream; }
    usize access = 2147483648; usize creation = 3; if fresh { access = 3221225472; creation = 1; }
    usize[7] arguments = {sh28_address(wide), access, 1, 0, creation, 128, 0}; usize returned = 0;
    status opened = sh39_host_call("CreateFileW", reinterpret(ptr byte, &arguments), 7, returned);
    if !opened.ok || returned == 0 || returned == ~cast(usize, 0) { return stream; }
    stream.handle = returned; stream.open = true; stream.okay = true;
    usize[2] size_arguments = {stream.handle, sh28_address(reinterpret(ptr byte, &stream.length))};
    status sized = sh39_host_call("GetFileSizeEx", reinterpret(ptr byte, &size_arguments), 2, returned);
    stream.okay = sized.ok && returned != 0 && stream.length <= 9223372036854775807; return stream;
}

unsafe void sh39_stream_close(ptr byte owner) {
    ref Sh39FileStream stream = *reinterpret(ptr Sh39FileStream, owner);
    if stream.open {
        usize[1] arguments = {stream.handle}; usize returned = 0;
        status closed = sh39_host_call("CloseHandle", reinterpret(ptr byte, &arguments), 1, returned);
        stream.okay = stream.okay && closed.ok && returned != 0;
    }
    stream.handle = 0; stream.open = false;
}

unsafe bool sh39_stream_seek(ref Sh39FileStream stream, usize position) {
    if !stream.open || !stream.okay || position > 9223372036854775807 { return false; }
    usize[4] arguments = {stream.handle, position, 0, 0}; usize returned = 0;
    status selected = sh39_host_call("SetFilePointerEx", reinterpret(ptr byte, &arguments), 4, returned);
    stream.okay = selected.ok && returned != 0; if stream.okay { stream.position = position; } return stream.okay;
}

unsafe bool sh39_stream_read(ref Sh39FileStream stream, ptr byte data, usize capacity, ref usize received) {
    received = 0; if !stream.open || !stream.okay || data == null || capacity == 0 || capacity > 1048576 { return false; }
    u32 count = 0; usize returned = 0;
    usize[5] arguments = {stream.handle, sh28_address(data), capacity, sh28_address(reinterpret(ptr byte, &count)), 0};
    status read = sh39_host_call("ReadFile", reinterpret(ptr byte, &arguments), 5, returned);
    stream.reads = stream.reads + 1; if capacity > stream.largest_read { stream.largest_read = capacity; }
    if !read.ok || returned == 0 || cast(usize, count) > capacity { stream.okay = false; return false; }
    received = cast(usize, count); stream.read_bytes = stream.read_bytes + received; stream.position = stream.position + received; return true;
}

unsafe bool sh39_stream_write(ref Sh39FileStream stream, ptr byte data, usize length) {
    if !stream.open || !stream.okay || (data == null && length != 0) || length > 9223372036854775807 || stream.position > 9223372036854775807 - length { return false; }
    usize offset = 0;
    while offset < length {
        usize request = length - offset; if request > 1048576 { request = 1048576; } u32 count = 0; usize returned = 0;
        usize[5] arguments = {stream.handle, sh28_address(data + offset), request, sh28_address(reinterpret(ptr byte, &count)), 0};
        status written = sh39_host_call("WriteFile", reinterpret(ptr byte, &arguments), 5, returned);
        stream.writes = stream.writes + 1; if request > stream.largest_write { stream.largest_write = request; }
        if !written.ok || returned == 0 || count == 0 || cast(usize, count) > request { stream.okay = false; return false; }
        offset = offset + cast(usize, count); stream.written_bytes = stream.written_bytes + cast(usize, count); stream.position = stream.position + cast(usize, count);
        if stream.position > stream.length { stream.length = stream.position; }
    }
    return true;
}

unsafe bool sh39_stream_read_exact(ref Sh39FileStream stream, ptr byte data, usize length) {
    usize offset = 0;
    while offset < length {
        usize request = length - offset; if request > 1048576 { request = 1048576; } usize received = 0;
        if !sh39_stream_read(stream, data + offset, request, received) || received == 0 { return false; }
        offset = offset + received;
    }
    return true;
}

unsafe bool sh39_stream_padding(text filename, usize length, text prefix, ref usize largest_write) {
    Sh39FileStream initial = sh39_stream_open(prefix, false); ptr byte initial_owner = reinterpret(ptr byte, &initial); scope sh39_stream_close(initial_owner);
    if prefix != "" && (!initial.open || !initial.okay || initial.length > length) { return false; }
    Sh39FileStream output = sh39_stream_open(filename, true); ptr byte output_owner = reinterpret(ptr byte, &output); scope sh39_stream_close(output_owner);
    if !output.open || !output.okay { return false; }
    DBuffer buffer = d_buffer_create(1048576); ptr byte buffer_owner = reinterpret(ptr byte, &buffer); scope d_buffer_destroy_owner(buffer_owner);
    if buffer.data == null { return false; }
    if prefix != "" {
        usize left = initial.length;
        while left != 0 {
            usize count = left; if count > buffer.capacity { count = buffer.capacity; }
            if !sh39_stream_read_exact(initial, buffer.data, count) || !sh39_stream_write(output, buffer.data, count) { return false; } left = left - count;
        }
    }
    usize index = 0; while index < buffer.capacity { *(buffer.data + index) = cast(byte, 0); index = index + 1; }
    while output.position < length {
        usize count = length - output.position; if count > buffer.capacity { count = buffer.capacity; }
        if !sh39_stream_write(output, buffer.data, count) { return false; }
    }
    largest_write = output.largest_write; return output.length == length && output.okay;
}

unsafe bool sh39_stream_pe_sections(ref Sh39FileStream stream, ref usize sections) {
    u64 scratch = 0; ptr byte bytes = reinterpret(ptr byte, &scratch);
    if !sh39_stream_seek(stream, 60) || !sh39_stream_read_exact(stream, bytes, 4) { return false; }
    usize offset = sh39_host_number(bytes, 0, 4);
    if offset > stream.length || stream.length - offset < 8 || !sh39_stream_seek(stream, offset + 6) || !sh39_stream_read_exact(stream, bytes, 2) { return false; }
    sections = sh39_host_number(bytes, 0, 2); return true;
}

unsafe bool sh39_stream_hash(ref Sh39FileStream stream, ref DBuffer output) {
    if !stream.open || !stream.okay || !sh39_stream_seek(stream, 0) { return false; }
    usize before = stream.read_bytes;
    utility.Sha256 hash; status begun = utility.sha256_begin(cast(u64, stream.length), out hash); if !begun.ok { return false; } scope utility.sha256_destroy(hash);
    memory.Bytes chunk; status allocated = memory.allocate(1048576, out chunk); if !allocated.ok { return false; } scope memory.bytes_destroy(chunk);
    while true {
        usize received = 0; if !sh39_stream_read(stream, chunk.data, chunk.length, received) { return false; }
        if received == 0 { break; }
        status updated = utility.sha256_update(hash, chunk, 0, received); if !updated.ok { return false; }
    }
    if stream.read_bytes - before != stream.length { return false; }
    memory.Bytes digest; status finished = utility.sha256_finish(hash, out digest); if !finished.ok { return false; } scope memory.bytes_destroy(digest);
    if digest.length != 32 { return false; } usize index = 0;
    while index < 32 { u8 value = cast(u8, *(digest.data + index)); d_put(output, project_hex_digit(value / 16)); d_put(output, project_hex_digit(value % 16)); index = index + 1; }
    return output.ok;
}
