import system.memory;

external(c, "oc_memory_allocate") unsafe ptr byte collection_allocate(usize count, usize alignment);
external(c, "oc_memory_release") unsafe void collection_release(ptr byte allocation);
external(c, "oc_memory_copy") unsafe void collection_copy(ptr byte destination, ptr const byte source, usize count);
external(c, "oc_memory_clear") unsafe void collection_clear(ptr byte destination, usize count);

usize collection_word(ptr const byte buffer, usize offset) { unsafe { return *reinterpret(ptr const usize, buffer + offset); } }
void collection_store(ptr byte buffer, usize offset, usize value) { unsafe { *reinterpret(ptr usize, buffer + offset) = value; } }

struct CollectionBuffer { ptr byte allocation; }

ptr byte collection_buffer(ref const memory.Bytes handle) {
    unsafe { CollectionBuffer value = *reinterpret(ptr const CollectionBuffer, handle.data); return value.allocation; }
}

void collection_buffer_set(ref memory.Bytes handle, ptr byte buffer) {
    unsafe { *reinterpret(ptr CollectionBuffer, handle.data) = CollectionBuffer{allocation = buffer}; }
}

export resource I64List {
    memory.Bytes handle;
    usize count;
    usize capacity;
    usize limit;
}

i64 integer_read(ptr const byte buffer, usize index) {
    unsafe { return *reinterpret(ptr const i64, buffer + index * 8); }
}

void integer_write(ptr byte buffer, usize index, i64 value) {
    unsafe { *reinterpret(ptr i64, buffer + index * 8) = value; }
}

export status i64_list(usize limit, out I64List result) {
    if limit > 1048576 { return status{code = 2}; }
    memory.Bytes handle;
    status allocated = memory.allocate(8, out handle);
    if !allocated.ok { return allocated; }
    collection_buffer_set(handle, null);
    result = I64List{own handle = handle, count = 0, capacity = 0, limit = limit};
    return status{code = 0};
}

export void i64_list_destroy(own I64List value) { if collection_buffer(value.handle) != null { unsafe { collection_release(collection_buffer(value.handle)); } } memory.bytes_destroy(value.handle); }
export usize i64_list_count(ref const I64List value) { return value.count; }
export usize i64_list_capacity(ref const I64List value) { return value.capacity; }

export status i64_list_reserve(ref I64List value, usize capacity) {
    if capacity > value.limit { return status{code = 2}; }
    if capacity <= value.capacity { return status{code = 0}; }
    ptr byte replacement;
    unsafe { replacement = collection_allocate(capacity * 8, 8); }
    if replacement == null { return status{code = 2}; }
    unsafe { if value.count != 0 { collection_copy(replacement, collection_buffer(value.handle), value.count * 8); } }
    unsafe { collection_release(collection_buffer(value.handle)); }
    collection_buffer_set(value.handle, replacement);
    value.capacity = capacity;
    return status{code = 0};
}

export status i64_list_append(ref I64List value, i64 item) {
    if value.count == value.limit { return status{code = 2}; }
    if value.count == value.capacity {
        usize capacity = 8;
        if value.capacity != 0 { capacity = value.capacity * 2; }
        if capacity > value.limit { capacity = value.limit; }
        status grown = i64_list_reserve(value, capacity);
        if !grown.ok { return grown; }
    }
    integer_write(collection_buffer(value.handle), value.count, item);
    value.count = value.count + 1;
    return status{code = 0};
}

export status i64_list_at(ref const I64List value, usize index, out i64 result) {
    if index >= value.count { return status{code = 6}; }
    result = integer_read(collection_buffer(value.handle), index);
    return status{code = 0};
}

export status i64_list_set(ref I64List value, usize index, i64 item) {
    if index >= value.count { return status{code = 6}; }
    integer_write(collection_buffer(value.handle), index, item);
    return status{code = 0};
}

export status i64_list_pop(ref I64List value, out i64 result) {
    if value.count == 0 { return status{code = 1}; }
    value.count = value.count - 1;
    result = integer_read(collection_buffer(value.handle), value.count);
    return status{code = 0};
}

export void i64_list_clear(ref I64List value) { value.count = 0; }

void integer_swap(ref I64List value, usize left, usize right) {
    i64 saved = integer_read(collection_buffer(value.handle), left);
    integer_write(collection_buffer(value.handle), left, integer_read(collection_buffer(value.handle), right));
    integer_write(collection_buffer(value.handle), right, saved);
}

void integer_sift(ref I64List value, usize root, usize count) {
    usize current = root;
    while current < count / 2 {
        usize child = current * 2 + 1;
        if child + 1 < count && integer_read(collection_buffer(value.handle), child) < integer_read(collection_buffer(value.handle), child + 1) { child = child + 1; }
        if integer_read(collection_buffer(value.handle), current) >= integer_read(collection_buffer(value.handle), child) { return; }
        integer_swap(value, current, child);
        current = child;
    }
}

export void i64_list_sort(ref I64List value) {
    usize parent = value.count / 2;
    while parent > 0 { parent = parent - 1; integer_sift(value, parent, value.count); }
    usize remaining = value.count;
    while remaining > 1 { remaining = remaining - 1; integer_swap(value, 0, remaining); integer_sift(value, 0, remaining); }
}

export resource I64Map {
    memory.Bytes handle;
    usize count;
    usize capacity;
    usize limit;
}

usize integer_hash(i64 key) {
    u64 bits;
    unsafe { bits = reinterpret(u64, key); }
    bits = bits ^ (bits >> 33);
    bits = ((bits & 4294967295) * 2654435761) ^ (bits >> 32);
    return cast(usize, bits ^ (bits >> 29));
}

usize map_slot(ptr const byte buffer, usize capacity, i64 key) {
    usize slot = integer_hash(key) & (capacity - 1);
    usize probes = 0;
    while probes < capacity {
        usize state = collection_word(buffer, slot * 24 + 16);
        if state == 0 { return slot; }
        if state == 1 && integer_read(buffer, slot * 3) == key { return slot; }
        slot = (slot + 1) & (capacity - 1);
        probes = probes + 1;
    }
    return capacity;
}

export status i64_map(usize limit, out I64Map result) {
    if limit > 131072 { return status{code = 2}; }
    memory.Bytes handle;
    status allocated = memory.allocate(8, out handle);
    if !allocated.ok { return allocated; }
    collection_buffer_set(handle, null);
    result = I64Map{own handle = handle, count = 0, capacity = 0, limit = limit};
    return status{code = 0};
}

export void i64_map_destroy(own I64Map value) { if collection_buffer(value.handle) != null { unsafe { collection_release(collection_buffer(value.handle)); } } memory.bytes_destroy(value.handle); }
export usize i64_map_count(ref const I64Map value) { return value.count; }

status map_grow(ref I64Map value) {
    usize capacity = 16;
    if value.capacity != 0 { capacity = value.capacity * 2; }
    ptr byte buffer;
    unsafe { buffer = collection_allocate(capacity * 24, 8); }
    if buffer == null { return status{code = 2}; }
    unsafe { collection_clear(buffer, capacity * 24); }
    usize index = 0;
    while index < value.capacity {
        if collection_word(collection_buffer(value.handle), index * 24 + 16) == 1 {
            i64 key = integer_read(collection_buffer(value.handle), index * 3);
            usize slot = map_slot(buffer, capacity, key);
            integer_write(buffer, slot * 3, key);
            integer_write(buffer, slot * 3 + 1, integer_read(collection_buffer(value.handle), index * 3 + 1));
            collection_store(buffer, slot * 24 + 16, 1);
        }
        index = index + 1;
    }
    unsafe { collection_release(collection_buffer(value.handle)); }
    collection_buffer_set(value.handle, buffer);
    value.capacity = capacity;
    return status{code = 0};
}

export status i64_map_put(ref I64Map value, i64 key, i64 item) {
    if value.capacity != 0 {
        usize existing = map_slot(collection_buffer(value.handle), value.capacity, key);
        if existing < value.capacity && collection_word(collection_buffer(value.handle), existing * 24 + 16) == 1 {
            integer_write(collection_buffer(value.handle), existing * 3 + 1, item);
            return status{code = 0};
        }
    }
    if value.count == value.limit { return status{code = 2}; }
    if value.count >= value.capacity / 2 {
        status grown = map_grow(value);
        if !grown.ok { return grown; }
    }
    usize slot = map_slot(collection_buffer(value.handle), value.capacity, key);
    integer_write(collection_buffer(value.handle), slot * 3, key);
    integer_write(collection_buffer(value.handle), slot * 3 + 1, item);
    collection_store(collection_buffer(value.handle), slot * 24 + 16, 1);
    value.count = value.count + 1;
    return status{code = 0};
}

export status i64_map_get(ref const I64Map value, i64 key, out i64 result) {
    if value.capacity == 0 { return status{code = 1}; }
    usize slot = map_slot(collection_buffer(value.handle), value.capacity, key);
    if slot == value.capacity || collection_word(collection_buffer(value.handle), slot * 24 + 16) != 1 { return status{code = 1}; }
    result = integer_read(collection_buffer(value.handle), slot * 3 + 1);
    return status{code = 0};
}

export status i64_map_remove(ref I64Map value, i64 key) {
    if value.capacity == 0 { return status{code = 1}; }
    usize slot = map_slot(collection_buffer(value.handle), value.capacity, key);
    if slot == value.capacity || collection_word(collection_buffer(value.handle), slot * 24 + 16) != 1 { return status{code = 1}; }
    usize hole = slot;
    usize cursor = (hole + 1) & (value.capacity - 1);
    while collection_word(collection_buffer(value.handle), cursor * 24 + 16) != 0 {
        i64 moved_key = integer_read(collection_buffer(value.handle), cursor * 3);
        usize home = integer_hash(moved_key) & (value.capacity - 1);
        usize to_hole = (hole + value.capacity - home) & (value.capacity - 1);
        usize to_cursor = (cursor + value.capacity - home) & (value.capacity - 1);
        if to_hole < to_cursor {
            integer_write(collection_buffer(value.handle), hole * 3, moved_key);
            integer_write(collection_buffer(value.handle), hole * 3 + 1, integer_read(collection_buffer(value.handle), cursor * 3 + 1));
            collection_store(collection_buffer(value.handle), hole * 24 + 16, 1);
            hole = cursor;
        }
        cursor = (cursor + 1) & (value.capacity - 1);
    }
    collection_store(collection_buffer(value.handle), hole * 24 + 16, 0);
    value.count = value.count - 1;
    return status{code = 0};
}

export void i64_map_clear(ref I64Map value) { unsafe { if value.capacity != 0 { collection_clear(collection_buffer(value.handle), value.capacity * 24); } } value.count = 0; }

export resource I64Set { I64Map entries; }
export status i64_set(usize limit, out I64Set result) {
    I64Map entries;
    status created = i64_map(limit, out entries);
    if !created.ok { return created; }
    result = I64Set{own entries = entries};
    return status{code = 0};
}
export void i64_set_destroy(own I64Set value) { i64_map_destroy(value.entries); }
export status i64_set_add(ref I64Set value, i64 item) { return i64_map_put(value.entries, item, 0); }
export status i64_set_remove(ref I64Set value, i64 item) { return i64_map_remove(value.entries, item); }
export usize i64_set_count(ref const I64Set value) { return value.entries.count; }
export bool i64_set_contains(ref const I64Set value, i64 item) {
    i64 ignored;
    status found = i64_map_get(value.entries, item, out ignored);
    return found.ok;
}
export void i64_set_clear(ref I64Set value) { i64_map_clear(value.entries); }
