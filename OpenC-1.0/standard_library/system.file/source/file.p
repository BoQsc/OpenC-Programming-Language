import system.memory;
import system.text;

export resource File {
    ptr byte handle;
    bool open;
}

external(c, "oc_file_open_read") status runtime_open_read(text path, out File file);
external(c, "oc_file_open_write") status runtime_open_write(text path, bool truncate, out File file);
external(c, "oc_file_read_all") status runtime_read_all(ref File file, out memory.Bytes bytes);
external(c, "oc_file_write_all") status runtime_write_all(ref File file, text value);
external(c, "oc_file_flush") status runtime_flush(ref File file);
external(c, "oc_file_close") void runtime_close(own File file);
external(c, "oc_file_write_bytes") unsafe status runtime_write_bytes(
    text path, ptr const byte data, usize length
);
external(c, "oc_file_read_bytes") status runtime_read_bytes(
    text path, out memory.Bytes bytes
);
external(c, "oc_file_read_bytes_raw") unsafe status runtime_read_bytes_raw(
    text path, out ptr byte data, out usize length
);

export status open_read(text path, out File file) {
    return runtime_open_read(path, out file);
}

export status open_write(text path, bool truncate, out File file) {
    return runtime_open_write(path, truncate, out file);
}

export status read_all(ref File file, out memory.Bytes bytes) {
    return runtime_read_all(file, out bytes);
}

export status write_all(ref File file, text value) {
    return runtime_write_all(file, value);
}

export status read_text(text path, out text value) {
    File file;
    status opened = open_read(path, out file);
    if !opened.ok {
        return opened;
    }
    scope close(file);

    memory.Bytes bytes;
    status read = read_all(file, out bytes);
    if !read.ok {
        return read;
    }
    scope memory.bytes_destroy(bytes);
    return text.decode_utf8(bytes, out value);
}

export status write_text(text path, text value) {
    File file;
    status opened = open_write(path, true, out file);
    if !opened.ok {
        return opened;
    }
    scope close(file);

    status written = write_all(file, value);
    if !written.ok {
        return written;
    }
    return flush(file);
}

export unsafe status write_bytes(
    text path,
    ptr const byte data,
    usize length
) {
    return runtime_write_bytes(path, data, length);
}

export status read_bytes(text path, out memory.Bytes bytes) {
    return runtime_read_bytes(path, out bytes);
}

export unsafe status read_bytes_raw(
    text path,
    out ptr byte data,
    out usize length
) {
    return runtime_read_bytes_raw(path, out data, out length);
}

export status flush(ref File file) {
    return runtime_flush(file);
}

export void close(own File file) {
    runtime_close(file);
}

export resource Directory {
    own ptr byte data;
    usize handle;
    bool first;
}

export struct DirectoryEntry {
    text name;
    bool is_directory;
    bool is_symlink;
    u64 size;
}

external(c, "oc_memory_allocate") own ptr byte directory_allocate(usize count, usize alignment);
external(c, "oc_memory_release") void directory_release(own ptr byte data);
external(c, "FindFirstFileW") unsafe usize directory_first(ptr const byte path, ptr byte data);
external(c, "FindNextFileW") unsafe i32 directory_next(usize handle, ptr byte data);
external(c, "FindClose") unsafe i32 directory_close(usize handle);
external(c, "GetLastError") unsafe u32 directory_error();
external(c, "CreateDirectoryW") unsafe i32 directory_create(ptr const byte path, ptr byte security);
external(c, "GetFileAttributesW") unsafe u32 path_attributes(ptr const byte path);
external(c, "DeleteFileW") unsafe i32 path_delete_file(ptr const byte path);
external(c, "RemoveDirectoryW") unsafe i32 path_delete_directory(ptr const byte path);
external(c, "MoveFileExW") unsafe i32 path_rename(ptr const byte source, ptr const byte destination, u32 flags);

status directory_failure(u32 code) {
    if code > 2147482647 { return status{code = 1001}; }
    return status{code = cast(i32, code) + 1000};
}

status directory_path(text path, out memory.Bytes encoded) {
    if text.byte_length(path) == 0 { return status{code = 2}; }
    usize cursor = 0;
    while cursor < text.byte_length(path) {
        u8 character; status read = text.byte_at(path, cursor, out character);
        if !read.ok { return status{code = 2}; }
        if character == 0 || character == 42 || character == 63 { return status{code = 2}; }
        cursor = cursor + 1;
    }
    return text.encode_utf16(path, true, out encoded);
}

export status open_directory(text path, out Directory result) {
    memory.Bytes base; status base_encoded = directory_path(path, out base);
    if !base_encoded.ok { return base_encoded; }
    scope memory.bytes_destroy(base);
    text pattern = text.concat(path, "/*");
    memory.Bytes encoded; status converted = text.encode_utf16(pattern, true, out encoded);
    if !converted.ok { return converted; }
    scope memory.bytes_destroy(encoded);
    ptr byte data = directory_allocate(592, 8);
    usize handle; unsafe { handle = directory_first(encoded.data, data); }
    if handle == ~cast(usize, 0) {
        u32 code; unsafe { code = directory_error(); }
        directory_release(data); return directory_failure(code);
    }
    result = Directory{own data = data, handle = handle, first = true};
    return status{code = 0};
}

export void close_directory(own Directory directory) {
    if directory.handle != 0 && directory.handle != ~cast(usize, 0) { unsafe { directory_close(directory.handle); } }
    directory_release(directory.data);
}

status directory_entry(ptr const byte data, out DirectoryEntry result) {
    if data == null { return status{code = 2}; }
    usize units = 0;
    unsafe { while units < 260 && (*(data + 44 + units * 2) != cast(byte, 0) || *(data + 45 + units * 2) != cast(byte, 0)) { units = units + 1; } }
    if units == 260 { return status{code = 2}; }
    memory.Bytes name; status allocated = memory.allocate(units * 2, out name);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(name);
    unsafe { usize cursor = 0; while cursor < name.length { *(name.data + cursor) = *(data + 44 + cursor); cursor = cursor + 1; } }
    text decoded; status converted = text.decode_utf16(name, false, out decoded);
    if !converted.ok { return converted; }
    u32 attributes; u32 high; u32 low;
    unsafe { attributes = *reinterpret(ptr const u32, data); high = *reinterpret(ptr const u32, data + 28); low = *reinterpret(ptr const u32, data + 32); }
    result = DirectoryEntry{name = decoded, is_directory = (attributes & 16) != 0, is_symlink = (attributes & 1024) != 0, size = cast(u64, high) * 4294967296 + cast(u64, low)};
    return status{code = 0};
}

export status next_entry(ref Directory directory, out DirectoryEntry result) {
    while true {
        if directory.first { directory.first = false; }
        else {
            i32 found; unsafe { found = directory_next(directory.handle, directory.data); }
            if found == 0 { u32 code; unsafe { code = directory_error(); } if code == 18 { return status{code = 1}; } return directory_failure(code); }
        }
        DirectoryEntry entry; status decoded = directory_entry(directory.data, out entry);
        if !decoded.ok { return decoded; }
        if entry.name != "." && entry.name != ".." { result = entry; return status{code = 0}; }
    }
    return status{code = 1};
}

export status info(text path, out DirectoryEntry result) {
    memory.Bytes encoded; status converted = directory_path(path, out encoded);
    if !converted.ok { return converted; }
    scope memory.bytes_destroy(encoded);
    ptr byte data = directory_allocate(592, 8);
    usize handle; unsafe { handle = directory_first(encoded.data, data); }
    if handle == ~cast(usize, 0) { u32 code; unsafe { code = directory_error(); } directory_release(data); return directory_failure(code); }
    status decoded = directory_entry(data, out result);
    unsafe { directory_close(handle); } directory_release(data); return decoded;
}

export status create_directory(text path) {
    memory.Bytes encoded; status converted = directory_path(path, out encoded);
    if !converted.ok { return converted; }
    scope memory.bytes_destroy(encoded);
    unsafe { if directory_create(encoded.data, null) != 0 { return status{code = 0}; } return directory_failure(directory_error()); }
}

export status remove(text path) {
    memory.Bytes encoded; status converted = directory_path(path, out encoded);
    if !converted.ok { return converted; }
    scope memory.bytes_destroy(encoded);
    unsafe {
        u32 attributes = path_attributes(encoded.data);
        if attributes == 4294967295 { return directory_failure(directory_error()); }
        i32 removed = 0;
        if (attributes & 16) != 0 { removed = path_delete_directory(encoded.data); } else { removed = path_delete_file(encoded.data); }
        if removed != 0 { return status{code = 0}; }
        return directory_failure(directory_error());
    }
}

export status rename(text source, text destination, bool replace) {
    memory.Bytes from; status source_encoded = directory_path(source, out from);
    if !source_encoded.ok { return source_encoded; }
    scope memory.bytes_destroy(from);
    memory.Bytes to; status destination_encoded = directory_path(destination, out to);
    if !destination_encoded.ok { return destination_encoded; }
    scope memory.bytes_destroy(to);
    u32 flags = 0; if replace { flags = 1; }
    unsafe { if path_rename(from.data, to.data, flags) != 0 { return status{code = 0}; } return directory_failure(directory_error()); }
}
