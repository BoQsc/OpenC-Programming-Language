import system.file;
import system.memory;
import system.text;

export resource Writer {
    own ptr byte data;
    own ptr byte central;
    usize capacity;
    usize length;
    usize central_length;
    usize entries;
    usize entry_limit;
    text previous;
    bool finished;
}

export resource Archive {
    own ptr byte data;
    usize length;
    usize central_offset;
    usize entries;
}

export struct Entry { text name; usize size; u32 crc32; usize data_offset; }

external(c, "oc_memory_allocate") own ptr byte archive_allocate(usize count, usize alignment);
external(c, "oc_memory_release") void archive_release(own ptr byte data);
external(c, "oc_memory_copy") void archive_copy(ptr byte destination, ptr const byte source, usize count);
external(c, "ReadFile") unsafe i32 archive_read(ptr byte handle, ptr byte buffer, u32 count, ptr u32 received, ptr byte overlapped);

unsafe usize number(ptr const byte data, usize offset, usize width) {
    usize result = 0; usize index = 0;
    while index < width { result = result | (cast(usize, cast(u8, *(data + offset + index))) << (index * 8)); index = index + 1; }
    return result;
}

unsafe void put(ptr byte data, usize offset, usize width, usize value) {
    usize index = 0;
    while index < width { *(data + offset + index) = cast(byte, (value >> (index * 8)) & 255); index = index + 1; }
}

unsafe u32 checksum(ptr const byte data, usize length) {
    usize crc = 4294967295; usize index = 0;
    while index < length {
        crc = crc ^ cast(usize, cast(u8, *(data + index))); usize bit = 0;
        while bit < 8 { if (crc & 1) != 0 { crc = (crc >> 1) ^ 3988292384; } else { crc = crc >> 1; } bit = bit + 1; }
        index = index + 1;
    }
    return cast(u32, (~crc) & 4294967295);
}

export status crc32(ref const memory.Bytes bytes, out u32 result) {
    if bytes.length > 33554432 || (bytes.length != 0 && bytes.data == null) { return status{code = 2}; }
    unsafe { result = checksum(bytes.data, bytes.length); } return status{code = 0};
}

export bool safe_name(text name) {
    usize length = text.byte_length(name); if length == 0 || length > 240 { return false; }
    usize index = 0; usize start = 0;
    while index <= length {
        u8 value = 47;
        if index < length { u8 read_value; status read = text.byte_at(name, index, out read_value); if !read.ok { return false; } value = read_value;
            if value < 32 || value > 126 || value == 92 || value == 58 { return false; } }
        if value == 47 {
            if index == start { return false; }
            text part; status sliced = text.slice(name, start, index, out part);
            if !sliced.ok || part == "." || part == ".." { return false; }
            start = index + 1;
        }
        index = index + 1;
    }
    return true;
}

export status create(usize byte_limit, usize entry_limit, out Writer result) {
    if byte_limit < 22 || byte_limit > 33554432 || entry_limit == 0 || entry_limit > 1024 { return status{code = 2}; }
    ptr byte data = archive_allocate(byte_limit, 1);
    if data == null { return status{code = 3}; }
    ptr byte central = archive_allocate(entry_limit * 286, 1);
    if central == null { archive_release(data); return status{code = 3}; }
    result = Writer{own data = data, own central = central, capacity = byte_limit, length = 0,
        central_length = 0, entries = 0, entry_limit = entry_limit, previous = "", finished = false};
    return status{code = 0};
}

export status add(ref Writer writer, text name, ref const memory.Bytes bytes) {
    if writer.data == null || writer.finished || !safe_name(name) || writer.entries >= writer.entry_limit ||
        bytes.length > 16777216 || (bytes.length != 0 && bytes.data == null) { return status{code = 2}; }
    if writer.entries != 0 && text.compare(writer.previous, name) >= 0 { return status{code = 2}; }
    usize names = text.byte_length(name); usize local_size = 30 + names + bytes.length; usize central_size = 46 + names;
    if writer.length > writer.capacity || writer.central_length + 22 > writer.capacity - writer.length { return status{code = 5}; }
    usize remaining = writer.capacity - writer.length - writer.central_length - 22;
    if central_size > remaining || local_size > remaining - central_size { return status{code = 5}; }
    unsafe {
        ptr byte local = writer.data + writer.length; ptr byte central = writer.central + writer.central_length;
        usize index = 0; while index < 30 { *(local + index) = cast(byte, 0); index = index + 1; }
        index = 0; while index < 46 { *(central + index) = cast(byte, 0); index = index + 1; }
        usize crc = cast(usize, checksum(bytes.data, bytes.length));
        put(local, 0, 4, 67324752); put(local, 4, 2, 20); put(local, 12, 2, 33);
        put(local, 14, 4, crc); put(local, 18, 4, bytes.length); put(local, 22, 4, bytes.length); put(local, 26, 2, names);
        text.copy_utf8_slice_unchecked(local + 30, name, 0, names);
        if bytes.length != 0 { archive_copy(local + 30 + names, bytes.data, bytes.length); }
        put(central, 0, 4, 33639248); put(central, 4, 2, 788); put(central, 6, 2, 20); put(central, 14, 2, 33);
        put(central, 16, 4, crc); put(central, 20, 4, bytes.length); put(central, 24, 4, bytes.length);
        put(central, 28, 2, names); put(central, 38, 4, 2175008768); put(central, 42, 4, writer.length);
        text.copy_utf8_slice_unchecked(central + 46, name, 0, names);
    }
    writer.length = writer.length + local_size; writer.central_length = writer.central_length + central_size;
    writer.entries = writer.entries + 1; writer.previous = name; return status{code = 0};
}

export status finish(ref Writer writer, out memory.Bytes result) {
    if writer.data == null || writer.finished { return status{code = 2}; }
    usize total = writer.length + writer.central_length + 22; if total > writer.capacity { return status{code = 5}; }
    memory.Bytes output; status allocated = memory.allocate(total, out output); if !allocated.ok { return allocated; }
    if output.data == null { memory.bytes_destroy(output); return status{code = 3}; }
    unsafe {
        archive_copy(output.data, writer.data, writer.length); archive_copy(output.data + writer.length, writer.central, writer.central_length);
        ptr byte end = output.data + total - 22; usize index = 0;
        while index < 22 { *(end + index) = cast(byte, 0); index = index + 1; }
        put(end, 0, 4, 101010256); put(end, 8, 2, writer.entries); put(end, 10, 2, writer.entries);
        put(end, 12, 4, writer.central_length); put(end, 16, 4, writer.length);
    }
    writer.finished = true; result = output; return status{code = 0};
}

export void destroy_writer(own Writer writer) { archive_release(writer.central); archive_release(writer.data); }
export void close(own Archive archive) { archive_release(archive.data); }

unsafe status entry_at(ptr const byte data, usize length, usize offset, out Entry result) {
    if offset > length || length - offset < 46 || number(data, offset, 4) != 33639248 { return status{code = 2}; }
    usize names = number(data, offset + 28, 2); if names == 0 || names > 240 || names > length - offset - 46 { return status{code = 2}; }
    memory.Bytes encoded; status allocated = memory.allocate(names, out encoded); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(encoded); archive_copy(encoded.data, data + offset + 46, names);
    text name; status decoded = text.decode_utf8(encoded, out name); if !decoded.ok || !safe_name(name) { return status{code = 2}; }
    result = Entry{name = name, size = number(data, offset + 24, 4), crc32 = cast(u32, number(data, offset + 16, 4)),
        data_offset = number(data, offset + 42, 4) + 30 + names}; return status{code = 0};
}

unsafe status validate(ptr const byte data, usize length, out usize central_offset, out usize entries) {
    if data == null || length < 22 || length > 33554432 { return status{code = 2}; }
    usize end = length - 22;
    if number(data, end, 4) != 101010256 || number(data, end + 4, 4) != 0 || number(data, end + 20, 2) != 0 { return status{code = 2}; }
    usize count = number(data, end + 10, 2); usize central = number(data, end + 16, 4);
    if count > 1024 || number(data, end + 8, 2) != count || central > end || number(data, end + 12, 4) != end - central { return status{code = 2}; }
    usize cursor = central; usize local = 0; usize index = 0; text previous = "";
    while index < count {
        Entry entry; status parsed = entry_at(data, end, cursor, out entry); if !parsed.ok { return parsed; }
        usize names = text.byte_length(entry.name);
        if index != 0 && text.compare(previous, entry.name) >= 0 { return status{code = 2}; }
        if number(data, cursor + 6, 2) != 20 || number(data, cursor + 8, 4) != 0 ||
            number(data, cursor + 12, 2) != 0 || number(data, cursor + 14, 2) != 33 ||
            number(data, cursor + 20, 4) != entry.size || number(data, cursor + 30, 8) != 0 ||
            number(data, cursor + 42, 4) != local || entry.size > 16777216 { return status{code = 2}; }
        if local > central || central - local < 30 + names || entry.size > central - local - 30 - names { return status{code = 2}; }
        if number(data, local, 4) != 67324752 || number(data, local + 4, 2) != 20 ||
            number(data, local + 6, 4) != 0 || number(data, local + 10, 2) != 0 || number(data, local + 12, 2) != 33 ||
            number(data, local + 14, 4) != cast(usize, entry.crc32) || number(data, local + 18, 4) != entry.size ||
            number(data, local + 22, 4) != entry.size || number(data, local + 26, 2) != names || number(data, local + 28, 2) != 0 { return status{code = 2}; }
        usize character = 0;
        while character < names { if *(data + local + 30 + character) != *(data + cursor + 46 + character) { return status{code = 2}; } character = character + 1; }
        if checksum(data + entry.data_offset, entry.size) != entry.crc32 { return status{code = 2}; }
        local = entry.data_offset + entry.size; cursor = cursor + 46 + names; previous = entry.name; index = index + 1;
    }
    if cursor != end || local != central { return status{code = 2}; }
    central_offset = central; entries = count; return status{code = 0};
}

export status open_bytes(ref const memory.Bytes bytes, out Archive result) {
    usize central; usize count; unsafe { status valid = validate(bytes.data, bytes.length, out central, out count); if !valid.ok { return valid; } }
    ptr byte data = archive_allocate(bytes.length, 1); if data == null { return status{code = 3}; }
    archive_copy(data, bytes.data, bytes.length);
    result = Archive{own data = data, length = bytes.length, central_offset = central, entries = count}; return status{code = 0};
}

export status open(text path, out Archive result) {
    file.File input; status opened = file.open_read(path, out input); if !opened.ok { return opened; } scope file.close(input);
    u64 length; status sized = file.seek(input, 0, 2, out length); if !sized.ok { return sized; }
    if length < 22 || length > 33554432 { return status{code = 2}; }
    u64 position; status reset = file.seek(input, 0, 0, out position); if !reset.ok { return reset; }
    if position != 0 { return status{code = 3}; }
    memory.Bytes bytes; status allocated = memory.allocate(cast(usize, length), out bytes); if !allocated.ok { return allocated; } scope memory.bytes_destroy(bytes);
    usize used = 0;
    unsafe {
        while used < bytes.length {
            u32 received = 0;
            if archive_read(input.handle, bytes.data + used, cast(u32, bytes.length - used), &received, null) == 0 { return status{code = 3}; }
            if cast(usize, received) > bytes.length - used { return status{code = 3}; }
            if received == 0 { break; } used = used + cast(usize, received);
        }
        byte sentinel = cast(byte, 0); u32 trailing = 0;
        if archive_read(input.handle, &sentinel, 1, &trailing, null) == 0 { return status{code = 3}; }
        if trailing != 0 { return status{code = 2}; }
    }
    bytes.length = used; return open_bytes(bytes, out result);
}

export status entry(ref const Archive archive, usize index, out Entry result) {
    if archive.data == null || index >= archive.entries { return status{code = 2}; }
    usize cursor = archive.central_offset; usize current = 0;
    unsafe {
        while current < index { cursor = cursor + 46 + number(archive.data, cursor + 28, 2); current = current + 1; }
        return entry_at(archive.data, archive.length - 22, cursor, out result);
    }
}

export status extract(ref const Archive archive, usize index, out memory.Bytes result) {
    Entry selected; status found = entry(archive, index, out selected); if !found.ok { return found; }
    memory.Bytes output; status allocated = memory.allocate(selected.size, out output); if !allocated.ok { return allocated; }
    unsafe { if selected.size != 0 { archive_copy(output.data, archive.data + selected.data_offset, selected.size); } }
    result = output; return status{code = 0};
}
