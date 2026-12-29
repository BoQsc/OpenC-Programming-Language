import system.memory;

unsafe void native_object_order_swap(ptr byte entries, usize left, usize right) {
    usize offset = read_usize(entries, left * 16); usize symbol = read_usize(entries, left * 16 + 8);
    write_usize(entries, left * 16, read_usize(entries, right * 16)); write_usize(entries, left * 16 + 8, read_usize(entries, right * 16 + 8));
    write_usize(entries, right * 16, offset); write_usize(entries, right * 16 + 8, symbol);
}

unsafe void native_object_order_sift(ptr byte entries, usize count, usize root) {
    while root < count / 2 {
        usize child = root * 2 + 1;
        if child + 1 < count && read_usize(entries, child * 16 + 8) < read_usize(entries, (child + 1) * 16 + 8) { child = child + 1; }
        if read_usize(entries, root * 16 + 8) >= read_usize(entries, child * 16 + 8) { return; }
        native_object_order_swap(entries, root, child); root = child;
    }
}

unsafe bool native_object_order(ref IrContext context, ref DBuffer objects, ref DBuffer canonical, ref bool changed) {
    changed = false; if !objects.ok || objects.length > 536870912 { return false; }
    usize cursor = 0; usize count = 0; usize previous = 0; bool ordered = true;
    while cursor < objects.length {
        usize length = native_object_span(objects, cursor); if length == 0 { return false; }
        usize symbol = native_read_u32(objects, cursor); if symbol >= context.symbols.length { return false; }
        if count != 0 && symbol <= previous { ordered = false; } previous = symbol; count = count + 1;
        if count > 1048576 { return false; } cursor = cursor + length;
    }
    if cursor != objects.length || count == 0 { return false; } if ordered { return true; }
    ptr byte entries = memory.alloc(count * 16); if entries == null { return false; } scope memory.free(entries);
    cursor = 0; usize index = 0;
    while index < count {
        write_usize(entries, index * 16, cursor); write_usize(entries, index * 16 + 8, native_read_u32(objects, cursor)); cursor = cursor + native_object_span(objects, cursor); index = index + 1;
    }
    usize root = count / 2; while root != 0 { root = root - 1; native_object_order_sift(entries, count, root); }
    usize end = count; while end > 1 { end = end - 1; native_object_order_swap(entries, 0, end); native_object_order_sift(entries, end, 0); }
    index = 1; while index < count { if read_usize(entries, (index - 1) * 16 + 8) >= read_usize(entries, index * 16 + 8) { return false; } index = index + 1; }
    d_buffer_destroy(canonical); canonical = d_buffer_create(objects.length); index = 0;
    while index < count && canonical.ok {
        usize offset = read_usize(entries, index * 16); usize length = native_object_span(objects, offset); if length == 0 { return false; }
        d_put_raw(canonical, objects.data + offset, length); index = index + 1;
    }
    changed = canonical.ok && canonical.length == objects.length && index == count; return objects.ok && changed;
}
