import system.file;
import system.memory;
import system.text;

export resource Document {
    own ptr byte data;
    usize capacity;
    usize length;
    usize baseline_length;
    usize history_length;
    u64 revision;
    bool transaction;
    bool pending;
    bool undo_ready;
    bool redo_ready;
    usize change_before;
    usize change_after;
    u32 change_kind;
}

export struct Change {
    u64 revision;
    usize before_bytes;
    usize after_bytes;
    u32 kind;
}

external(c, "oc_memory_allocate") own ptr byte document_allocate(usize count, usize alignment);
external(c, "oc_memory_release") void document_release(own ptr byte data);
external(c, "oc_memory_copy") void document_copy(ptr byte destination, ptr const byte source, usize count);
external(c, "oc_memory_move") void document_move(ptr byte destination, ptr const byte source, usize count);
external(c, "ReadFile") unsafe i32 document_read(ptr byte handle, ptr byte buffer, u32 count, ptr u32 received, ptr byte overlapped);

unsafe void copy_bytes(ptr byte destination, ptr const byte source, usize count) {
    document_copy(destination, source, count);
}

bool valid_owner(ref const Document value) {
    return value.data != null && value.capacity > 0 && value.capacity <= 1048576 && value.length <= value.capacity;
}

status ready(ref const Document value, u64 expected) {
    if !valid_owner(value) { return status{code = 2}; }
    if value.revision != expected { return status{code = 4}; }
    return status{code = 0};
}

void changed(ref Document value, usize before, u32 kind) {
    value.revision = value.revision + 1;
    value.change_before = before; value.change_after = value.length; value.change_kind = kind;
}

export status create(text initial, usize capacity, out Document result) {
    usize count = text.byte_length(initial);
    if capacity == 0 || capacity > 1048576 || count > capacity { return status{code = 2}; }
    ptr byte data = document_allocate(capacity * 3, 1);
    if data == null { return status{code = 3}; }
    unsafe { text.copy_utf8_unchecked(data, initial); }
    result = Document{own data = data, capacity = capacity, length = count, baseline_length = 0,
        history_length = 0, revision = 1, transaction = false, pending = false, undo_ready = false,
        redo_ready = false, change_before = 0, change_after = count, change_kind = 0};
    return status{code = 0};
}

export void close(own Document value) { document_release(value.data); }

export u64 revision(ref const Document value) { return value.revision; }

export status snapshot(ref const Document value, out text result) {
    if !valid_owner(value) { return status{code = 2}; }
    memory.Bytes bytes; status allocated = memory.allocate(value.length, out bytes);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(bytes);
    unsafe { copy_bytes(bytes.data, value.data, value.length); }
    return text.decode_utf8(bytes, out result);
}

export status begin(ref Document value, u64 expected) {
    status checked = ready(value, expected); if !checked.ok { return checked; }
    if value.transaction { return status{code = 5}; }
    unsafe { copy_bytes(value.data + value.capacity, value.data, value.length); }
    value.baseline_length = value.length; value.transaction = true; value.pending = false;
    return status{code = 0};
}

export status edit(ref Document value, u64 expected, usize first, usize end, text replacement) {
    status checked = ready(value, expected); if !checked.ok { return checked; }
    if first > end || end > value.length { return status{code = 2}; }
    usize inserted = text.byte_length(replacement);
    usize retained = value.length - (end - first);
    if inserted > value.capacity - retained { return status{code = 2}; }
    if value.revision == 18446744073709551615 { return status{code = 2}; }
    unsafe {
        if first < value.length { u8 next = cast(u8, *(value.data + first)); if next >= 128 && next < 192 { return status{code = 6}; } }
        if end < value.length { u8 next = cast(u8, *(value.data + end)); if next >= 128 && next < 192 { return status{code = 6}; } }
        usize before = value.length;
        if !value.transaction {
            copy_bytes(value.data + value.capacity * 2, value.data, value.length);
            value.history_length = value.length; value.undo_ready = true; value.redo_ready = false;
        }
        usize tail = value.length - end;
        document_move(value.data + first + inserted, value.data + end, tail);
        text.copy_utf8_unchecked(value.data + first, replacement);
        value.length = retained + inserted;
        if value.transaction { value.pending = true; } else { changed(value, before, 1); }
    }
    return status{code = 0};
}

export status commit(ref Document value, u64 expected) {
    status checked = ready(value, expected); if !checked.ok { return checked; }
    if !value.transaction { return status{code = 5}; }
    if value.pending {
        if value.revision == 18446744073709551615 { return status{code = 2}; }
        unsafe { copy_bytes(value.data + value.capacity * 2, value.data + value.capacity, value.baseline_length); }
        value.history_length = value.baseline_length; value.undo_ready = true; value.redo_ready = false;
        changed(value, value.baseline_length, 2);
    }
    value.transaction = false; value.pending = false;
    return status{code = 0};
}

export status cancel(ref Document value, u64 expected) {
    status checked = ready(value, expected); if !checked.ok { return checked; }
    if !value.transaction { return status{code = 5}; }
    unsafe { copy_bytes(value.data, value.data + value.capacity, value.baseline_length); }
    value.length = value.baseline_length; value.transaction = false; value.pending = false;
    return status{code = 0};
}

status exchange_history(ref Document value, u64 expected, bool redo) {
    status checked = ready(value, expected); if !checked.ok { return checked; }
    if value.transaction { return status{code = 5}; }
    if redo { if !value.redo_ready { return status{code = 1}; } }
    else { if !value.undo_ready { return status{code = 1}; } }
    if value.revision == 18446744073709551615 { return status{code = 2}; }
    usize before = value.length;
    unsafe {
        copy_bytes(value.data + value.capacity, value.data, value.length);
        copy_bytes(value.data, value.data + value.capacity * 2, value.history_length);
        copy_bytes(value.data + value.capacity * 2, value.data + value.capacity, value.length);
    }
    value.length = value.history_length; value.history_length = before;
    value.undo_ready = redo; value.redo_ready = !redo;
    u32 kind = 3; if redo { kind = 4; } changed(value, before, kind);
    return status{code = 0};
}

export status undo(ref Document value, u64 expected) { return exchange_history(value, expected, false); }
export status redo(ref Document value, u64 expected) { return exchange_history(value, expected, true); }

export status observe(ref const Document value, u64 since, out Change result) {
    if !valid_owner(value) { return status{code = 2}; }
    if since > value.revision { return status{code = 4}; }
    if since == value.revision { return status{code = 1}; }
    if since == 0 || since != value.revision - 1 || value.change_kind == 0 { return status{code = 7}; }
    result = Change{revision = value.revision, before_bytes = value.change_before, after_bytes = value.change_after, kind = value.change_kind};
    return status{code = 0};
}

void cleanup_stage(text directory, text staged) {
    status removed_file = file.remove(staged);
    status removed_directory = file.remove(directory);
}

export status save(ref const Document value, u64 expected, text path, bool replace) {
    status checked = ready(value, expected); if !checked.ok { return checked; }
    if value.transaction { return status{code = 5}; }
    if text.byte_length(path) == 0 || text.byte_length(path) > 30000 { return status{code = 2}; }
    text directory = text.concat(path, ".openc-save");
    text staged = text.concat(directory, "/content");
    status created = file.create_directory(directory); if !created.ok { return created; }
    scope cleanup_stage(directory, staged);
    text content; status captured = snapshot(value, out content); if !captured.ok { return captured; }
    status written = file.write_text(staged, content); if !written.ok { return written; }
    return file.rename(staged, path, replace);
}

export status load(text path, usize capacity, out Document result) {
    if capacity == 0 || capacity > 1048576 { return status{code = 2}; }
    file.DirectoryEntry entry; status observed = file.info(path, out entry); if !observed.ok { return observed; }
    if entry.is_directory || entry.is_symlink || entry.size > cast(u64, capacity) { return status{code = 2}; }
    file.File source; status opened = file.open_read(path, out source); if !opened.ok { return opened; }
    scope file.close(source);
    memory.Bytes bytes; status allocated = memory.allocate(cast(usize, entry.size) + 1, out bytes); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(bytes);
    usize used = 0;
    unsafe {
        while used < bytes.length {
            u32 received = 0; i32 read = document_read(source.handle, bytes.data + used, cast(u32, bytes.length - used), &received, null);
            if read == 0 || cast(usize, received) > bytes.length - used { return status{code = 3}; }
            if received == 0 { break; }
            used = used + cast(usize, received);
        }
    }
    if used > cast(usize, entry.size) { return status{code = 2}; }
    bytes.length = used;
    text content; status decoded = text.decode_utf8(bytes, out content); if !decoded.ok { return decoded; }
    return create(content, capacity, out result);
}
