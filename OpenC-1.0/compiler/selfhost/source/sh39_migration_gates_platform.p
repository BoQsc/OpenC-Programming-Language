import system.memory;
import system.text;

unsafe bool sh39_migration_listing(ref Sh39FilesHost host, text directory, ref DBuffer names) {
    ptr byte pattern = sh28_platform_utf16(sh39_library_join(directory, "*")); if pattern == null { return false; } scope memory.free(pattern);
    ptr byte data = memory.alloc(592); if data == null { return false; } scope memory.free(data);
    usize handle = sh39_files_os(host, 2, sh39_files_word(pattern), sh39_files_word(data), 0, 0, 0, 0, 0, 0);
    if handle == ~cast(usize, 0) { return false; } bool okay = true; bool more = true; usize count = 0;
    while more && okay {
        usize units = 0; while units < 260 && (*(data + 44 + units * 2) != cast(byte, 0) || *(data + 45 + units * 2) != cast(byte, 0)) { units = units + 1; }
        DBuffer name = d_buffer_create(1041);
        if units == 0 || units == 260 { okay = false; }
        else {
            usize bytes = sh39_files_os(host, 18, 65001, 128, sh39_files_word(data + 44), units, sh39_files_word(name.data), 1040, 0, 0);
            if bytes == 0 || bytes > 1040 { okay = false; } else { name.length = bytes; }
        }
        if okay && d_buffer_text(name) != "." && d_buffer_text(name) != ".." {
            d_put(names, d_buffer_text(name)); usize attributes = sh39_files_u32(data);
            if (attributes & 16) != 0 { d_put_byte(names, 47); } if (attributes & 1024) != 0 { d_put_byte(names, 64); }
            d_put_byte(names, 10); count = count + 1; if count > 4096 { okay = false; }
        }
        d_buffer_destroy(name);
        if okay { more = sh39_files_os(host, 3, handle, sh39_files_word(data), 0, 0, 0, 0, 0, 0) != 0; }
    }
    if okay && sh39_files_os(host, 12, 0, 0, 0, 0, 0, 0, 0, 0) != 18 { okay = false; }
    bool closed = sh39_files_os(host, 4, handle, 0, 0, 0, 0, 0, 0, 0) != 0; return okay && closed && names.ok;
}

unsafe bool sh39_migration_only(ref Sh39FilesHost host, text directory, text expected) {
    DBuffer names = d_buffer_create(65536); bool okay = sh39_migration_listing(host, directory, names) && d_buffer_text(names) == expected;
    d_buffer_destroy(names); return okay;
}

unsafe void sh39_migration_word16(ptr byte data, usize offset, usize value) {
    *(data + offset) = cast(byte, value & 255); *(data + offset + 1) = cast(byte, (value >> 8) & 255);
}

unsafe bool sh39_migration_junction(ref Sh39FilesHost host, text link, text target) {
    if !sh39_files_mkdir(host, link) { return false; }
    ptr byte input = sh28_platform_utf16(target); ptr byte full = memory.alloc(65536);
    if input == null || full == null { memory.free(input); memory.free(full); return false; }
    scope memory.free(input); scope memory.free(full);
    usize units = sh39_files_os(host, 19, sh39_files_word(input), 32768, sh39_files_word(full), 0, 0, 0, 0, 0);
    if units < 3 || units >= 32768 { return false; }
    bool unc = *(full) == cast(byte, 92) && *(full + 2) == cast(byte, 92);
    usize skipped = 0; usize prefix = 4; if unc { skipped = 2; prefix = 8; }
    usize substitute_units = prefix + units - skipped; usize path_bytes = (substitute_units + 1 + units + 1) * 2; usize total = 16 + path_bytes;
    if total > 16384 { return false; }
    ptr byte data = memory.alloc(total); if data == null { return false; } scope memory.free(data);
    usize cursor = 0; while cursor < total { *(data + cursor) = cast(byte, 0); cursor = cursor + 1; }
    sh28_u32(data, 0, 2684354563); sh39_migration_word16(data, 4, total - 8);
    sh39_migration_word16(data, 8, 0); sh39_migration_word16(data, 10, substitute_units * 2);
    sh39_migration_word16(data, 12, (substitute_units + 1) * 2); sh39_migration_word16(data, 14, units * 2);
    text marker = "\\??\\"; if unc { marker = "\\??\\UNC\\"; }
    cursor = 0; while cursor < prefix { *(data + 16 + cursor * 2) = cast(byte, byte_at_or_zero(marker, cursor)); cursor = cursor + 1; }
    cursor = skipped; while cursor < units {
        *(data + 16 + (prefix + cursor - skipped) * 2) = *(full + cursor * 2);
        *(data + 17 + (prefix + cursor - skipped) * 2) = *(full + cursor * 2 + 1); cursor = cursor + 1;
    }
    cursor = 0; usize print_start = 16 + (substitute_units + 1) * 2;
    while cursor < units * 2 { *(data + print_start + cursor) = *(full + cursor); cursor = cursor + 1; }
    ptr byte wide = sh28_platform_utf16(link); if wide == null { return false; } scope memory.free(wide);
    usize handle = sh39_capture_open(wide, 1073741824, 7, null, 3, 35651584, 0); if handle == ~cast(usize, 0) { return false; }
    scope sh39_capture_close_handle(handle); u32 returned_bytes = 0; usize returned = 0;
    usize[8] arguments = {handle, 589988, sh28_address(data), total, 0, 0, sh28_address(reinterpret(ptr byte, &returned_bytes)), 0};
    status called = sh39_host_call("DeviceIoControl", reinterpret(ptr byte, &arguments), 8, returned);
    return called.ok && returned != 0 && (sh39_files_attributes(host, link) & 1040) == 1040;
}

unsafe bool sh39_migration_unlink_junction(ref Sh39FilesHost host, text link) {
    if (sh39_files_attributes(host, link) & 1040) != 1040 { return false; }
    ptr byte wide = sh28_platform_utf16(link); if wide == null { return false; } scope memory.free(wide);
    return sh39_files_os(host, 14, sh39_files_word(wide), 0, 0, 0, 0, 0, 0, 0) != 0;
}
