import system.file;
import system.memory;
import system.text;

export resource FileWatch {
    own ptr byte data;
    text path;
    usize capacity;
    usize length;
    u64 revision;
    bool present;
    bool cancelled;
}

export struct FileChange {
    u64 revision;
    u32 kind;
    usize before_bytes;
    usize after_bytes;
}

external(c, "oc_memory_allocate") own ptr byte watch_allocate(usize count, usize alignment);
external(c, "oc_memory_release") void watch_release(own ptr byte data);
external(c, "MultiByteToWideChar") unsafe i32 watch_validate_utf8(u32 page, u32 flags, ptr const byte source, i32 count, ptr byte target, i32 capacity);
external(c, "CreateFileW") unsafe usize watch_open_locked(ptr const byte path, u32 access, u32 sharing, ptr byte security, u32 disposition, u32 attributes, usize template_handle);
external(c, "CloseHandle") unsafe i32 watch_close_locked(usize handle);
external(c, "GetLastError") unsafe u32 watch_error();
external(c, "ReadFile") unsafe i32 watch_read(usize handle, ptr byte target, u32 count, ptr u32 received, ptr byte overlapped);
external(c, "WriteFile") unsafe i32 watch_write(usize handle, ptr const byte source, u32 count, ptr u32 written, ptr byte overlapped);
external(c, "SetFilePointerEx") unsafe i32 watch_seek(usize handle, i64 offset, ptr i64 position, u32 origin);
external(c, "SetEndOfFile") unsafe i32 watch_truncate(usize handle);
external(c, "FlushFileBuffers") unsafe i32 watch_flush(usize handle);

bool watch_valid(ref const FileWatch value) {
    return value.data != null && value.capacity > 0 && value.capacity <= 1048576 && value.length <= value.capacity;
}

unsafe bool same_bytes(ptr const byte left, ptr const byte right, usize count) {
    usize index = 0;
    while index < count { if *(left + index) != *(right + index) { return false; } index = index + 1; }
    return true;
}

unsafe status watch_read_buffer(usize handle, ref memory.Bytes bytes, out usize count) {
    usize used = 0;
    while used < bytes.length {
        u32 received = 0;
        if watch_read(handle, bytes.data + used, cast(u32, bytes.length - used), &received, null) == 0 { return status{code = 3}; }
        if cast(usize, received) > bytes.length - used { return status{code = 3}; }
        if received == 0 { break; }
        used = used + cast(usize, received);
    }
    count = used; return status{code = 0};
}

status watch_load(text path, usize capacity, out bool present, out memory.Bytes result) {
    file.DirectoryEntry entry; status observed = file.info(path, out entry);
    if !observed.ok {
        if observed.code != 1002 && observed.code != 1003 { return observed; }
        memory.Bytes empty; status empty_allocated = memory.allocate(0, out empty); if !empty_allocated.ok { return empty_allocated; }
        present = false; result = empty; return status{code = 0};
    }
    if entry.is_directory || entry.is_symlink || entry.size > cast(u64, capacity) { return status{code = 2}; }
    file.File source; status opened = file.open_read(path, out source); if !opened.ok { return opened; }
    scope file.close(source);
    memory.Bytes bytes; status allocated = memory.allocate(cast(usize, entry.size) + 1, out bytes); if !allocated.ok { return allocated; }
    unsafe {
        usize source_handle = memory.load_usize(reinterpret(ptr byte, &source.handle));
        usize used; status read = watch_read_buffer(source_handle, bytes, out used);
        if !read.ok { memory.bytes_destroy(bytes); return read; }
        if used > cast(usize, entry.size) { memory.bytes_destroy(bytes); return status{code = 2}; }
        if used != 0 && watch_validate_utf8(65001, 8, bytes.data, cast(i32, used), null, 0) <= 0 {
            memory.bytes_destroy(bytes); return status{code = 6};
        }
        bytes.length = used;
    }
    present = true; result = bytes; return status{code = 0};
}

export status watch(text path, usize capacity, out FileWatch result) {
    if capacity == 0 || capacity > 1048576 || text.byte_length(path) == 0 || text.byte_length(path) > 30000 { return status{code = 2}; }
    bool present; memory.Bytes initial; status loaded = watch_load(path, capacity, out present, out initial); if !loaded.ok { return loaded; }
    scope memory.bytes_destroy(initial);
    memory.Bytes encoded_path; status encoded = text.encode_utf8(path, out encoded_path); if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(encoded_path);
    text retained_path; status retained = text.decode_utf8(encoded_path, out retained_path); if !retained.ok { return retained; }
    ptr byte data = watch_allocate(capacity, 1); if data == null { return status{code = 3}; }
    unsafe { copy_bytes(data, initial.data, initial.length); }
    result = FileWatch{own data = data, path = retained_path, capacity = capacity, length = initial.length,
        revision = 1, present = present, cancelled = false};
    return status{code = 0};
}

export void watch_close(own FileWatch value) { watch_release(value.data); }
export u64 watch_revision(ref const FileWatch value) { return value.revision; }

export status watch_cancel(ref FileWatch value) {
    if !watch_valid(value) { return status{code = 2}; }
    value.cancelled = true; return status{code = 0};
}

export status watch_snapshot(ref const FileWatch value, out text result) {
    if !watch_valid(value) { return status{code = 2}; }
    if value.cancelled { return status{code = 9}; }
    if !value.present { return status{code = 1}; }
    memory.Bytes bytes; status allocated = memory.allocate(value.length, out bytes); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(bytes);
    unsafe { copy_bytes(bytes.data, value.data, value.length); }
    return text.decode_utf8(bytes, out result);
}

export status watch_poll(ref FileWatch value, out FileChange result) {
    if !watch_valid(value) { return status{code = 2}; }
    if value.cancelled { return status{code = 9}; }
    bool present; memory.Bytes current; status loaded = watch_load(value.path, value.capacity, out present, out current); if !loaded.ok { return loaded; }
    scope memory.bytes_destroy(current);
    if value.present == present && value.length == current.length {
        bool equal; unsafe { equal = same_bytes(value.data, current.data, current.length); }
        if equal { return status{code = 1}; }
    }
    if value.revision == 18446744073709551615 { return status{code = 2}; }
    u32 kind = 2; if !value.present { kind = 1; } else if !present { kind = 3; }
    usize before = value.length;
    unsafe { copy_bytes(value.data, current.data, current.length); }
    value.length = current.length; value.present = present; value.revision = value.revision + 1;
    result = FileChange{revision = value.revision, kind = kind, before_bytes = before, after_bytes = current.length};
    return status{code = 0};
}

void watch_unlock(usize handle) {
    if handle == 0 || handle == ~cast(usize, 0) { return; }
    unsafe { watch_close_locked(handle); }
}

export status save_checked(ref const Document value, u64 expected, ref FileWatch observed, u64 expected_file) {
    status checked = ready(value, expected); if !checked.ok { return checked; }
    if value.transaction { return status{code = 5}; }
    if !watch_valid(observed) || value.length > observed.capacity || observed.revision == 18446744073709551615 { return status{code = 2}; }
    if observed.cancelled { return status{code = 9}; }
    if observed.revision != expected_file { return status{code = 4}; }
    memory.Bytes path; status encoded = text.encode_utf16(observed.path, true, out path); if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(path);
    usize handle; u32 disposition = 1; if observed.present { disposition = 3; }
    unsafe { handle = watch_open_locked(path.data, 3221225472, 1, null, disposition, 2097280, 0); }
    if handle == ~cast(usize, 0) || handle == 0 {
        u32 error; unsafe { error = watch_error(); }
        if error == 2 || error == 3 || error == 32 || error == 80 || error == 183 { return status{code = 8}; }
        return status{code = 3};
    }
    scope watch_unlock(handle);
    memory.Bytes bytes; status allocated = memory.allocate(observed.capacity + 1, out bytes); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(bytes);
    unsafe {
        usize count; status read = watch_read_buffer(handle, bytes, out count); if !read.ok { return read; }
        if count != observed.length { return status{code = 8}; }
        if !same_bytes(bytes.data, observed.data, count) { return status{code = 8}; }
        if watch_seek(handle, 0, null, 0) == 0 { return status{code = 3}; }
        usize used = 0;
        while used < value.length {
            u32 written = 0;
            if watch_write(handle, value.data + used, cast(u32, value.length - used), &written, null) == 0 || written == 0 || cast(usize, written) > value.length - used { return status{code = 3}; }
            used = used + cast(usize, written);
        }
        if watch_truncate(handle) == 0 || watch_flush(handle) == 0 { return status{code = 3}; }
        copy_bytes(observed.data, value.data, value.length);
    }
    observed.length = value.length; observed.present = true; observed.revision = observed.revision + 1;
    return status{code = 0};
}
