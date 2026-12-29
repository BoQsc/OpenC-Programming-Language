import system.memory;

unsafe bool sh39_release_zip_ranges(ptr byte ranges, ptr byte scratch, usize count) {
    ptr byte from = ranges; ptr byte to = scratch; usize shift = 0;
    ptr byte buckets = memory.alloc(2048); if buckets == null { return false; } scope memory.free(buckets);
    while shift < 64 {
        usize cursor = 0; while cursor < 256 { memory.store_usize(buckets + cursor * 8, 0); cursor = cursor + 1; }
        cursor = 0;
        while cursor < count { usize bucket = (memory.load_usize(from + cursor * 16) >> shift) & 255; memory.store_usize(buckets + bucket * 8, memory.load_usize(buckets + bucket * 8) + 1); cursor = cursor + 1; }
        usize total = 0; cursor = 0;
        while cursor < 256 { usize size = memory.load_usize(buckets + cursor * 8); memory.store_usize(buckets + cursor * 8, total); total = total + size; cursor = cursor + 1; }
        cursor = 0;
        while cursor < count {
            usize start = memory.load_usize(from + cursor * 16); usize bucket = (start >> shift) & 255; usize target = memory.load_usize(buckets + bucket * 8); memory.store_usize(buckets + bucket * 8, target + 1);
            memory.store_usize(to + target * 16, start); memory.store_usize(to + target * 16 + 8, memory.load_usize(from + cursor * 16 + 8)); cursor = cursor + 1;
        }
        ptr byte previous = from; from = to; to = previous; shift = shift + 8;
    }
    usize end = 0; usize final_cursor = 0;
    while final_cursor < count { usize start = memory.load_usize(from + final_cursor * 16); if start < end { return false; } end = memory.load_usize(from + final_cursor * 16 + 8); final_cursor = final_cursor + 1; }
    return true;
}

unsafe status sh39_release_zip_open(text filename, ref Sh39ReleaseZip zip) {
    return sh39_release_zip_open_limits(filename, zip, 536870912, 30000);
}

unsafe status sh39_release_zip_open_aggregate(text filename, ref Sh39ReleaseZip zip) {
    return sh39_release_zip_open_limits(filename, zip, 4294967294, 262144);
}

unsafe status sh39_release_zip_open_limits(text filename, ref Sh39ReleaseZip zip, usize byte_limit, usize entry_limit) {
    if entry_limit == 0 || entry_limit > 262144 { return status{code = 2}; }
    if zip.handle != 0 || zip.scratch == null { return status{code = 2}; }
    usize handle; usize length; status opened = sh39_release_stream_open_limit(filename, byte_limit, out handle, out length); if !opened.ok { return opened; }
    zip.handle = handle; zip.bytes = length;
    if length < 22 { return status{code = 2}; }
    usize tail_length = length; if tail_length > 65557 { tail_length = 65557; }
    if !sh39_release_zip_read(zip, length - tail_length, zip.scratch, tail_length) { return status{code = 2}; }
    usize cursor = tail_length - 22; bool found = false;
    while true {
        if sh39_host_number(zip.scratch, cursor, 4) == 101010256 && sh39_host_number(zip.scratch, cursor + 20, 2) == tail_length - cursor - 22 { found = true; break; }
        if cursor == 0 { break; } cursor = cursor - 1;
    }
    if !found { return status{code = 2}; } ptr byte data = zip.scratch + cursor;
    usize end = length - tail_length + cursor; usize entries = sh39_host_number(data, 10, 2);
    usize central_bytes = sh39_host_number(data, 12, 4); usize central = sh39_host_number(data, 16, 4);
    if sh39_host_number(data, 4, 2) != 0 || sh39_host_number(data, 6, 2) != 0 || sh39_host_number(data, 8, 2) != entries { return status{code = 2}; }
    bool wide = entries == 65535 || central_bytes == 4294967295 || central == 4294967295;
    if end >= 20 {
        if !sh39_release_zip_read(zip, end - 20, zip.scratch, 20) { return status{code = 2}; }
        if sh39_host_number(zip.scratch, 0, 4) == 117853008 {
            if sh39_host_number(zip.scratch, 4, 4) != 0 || sh39_host_number(zip.scratch, 16, 4) != 1 { return status{code = 2}; }
            usize wide_offset = sh39_host_number(zip.scratch, 8, 8);
            if wide_offset > end - 20 || end - 20 - wide_offset < 56 || !sh39_release_zip_read(zip, wide_offset, zip.scratch, 56) { return status{code = 2}; }
            usize wide_size = sh39_host_number(zip.scratch, 4, 8);
            usize wide_entries = sh39_host_number(zip.scratch, 32, 8); usize wide_bytes = sh39_host_number(zip.scratch, 40, 8); usize wide_central = sh39_host_number(zip.scratch, 48, 8);
            if sh39_host_number(zip.scratch, 0, 4) != 101075792 || wide_size < 44 || wide_size != end - 20 - wide_offset - 12 ||
                sh39_host_number(zip.scratch, 16, 4) != 0 || sh39_host_number(zip.scratch, 20, 4) != 0 || sh39_host_number(zip.scratch, 24, 8) != wide_entries ||
                (entries != 65535 && entries != wide_entries) || (central_bytes != 4294967295 && central_bytes != wide_bytes) || (central != 4294967295 && central != wide_central) { return status{code = 2}; }
            entries = wide_entries; central_bytes = wide_bytes; central = wide_central; end = wide_offset; wide = false;
        }
    }
    if wide || entries > entry_limit || central > end || central_bytes != end - central || (entries == 0 && central_bytes != 0) { return status{code = 2}; }
    zip.central = central; zip.central_bytes = central_bytes; zip.entries = entries; zip.cursor = central; zip.ordinal = 0; zip.ok = true;
    ptr byte ranges = memory.alloc(entries * 32 + 1); if ranges == null { zip.ok = false; return status{code = 3}; } scope memory.free(ranges);
    DBuffer names = d_buffer_create(393212); ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    usize index = 0;
    while index < entries {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { zip.ok = false; return status{code = 2}; }
        memory.store_usize(ranges + index * 16, entry.start); memory.store_usize(ranges + index * 16 + 8, entry.end); index = index + 1;
    }
    Sh39ReleaseZipEntry absent; status completed = sh39_release_zip_next(zip, names, out absent);
    if completed.code != 1 || !sh39_release_zip_ranges(ranges, ranges + entries * 16, entries) { zip.ok = false; return status{code = 2}; }
    zip.cursor = central; zip.ordinal = 0; return status{code = 0};
}
