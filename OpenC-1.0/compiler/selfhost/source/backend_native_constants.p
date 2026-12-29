import system.memory;
import system.text;

unsafe usize native_pool_substring_bucket(ptr byte data) {
    return ir_name_hash(text.from_utf8(data, 4), 0, 4, 0) % 8192;
}

unsafe usize native_pool_substring(ref DBuffer pool, ptr byte heads, ptr byte entries, ptr byte incoming, usize length) {
    if length < 4 { return ~cast(usize, 0); }
    usize linked = read_usize(heads, native_pool_substring_bucket(incoming) * 8);
    while linked != 0 {
        usize entry = (linked - 1) * 24; usize offset = read_usize(entries, entry); usize available = read_usize(entries, entry + 8);
        if length <= available && offset <= pool.length && length <= pool.length - offset && coff_link_bytes_equal(pool.data + offset, length, incoming, length) { return offset; }
        linked = read_usize(entries, entry + 16);
    }
    return ~cast(usize, 0);
}

unsafe void native_pool_substring_index(ref DBuffer pool, ptr byte heads, ptr byte entries, ref usize count, usize first, usize length) {
    usize offset = 0;
    while offset + 4 <= length && count < 65536 {
        if offset == 0 || *(pool.data + first + offset - 1) == cast(byte, 0) {
            usize bucket = native_pool_substring_bucket(pool.data + first + offset);
            write_usize(entries, count * 24, first + offset); write_usize(entries, count * 24 + 8, length - offset);
            write_usize(entries, count * 24 + 16, read_usize(heads, bucket * 8)); count = count + 1; write_usize(heads, bucket * 8, count);
        }
        offset = offset + 1;
    }
}

unsafe bool native_intern_constant_pools(ref DBuffer objects, ref DBuffer pool, ptr byte offsets, usize count, ptr byte reached) {
    if count > 1048576 || offsets == null { return false; }
    usize capacity = ir_index_capacity(count * 2 + 16);
    ptr byte heads = memory.alloc(capacity * size_of(usize));
    ptr byte links = memory.alloc((count + 1) * size_of(usize));
    ptr byte lengths = memory.alloc((count + 1) * size_of(usize));
    if heads == null || links == null || lengths == null {
        memory.free(heads); memory.free(links); memory.free(lengths); return false;
    }
    scope memory.free(heads); scope memory.free(links); scope memory.free(lengths);
    ptr byte substring_heads = memory.alloc(8192 * 8); ptr byte substring_entries = memory.alloc(65536 * 24);
    if substring_heads == null || substring_entries == null { memory.free(substring_heads); memory.free(substring_entries); return false; }
    scope memory.free(substring_heads); scope memory.free(substring_entries); usize substring_count = 0;
    usize index = 0;
    while index < capacity { write_usize(heads, index * size_of(usize), 0); index = index + 1; }
    index = 0; while index < 8192 { write_usize(substring_heads, index * 8, 0); index = index + 1; }
    usize cursor = 0; usize ordinal = 0;
    while cursor < objects.length && objects.ok && pool.ok {
        if objects.length - cursor < 24 { return false; }
        usize size = native_read_u32(objects, cursor + 8);
        usize unwind = native_read_u32(objects, cursor + 12);
        usize relocations = native_read_u32(objects, cursor + 16);
        usize constants = native_read_u32(objects, cursor + 20);
        usize start = cursor + 24 + size + unwind + relocations * 8;
        if start > objects.length || constants > objects.length - start { return false; }
        usize symbol = native_read_u32(objects, cursor);
        if reached != null && *(reached + symbol) == cast(byte, 0) { cursor = start + constants; continue; }
        if ordinal >= count { return false; }
        usize offset = 0;
        if constants != 0 {
            usize bucket = ir_name_hash(text.from_utf8(objects.data + start, constants), 0, constants, 0) % capacity;
            usize linked = read_usize(heads, bucket * size_of(usize));
            bool found = false;
            while linked != 0 && !found {
                usize previous = linked - 1;
                if previous >= ordinal { return false; }
                usize prior_size = read_usize(lengths, previous * size_of(usize));
                usize prior_offset = read_usize(offsets, previous * size_of(usize));
                if prior_offset > pool.length || prior_size > pool.length - prior_offset { return false; }
                if prior_size == constants && coff_link_bytes_equal(pool.data + prior_offset, prior_size, objects.data + start, constants) {
                    offset = prior_offset; found = true;
                }
                linked = read_usize(links, previous * size_of(usize));
            }
            if !found {
                usize shared = native_pool_substring(pool, substring_heads, substring_entries, objects.data + start, constants);
                if shared != ~cast(usize, 0) { offset = shared; found = true; }
            }
            if !found {
                offset = pool.length;
                d_put_raw(pool, objects.data + start, constants);
                native_pool_substring_index(pool, substring_heads, substring_entries, substring_count, offset, constants);
                write_usize(lengths, ordinal * size_of(usize), constants);
                write_usize(links, ordinal * size_of(usize), read_usize(heads, bucket * size_of(usize)));
                write_usize(heads, bucket * size_of(usize), ordinal + 1);
            }
        }
        write_usize(offsets, ordinal * size_of(usize), offset);
        ordinal = ordinal + 1; cursor = start + constants;
    }
    return objects.ok && pool.ok && cursor == objects.length && ordinal == count;
}
