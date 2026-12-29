import system.memory;

unsafe usize native_object_span(ref DBuffer objects, usize cursor) {
    if cursor > objects.length || objects.length - cursor < 24 { return 0; }
    usize size = native_read_u32(objects, cursor + 8);
    usize unwind = native_read_u32(objects, cursor + 12);
    usize relocations = native_read_u32(objects, cursor + 16);
    usize constants = native_read_u32(objects, cursor + 20);
    usize length = 24 + size + unwind + relocations * 8 + constants;
    if !objects.ok || length > objects.length - cursor { return 0; }
    return length;
}

unsafe bool native_live_reached(ref IrContext context, ref DBuffer objects, ptr byte reached) {
    usize count = context.symbols.length;
    if count == 0 || count > 1048576 || reached == null || !objects.ok { return false; }
    ptr byte locations = memory.alloc(count * size_of(usize));
    ptr byte pending = memory.alloc(count * size_of(usize));
    if locations == null || pending == null {
        memory.free(locations); memory.free(pending); return false;
    }
    scope memory.free(locations); scope memory.free(pending);
    usize index = 0;
    while index < count {
        write_usize(locations, index * size_of(usize), 0);
        *(reached + index) = cast(byte, 0); index = index + 1;
    }
    usize cursor = 0; usize entry = count;
    while cursor < objects.length {
        usize length = native_object_span(objects, cursor);
        if length == 0 { return false; }
        usize symbol = native_read_u32(objects, cursor);
        if symbol >= count || read_usize(locations, symbol * size_of(usize)) != 0 { return false; }
        write_usize(locations, symbol * size_of(usize), cursor + 1);
        if native_read_u32(objects, cursor + 4) != 0 {
            if entry != count { return false; }
            entry = symbol;
        }
        cursor = cursor + length;
    }
    if entry == count { return false; }
    cursor = 0;
    while cursor < objects.length {
        usize length = native_object_span(objects, cursor);
        if length == 0 { return false; }
        usize size = native_read_u32(objects, cursor + 8);
        usize unwind = native_read_u32(objects, cursor + 12);
        usize relocations = native_read_u32(objects, cursor + 16);
        usize constants = native_read_u32(objects, cursor + 20);
        usize relocation = cursor + 24 + size + unwind; index = 0;
        while index < relocations {
            usize at = native_read_u32(objects, relocation + index * 8);
            usize target = native_read_u32(objects, relocation + index * 8 + 4);
            if at > size || size - at < 4 { return false; }
            if target < 1073741824 {
                if target >= count || read_usize(locations, target * size_of(usize)) == 0 { return false; }
            } else if target < 2147483648 {
                if target - 1073741824 >= pe32_import_count() { return false; }
            } else if target < 3221225472 {
                if target - 2147483648 >= constants { return false; }
            } else if target < 4294967293 {
                if target - 3221225472 >= 512 { return false; }
            }
            index = index + 1;
        }
        cursor = cursor + length;
    }
    usize queued = 1; usize current = 0;
    write_usize(pending, 0, entry); *(reached + entry) = cast(byte, 1);
    while current < queued {
        usize symbol = read_usize(pending, current * size_of(usize));
        cursor = read_usize(locations, symbol * size_of(usize)) - 1;
        usize size = native_read_u32(objects, cursor + 8);
        usize unwind = native_read_u32(objects, cursor + 12);
        usize relocations = native_read_u32(objects, cursor + 16);
        usize relocation = cursor + 24 + size + unwind; index = 0;
        while index < relocations {
            usize target = native_read_u32(objects, relocation + index * 8 + 4);
            if target < count && *(reached + target) == cast(byte, 0) {
                if queued >= count { return false; }
                *(reached + target) = cast(byte, 1);
                write_usize(pending, queued * size_of(usize), target); queued = queued + 1;
            }
            index = index + 1;
        }
        current = current + 1;
    }
    return objects.ok && current == queued;
}

unsafe bool native_live_objects(ref IrContext context, ref DBuffer objects, ref DBuffer selected) {
    if selected.capacity < objects.length || context.symbols.length > 1048576 { return false; }
    ptr byte reached = memory.alloc(context.symbols.length + 1);
    if reached == null { return false; } scope memory.free(reached);
    if !native_live_reached(context, objects, reached) { return false; }
    usize cursor = 0;
    while cursor < objects.length && selected.ok {
        usize length = native_object_span(objects, cursor);
        if length == 0 { return false; }
        usize symbol = native_read_u32(objects, cursor);
        if *(reached + symbol) != cast(byte, 0) { d_put_raw(selected, objects.data + cursor, length); }
        cursor = cursor + length;
    }
    return objects.ok && selected.ok && selected.length != 0 && cursor == objects.length;
}
