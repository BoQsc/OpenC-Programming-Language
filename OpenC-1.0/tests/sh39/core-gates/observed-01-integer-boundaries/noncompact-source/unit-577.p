import system.memory;
import system.text;

// Type and field-symbol IDs are compilation-local. Rebase retained runtime
// metadata structurally when a newly inserted declaration shifts those IDs.
unsafe usize sh28_remap_type(ref IrContext before, ref IrContext after,
    ptr byte mapping, usize type_id, usize depth) {
    if type_id >= before.types.length || depth > 64 { return semantic_type_error(); }
    usize cached = read_usize(mapping, type_id * size_of(usize)); if cached != 0 { return cached - 1; }
    usize kind = read_record_field(before.type_data, type_id, 0);
    usize one = read_record_field(before.type_data, type_id, 1);
    usize two = read_record_field(before.type_data, type_id, 2);
    usize three = read_record_field(before.type_data, type_id, 3);
    usize flags = read_record_field(before.type_data, type_id, 4);
    bool preserved = (flags / 8) % 2 == 1;
    if (kind >= 10 && kind <= 15) || preserved { one = sh28_remap_type(before, after, mapping, one, depth + 1); }
    usize candidate = 0;
    while candidate < after.types.length {
        if read_record_field(after.type_data, candidate, 0) == kind && read_record_field(after.type_data, candidate, 1) == one &&
            read_record_field(after.type_data, candidate, 2) == two && read_record_field(after.type_data, candidate, 3) == three &&
            read_record_field(after.type_data, candidate, 4) == flags { write_usize(mapping, type_id * size_of(usize), candidate + 1); return candidate; }
        candidate = candidate + 1;
    }
    if (kind >= 10 && kind <= 15) || preserved {
        usize derived = semantic_derived_type(after.type_data, after.types, kind, one, two, (flags & 1) != 0, (flags & 8) != 0);
        write_usize(mapping, type_id * size_of(usize), derived + 1); return derived;
    }
    return semantic_type_error();
}
unsafe usize sh28_remap_field(ref IrContext before, ref IrContext after, usize encoded) {
    if encoded == 0 || encoded > before.symbols.length { return encoded; }
    usize original = encoded - 1;
    if read_record_field(before.symbol_data, original, 0) != resolution_symbol_field() { return encoded; }
    usize candidate = 0;
    while candidate < after.symbols.length {
        if read_record_field(after.symbol_data, candidate, 0) == resolution_symbol_field() &&
            read_record_field(after.symbol_data, candidate, 1) == read_record_field(before.symbol_data, original, 1) &&
            read_record_field(after.symbol_data, candidate, 2) == read_record_field(before.symbol_data, original, 2) &&
            read_record_field(after.symbol_data, candidate, 3) == read_record_field(before.symbol_data, original, 3) { return candidate + 1; }
        candidate = candidate + 1;
    }
    return 0;
}
unsafe void sh28_remap_value(ref IrContext before, ref IrContext after, ptr byte mapping,
    ptr byte value, ref DBuffer touched, usize depth) {
    if value == null || depth > 64 { return; }
    usize type_id = read_record_field(value, 0, 2);
    usize marker = cast(usize, 1) << 63;
    if (type_id & marker) != 0 || type_id >= before.types.length { return; }
    usize representation = native_representation_type(before,type_id);
    usize kind = read_record_field(before.type_data, representation, 0);
    usize replacement = sh28_remap_type(before, after, mapping, type_id, 0);
    if replacement == semantic_type_error() && type_id != semantic_type_error() { touched.ok = false; }
    if touched.length + size_of(usize) > touched.capacity { touched.ok = false; return; }
    write_usize(touched.data, touched.length, resolution_pointer_encode(value)); touched.length = touched.length + size_of(usize);
    write_record_field(value, 0, 2, replacement | marker);
    write_record_field(value, 0, 4, sh28_remap_field(before, after, read_record_field(value, 0, 4)));
    usize address = read_record_field(value, 0, 3);
    if address != 0 {
        // Referents are visited through the retained SSA/aggregate roots.
        // Never follow a legal one-past pointer merely to rebase metadata.
        return;
    }
    if kind == 9 {
        usize symbol = c_named_type_symbol(before, representation);
        if symbol >= before.symbols.length || read_record_field(before.symbol_data, symbol, 0) == resolution_symbol_enum() { return; }
    }
    if kind == 9 || kind == 10 || kind == 11 {
        usize count = read_record_field(value, 0, 1); ptr byte fields = resolution_pointer_decode(read_record_field(value, 0, 0));
        usize index = 0;
        while index < count {
            sh28_remap_value(before, after, mapping, fields + index * record_stride(), touched, depth + 1); index = index + 1;
        }
    } else if (kind == 14 && read_record_field(value, 0, 0) != 0) || kind == 8 {
        usize payload = read_record_field(value, 0, 1);
        if payload != 0 { sh28_remap_value(before, after, mapping, resolution_pointer_decode(payload), touched, depth + 1); }
    }
}
unsafe bool sh28_metadata_identity(ref IrContext before, ref IrContext after) {
    if after.types.length < before.types.length || after.symbols.length < before.symbols.length { return false; }
    usize index = 0;
    while index < before.types.length {
        usize field = 0;
        while field < 5 {
            if read_record_field(before.type_data, index, field) != read_record_field(after.type_data, index, field) { return false; }
            field = field + 1;
        }
        index = index + 1;
    }
    index = 0;
    while index < before.symbols.length {
        if read_record_field(before.symbol_data, index, 0) == resolution_symbol_field() {
            usize field = 0;
            while field < 5 {
                if read_record_field(before.symbol_data, index, field) != read_record_field(after.symbol_data, index, field) { return false; }
                field = field + 1;
            }
        }
        index = index + 1;
    }
    return true;
}
unsafe usize sh28_remap_symbol(ref IrContext before, ref IrContext after, usize original) {
    if original >= before.symbols.length { return original; }
    usize candidate = 0;
    while candidate < after.symbols.length {
        if read_record_field(after.symbol_data, candidate, 0) == read_record_field(before.symbol_data, original, 0) &&
            read_record_field(after.symbol_data, candidate, 1) == read_record_field(before.symbol_data, original, 1) &&
            read_record_field(after.symbol_data, candidate, 2) == read_record_field(before.symbol_data, original, 2) &&
            read_record_field(after.symbol_data, candidate, 3) == read_record_field(before.symbol_data, original, 3) { return candidate; }
        candidate = candidate + 1;
    }
    return after.symbols.length;
}
unsafe bool sh28_session_remap(ref Sh28Session session, ref IrContext before, ref IrContext after) {
    // Imported function IDs can shift even when all retained type/field IDs
    // remain identical. Rebind cleanup targets independently of the fast path.
    usize cleanup = 0;
    while cleanup < session.cleanup_count {
        usize target = read_record_field(session.cleanups, cleanup, 4);
        if target < before.symbols.length {
            usize replacement = sh28_remap_symbol(before, after, target);
            if replacement >= after.symbols.length { return false; }
        }
        cleanup = cleanup + 1;
    }
    cleanup = 0;
    while cleanup < session.cleanup_count {
        usize target = read_record_field(session.cleanups, cleanup, 4);
        if target < before.symbols.length { write_record_field(session.cleanups, cleanup, 4, sh28_remap_symbol(before, after, target)); }
        cleanup = cleanup + 1;
    }
    if session.value_high_water <= 1 && session.cleanup_count == 0 { return true; }
    if sh28_metadata_identity(before, after) { return true; }
    usize capacity = (session.value_capacity + session.allocation_bytes / record_stride() + 32768) * size_of(usize);
    DBuffer touched = d_buffer_create(capacity);
    ptr byte mapping = memory.alloc((before.types.length + 1) * size_of(usize));
    if touched.data == null || mapping == null { d_buffer_destroy(touched); memory.free(mapping); return false; }
    usize index = 0;
    while index <= before.types.length { write_usize(mapping, index * size_of(usize), 0); index = index + 1; }
    index = 1;
    while index < session.value_high_water {
        sh28_remap_value(before, after, mapping, sh28_value(session, index), touched, 0); index = index + 1;
    }
    index = 0;
    while index < session.cleanup_count {
        ptr byte args = resolution_pointer_decode(read_record_field(session.cleanups, index, 2));
        usize count = read_record_field(session.cleanups, index, 3); usize argument = 0;
        while argument < count { sh28_remap_value(before, after, mapping, args + argument * record_stride(), touched, 0); argument = argument + 1; }
        index = index + 1;
    }
    index = 0; usize marker = cast(usize, 1) << 63;
    while index < touched.length {
        ptr byte value = resolution_pointer_decode(read_usize(touched.data, index));
        write_record_field(value, 0, 2, read_record_field(value, 0, 2) & ~marker); index = index + size_of(usize);
    }
    bool ok = touched.ok; d_buffer_destroy(touched); memory.free(mapping); return ok;
}
