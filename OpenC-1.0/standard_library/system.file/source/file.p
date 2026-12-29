import system.memory;
import system.text;
import system.path;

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

external(c, "WideCharToMultiByte") unsafe i32 filesystem_utf8(u32 page, u32 flags, ptr const byte input, i32 units, ptr byte output, i32 capacity, ptr byte replacement, ptr i32 replaced);

status windows_path(text filename, out memory.Bytes encoded) {
    if text.byte_length(filename) < 248 { return text.encode_utf16(filename, true, out encoded); }
    return path.native(filename, out encoded);
}

status windows_name(text filename, out memory.Bytes encoded) {
    memory.Bytes wide; status prepared = path.native(filename, out wide);
    if !prepared.ok { return prepared; } scope memory.bytes_destroy(wide);
    i32 count; unsafe { count = filesystem_utf8(65001, 128, wide.data, cast(i32, wide.length / 2 - 1), null, 0, null, null); }
    if count <= 0 { return status{code = 3}; }
    memory.Bytes narrow; status allocated = memory.allocate(cast(usize, count), out narrow); if !allocated.ok { return allocated; }
    i32 written; unsafe { written = filesystem_utf8(65001, 128, wide.data, cast(i32, wide.length / 2 - 1), narrow.data, count, null, null); }
    if written != count { memory.bytes_destroy(narrow); return status{code = 3}; }
    encoded = narrow; return status{code = 0};
}

export status open_read(text path, out File file) {
    if text.byte_length(path) < 248 { return runtime_open_read(path, out file); }
    memory.Bytes name; status prepared = windows_name(path, out name); if !prepared.ok { return prepared; }
    scope memory.bytes_destroy(name); return runtime_open_read(text.from_utf8(name.data, name.length), out file);
}

export status open_write(text path, bool truncate, out File file) {
    if text.byte_length(path) < 248 { return runtime_open_write(path, truncate, out file); }
    memory.Bytes name; status prepared = windows_name(path, out name); if !prepared.ok { return prepared; }
    scope memory.bytes_destroy(name); return runtime_open_write(text.from_utf8(name.data, name.length), truncate, out file);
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
    if text.byte_length(path) < 248 { return runtime_write_bytes(path, data, length); }
    memory.Bytes name; status prepared = windows_name(path, out name); if !prepared.ok { return prepared; }
    scope memory.bytes_destroy(name); return runtime_write_bytes(text.from_utf8(name.data, name.length), data, length);
}

export status read_bytes(text path, out memory.Bytes bytes) {
    if text.byte_length(path) < 248 { return runtime_read_bytes(path, out bytes); }
    memory.Bytes name; status prepared = windows_name(path, out name); if !prepared.ok { return prepared; }
    scope memory.bytes_destroy(name); return runtime_read_bytes(text.from_utf8(name.data, name.length), out bytes);
}

export unsafe status read_bytes_raw(
    text path,
    out ptr byte data,
    out usize length
) {
    if text.byte_length(path) < 248 { return runtime_read_bytes_raw(path, out data, out length); }
    memory.Bytes name; status prepared = windows_name(path, out name); if !prepared.ok { return prepared; }
    scope memory.bytes_destroy(name); return runtime_read_bytes_raw(text.from_utf8(name.data, name.length), out data, out length);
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
    return windows_path(path, out encoded);
}

export status open_directory(text path, out Directory result) {
    memory.Bytes base; status base_encoded = directory_path(path, out base);
    if !base_encoded.ok { return base_encoded; }
    scope memory.bytes_destroy(base);
    text pattern = text.concat(path, "/*");
    memory.Bytes encoded; status converted = windows_path(pattern, out encoded);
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

external(c, "CreateFileW") unsafe usize transfer_open(ptr const byte name, u32 access, u32 sharing, ptr byte security, u32 disposition, u32 flags, usize template_handle);
external(c, "ReadFile") unsafe i32 transfer_read(usize handle, ptr byte data, u32 capacity, ptr u32 received, ptr byte overlapped);
external(c, "WriteFile") unsafe i32 transfer_write(usize handle, ptr const byte data, u32 count, ptr u32 written, ptr byte overlapped);
external(c, "FlushFileBuffers") unsafe i32 transfer_flush(usize handle);
external(c, "CloseHandle") unsafe i32 transfer_close(usize handle);
external(c, "GetCurrentProcessId") unsafe u32 transfer_process();
external(c, "GetTickCount64") unsafe u64 transfer_ticks();
external(c, "GetFileInformationByHandle") unsafe i32 transfer_information(usize handle, ptr byte information);

bool transfer_path_valid(text value) {
    usize length = text.byte_length(value);
    if length == 0 || length > 16000 { return false; }
    usize cursor = 0;
    while cursor < length {
        u8 character; status read = text.byte_at(value, cursor, out character); if !read.ok { return false; }
        if character == 0 || character == 42 || character == 63 || character == 34 || character == 60 || character == 62 || character == 124 { return false; }
        if character == 58 {
            if cursor != 1 || length < 3 { return false; }
            u8 next; status found = text.byte_at(value, 2, out next); if !found.ok { return false; }
            if next != 47 && next != 92 { return false; }
        }
        cursor = cursor + 1;
    }
    return true;
}

status transfer_parent(text value, out text result) {
    usize length = text.byte_length(value);
    usize count = 0; usize cursor = 0;
    while cursor < length {
        u8 character; status read = text.byte_at(value, cursor, out character); if !read.ok { return read; }
        if character == 47 || character == 92 { count = cursor + 1; }
        cursor = cursor + 1;
    }
    if count == length { return status{code = 2}; }
    if count == 0 { result = "."; return status{code = 0}; }
    memory.Bytes prefix; status allocated = memory.allocate(count, out prefix); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(prefix);
    unsafe { text.copy_utf8_slice_unchecked(prefix.data, value, 0, count); }
    return text.decode_utf8(prefix, out result);
}

status transfer_acquire(text directory, text prefix, out usize handle, out text path, out memory.Bytes encoded_path) {
    if !transfer_path_valid(directory) { return status{code = 2}; }
    u32 identity; u64 ticks; unsafe { identity = transfer_process(); ticks = transfer_ticks(); }
    text process_digits; status process_encoded = text.format_u64(cast(u64, identity), out process_digits); if !process_encoded.ok { return process_encoded; }
    text time_digits; status time_encoded = text.format_u64(ticks, out time_digits); if !time_encoded.ok { return time_encoded; }
    u8 last; status read = text.byte_at(directory, text.byte_length(directory) - 1, out last); if !read.ok { return read; }
    text parent = directory; if last != 47 && last != 92 { parent = text.concat(directory, "/"); }
    text base = text.concat(text.concat(parent, prefix), text.concat(process_digits, text.concat("-", time_digits)));
    usize attempt = 0;
    while attempt < 32 {
        text suffix; status formatted = text.format_u64(cast(u64, attempt), out suffix); if !formatted.ok { return formatted; }
        text candidate = text.concat(base, text.concat("-", text.concat(suffix, ".tmp")));
        if text.byte_length(candidate) > 16000 { return status{code = 2}; }
        memory.Bytes wide; status converted = windows_path(candidate, out wide); if !converted.ok { return converted; }
        usize opened; unsafe { opened = transfer_open(wide.data, 3221225472, 0, null, 1, 256, 0); }
        if opened == ~cast(usize, 0) {
            u32 error; unsafe { error = directory_error(); }
            memory.bytes_destroy(wide);
            if error == 80 || error == 183 { attempt = attempt + 1; continue; }
            return directory_failure(error);
        }
        handle = opened; path = candidate; encoded_path = wide; return status{code = 0};
    }
    return directory_failure(80);
}

void transfer_unpublished(ptr byte published, usize handle) {
    if published != null { unsafe { if memory.load_usize(published) == 0 { transfer_close(handle); } } }
}

export status temporary(text directory, out File result, out text path) {
    memory.Bytes published; status allocated = memory.allocate(8, out published); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(published); memory.clear(published);
    usize handle; text selected; memory.Bytes wide;
    status created = transfer_acquire(directory, ".openc-temp-", out handle, out selected, out wide); if !created.ok { return created; }
    scope memory.bytes_destroy(wide); scope transfer_unpublished(published.data, handle);
    ptr byte native_handle = null;
    unsafe { *reinterpret(ptr usize, &native_handle) = handle; }
    result = File{handle = native_handle, open = true}; path = selected;
    unsafe { memory.store_usize(published.data, 1); }
    return status{code = 0};
}

void transfer_source_close(ptr byte state) {
    if state != null { unsafe { usize handle = memory.load_usize(state); if handle != 0 { transfer_close(handle); memory.store_usize(state, 0); } } }
}

void transfer_stage_close(ptr byte state, own memory.Bytes path) {
    if state != null {
        unsafe {
            usize handle = memory.load_usize(state + 8); if handle != 0 { transfer_close(handle); memory.store_usize(state + 8, 0); }
            if memory.load_usize(state + 16) == 0 { path_delete_file(path.data); }
        }
    }
    memory.bytes_destroy(path);
}

void transfer_handle_close(usize handle) {
    if handle != 0 && handle != ~cast(usize, 0) { unsafe { transfer_close(handle); } }
}

void transfer_information_destroy(own ptr byte information) {
    directory_release(information);
}

status transfer_distinct(usize source, ptr const byte destination) {
    usize target; unsafe { target = transfer_open(destination, 128, 7, null, 3, 128, 0); }
    if target == ~cast(usize, 0) {
        u32 error; unsafe { error = directory_error(); }
        if error == 2 || error == 3 { return status{code = 0}; }
        return directory_failure(error);
    }
    scope transfer_handle_close(target);
    ptr byte information = directory_allocate(104, 8);
    scope transfer_information_destroy(information);
    unsafe {
        if transfer_information(source, information) == 0 { return directory_failure(directory_error()); }
        if transfer_information(target, information + 52) == 0 { return directory_failure(directory_error()); }
        if *reinterpret(ptr u32, information + 28) == *reinterpret(ptr u32, information + 80) &&
            *reinterpret(ptr u32, information + 44) == *reinterpret(ptr u32, information + 96) &&
            *reinterpret(ptr u32, information + 48) == *reinterpret(ptr u32, information + 100) { return status{code = 2}; }
    }
    return status{code = 0};
}

status transfer_stream(ptr byte state, usize byte_limit) {
    memory.Bytes buffer; status allocated = memory.allocate(32768, out buffer); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer); usize total = 0;
    unsafe {
        usize input = memory.load_usize(state); usize output = memory.load_usize(state + 8);
        while true {
            u32 received = 0;
            if transfer_read(input, buffer.data, 32768, &received, null) == 0 { return directory_failure(directory_error()); }
            if received > 32768 { return status{code = 1001}; }
            if cast(usize, received) > byte_limit - total { return status{code = 2}; }
            if received == 0 { break; }
            total = total + cast(usize, received); u32 cursor = 0;
            while cursor < received {
                u32 written = 0;
                if transfer_write(output, buffer.data + cast(usize, cursor), received - cursor, &written, null) == 0 { return directory_failure(directory_error()); }
                if written == 0 || written > received - cursor { return status{code = 1001}; }
                cursor = cursor + written;
            }
        }
        if transfer_flush(output) == 0 { return directory_failure(directory_error()); }
        if transfer_close(output) == 0 { return directory_failure(directory_error()); }
        memory.store_usize(state + 8, 0); return status{code = 0};
    }
}

export status copy(text source, text destination, bool replace, usize byte_limit) {
    if !transfer_path_valid(source) || !transfer_path_valid(destination) { return status{code = 2}; }
    text parent; status selected_parent = transfer_parent(destination, out parent); if !selected_parent.ok { return selected_parent; }
    memory.Bytes from; status source_encoded = windows_path(source, out from); if !source_encoded.ok { return source_encoded; }
    scope memory.bytes_destroy(from);
    memory.Bytes to; status destination_encoded = windows_path(destination, out to); if !destination_encoded.ok { return destination_encoded; }
    scope memory.bytes_destroy(to);
    memory.Bytes state; status allocated = memory.allocate(24, out state); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(state); memory.clear(state); scope transfer_source_close(state.data);
    unsafe {
        usize input = transfer_open(from.data, 2147483648, 1, null, 3, 128, 0);
        if input == ~cast(usize, 0) { return directory_failure(directory_error()); }
        memory.store_usize(state.data, input);
        status distinct = transfer_distinct(input, to.data); if !distinct.ok { return distinct; }
    }
    usize stage; text stage_name; memory.Bytes stage_path;
    status acquired = transfer_acquire(parent, ".openc-copy-", out stage, out stage_name, out stage_path); if !acquired.ok { return acquired; }
    unsafe { memory.store_usize(state.data + 8, stage); }
    scope transfer_stage_close(state.data, stage_path);
    status copied = transfer_stream(state.data, byte_limit); if !copied.ok { return copied; }
    u32 flags = 8; if replace { flags = flags | 1; }
    unsafe {
        if path_rename(stage_path.data, to.data, flags) == 0 { return directory_failure(directory_error()); }
        memory.store_usize(state.data + 16, 1);
    }
    return status{code = 0};
}
