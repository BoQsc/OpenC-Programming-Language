import system.memory;
import system.text;

struct Sh39ReleaseZip { usize handle; usize bytes; usize central; usize central_bytes; usize entries; usize cursor; usize ordinal; ptr byte scratch; bool ok; }
struct Sh39ReleaseZipEntry { text name; text original; usize offset; usize compressed; usize bytes; usize crc; usize method; usize start; usize end; bool directory; }

unsafe Sh39ReleaseZip sh39_release_zip_create() {
    ptr byte scratch = memory.alloc(196800);
    return Sh39ReleaseZip{handle = 0, bytes = 0, central = 0, central_bytes = 0, entries = 0, cursor = 0, ordinal = 0, own scratch = scratch, ok = false};
}

unsafe void sh39_release_zip_destroy_owner(ptr byte owner) {
    ref Sh39ReleaseZip zip = *reinterpret(ptr Sh39ReleaseZip, owner);
    sh39_release_handle_close(zip.handle); zip.handle = 0;
    if zip.scratch != null { memory.free(zip.scratch); zip.scratch = null; } zip.ok = false;
}

unsafe bool sh39_release_zip_read(ref Sh39ReleaseZip zip, usize offset, ptr byte data, usize length) {
    return offset <= zip.bytes && length <= zip.bytes - offset && sh39_release_stream_seek(zip.handle, offset) && sh39_release_stream_read(zip.handle, data, length);
}

unsafe bool sh39_release_zip_extended(ptr byte data, usize length, ref usize bytes, ref usize compressed, ref usize offset, ref usize disk) {
    bool needed = bytes == 4294967295 || compressed == 4294967295 || offset == 4294967295 || disk == 65535;
    bool found = false; usize cursor = 0;
    while cursor < length {
        if length - cursor < 4 { return false; } usize kind = sh39_host_number(data, cursor, 2); usize size = sh39_host_number(data, cursor + 2, 2); cursor = cursor + 4;
        if size > length - cursor { return false; }
        if kind == 1 {
            if found { return false; } found = true; usize used = 0;
            if bytes == 4294967295 { if size - used < 8 { return false; } bytes = sh39_host_number(data, cursor + used, 8); used = used + 8; }
            if compressed == 4294967295 { if size - used < 8 { return false; } compressed = sh39_host_number(data, cursor + used, 8); used = used + 8; }
            if offset == 4294967295 { if size - used < 8 { return false; } offset = sh39_host_number(data, cursor + used, 8); used = used + 8; }
            if disk == 65535 { if size - used < 4 { return false; } disk = sh39_host_number(data, cursor + used, 4); }
        }
        cursor = cursor + size;
    }
    return !needed || found;
}

unsafe bool sh39_release_zip_component(ptr byte data, usize start, usize length) {
    if length == 0 { return false; }
    usize last = cast(usize, cast(u8, *(data + start + length - 1))); if last == 32 || last == 46 { return false; }
    if length < 3 { return true; }
    usize first = cast(usize, cast(u8, *(data + start))) | 32;
    usize second = cast(usize, cast(u8, *(data + start + 1))) | 32;
    usize third = cast(usize, cast(u8, *(data + start + 2))) | 32;
    bool short_reserved = (first == 99 && second == 111 && third == 110) || (first == 112 && second == 114 && third == 110) ||
        (first == 97 && second == 117 && third == 120) || (first == 110 && second == 117 && third == 108);
    if short_reserved && (length == 3 || cast(u8, *(data + start + 3)) == 46) { return false; }
    bool port = (first == 99 && second == 111 && third == 109) || (first == 108 && second == 112 && third == 116);
    if port && length >= 4 {
        usize digit = cast(usize, cast(u8, *(data + start + 3)));
        if digit >= 49 && digit <= 57 && (length == 4 || cast(u8, *(data + start + 4)) == 46) { return false; }
    }
    return true;
}

unsafe status sh39_release_zip_name(ref Sh39ReleaseZip zip, usize raw_length, usize flags, ref DBuffer names, out text original, out text normalized, out bool directory) {
    names.length = 0; names.ok = true; usize codepage = 437; usize options = 0;
    if (flags & 2048) != 0 { codepage = 65001; options = 8; }
    usize returned = 0; usize[6] decode = {codepage, options, sh28_platform_word(zip.scratch + 64), raw_length, sh28_platform_word(zip.scratch + 65600), 65535};
    status decoded = sh39_host_call("MultiByteToWideChar", reinterpret(ptr byte, &decode), 6, returned);
    if !decoded.ok || returned == 0 || returned > 65535 { return status{code = 2}; }
    usize[8] encode = {65001, 128, sh28_platform_word(zip.scratch + 65600), returned, sh28_platform_word(names.data), names.capacity / 2, 0, 0};
    status encoded = sh39_host_call("WideCharToMultiByte", reinterpret(ptr byte, &encode), 8, returned);
    if !encoded.ok || returned == 0 || returned > names.capacity / 2 { return status{code = 2}; }
    usize length = returned; names.length = length; usize cursor = 0;
    usize first = cast(usize, cast(u8, *(names.data))); if first == 47 || first == 92 { return status{code = 2}; }
    usize final = cast(usize, cast(u8, *(names.data + length - 1))); bool is_directory = final == 47 || final == 92;
    while cursor < length {
        usize start = cursor;
        while cursor < length {
            usize value = cast(usize, cast(u8, *(names.data + cursor))); if value == 47 || value == 92 { break; }
            if value < 32 || value == 127 || value == 58 || value == 34 || value == 60 || value == 62 || value == 124 || value == 63 || value == 42 { return status{code = 2}; }
            cursor = cursor + 1;
        }
        usize component = cursor - start;
        if component == 2 && cast(u8, *(names.data + start)) == 46 && cast(u8, *(names.data + start + 1)) == 46 { return status{code = 2}; }
        if component != 0 && !(component == 1 && cast(u8, *(names.data + start)) == 46) {
            if !sh39_release_zip_component(names.data, start, component) { return status{code = 2}; }
            if names.length > length { d_put_byte(names, 47); }
            usize position = start; while position < cursor { d_put_byte(names, cast(u8, *(names.data + position))); position = position + 1; }
        }
        if cursor < length { cursor = cursor + 1; }
    }
    if !names.ok || names.length == length { return status{code = 2}; }
    original = text.from_utf8(names.data, length); normalized = text.from_utf8(names.data + length, names.length - length); directory = is_directory; return status{code = 0};
}

unsafe status sh39_release_zip_next(ref Sh39ReleaseZip zip, ref DBuffer names, out Sh39ReleaseZipEntry entry) {
    if !zip.ok { return status{code = 2}; }
    if zip.ordinal == zip.entries { if zip.cursor == zip.central + zip.central_bytes { return status{code = 1}; } zip.ok = false; return status{code = 2}; }
    ptr byte data = zip.scratch;
    if zip.cursor > zip.central + zip.central_bytes || zip.central + zip.central_bytes - zip.cursor < 46 || !sh39_release_zip_read(zip, zip.cursor, data, 46) { zip.ok = false; return status{code = 2}; }
    usize flags = sh39_host_number(data, 8, 2); usize method = sh39_host_number(data, 10, 2); usize crc = sh39_host_number(data, 16, 4);
    usize compressed = sh39_host_number(data, 20, 4); usize bytes = sh39_host_number(data, 24, 4);
    usize name_length = sh39_host_number(data, 28, 2); usize extra_length = sh39_host_number(data, 30, 2); usize comment = sh39_host_number(data, 32, 2);
    usize disk = sh39_host_number(data, 34, 2); usize attributes = sh39_host_number(data, 38, 4); usize start = sh39_host_number(data, 42, 4);
    usize record = 46 + name_length + extra_length + comment;
    if sh39_host_number(data, 0, 4) != 33639248 || sh39_host_number(data, 6, 2) > 45 || name_length == 0 || (flags & ~cast(usize, 2062)) != 0 || (method != 0 && method != 8) ||
        ((attributes >> 16) & 61440) == 40960 || record > zip.central + zip.central_bytes - zip.cursor { zip.ok = false; return status{code = 2}; }
    if !sh39_release_zip_read(zip, zip.cursor + 46, data + 64, name_length) || !sh39_release_zip_read(zip, zip.cursor + 46 + name_length, data + 131200, extra_length) ||
        !sh39_release_zip_extended(data + 131200, extra_length, bytes, compressed, start, disk) { zip.ok = false; return status{code = 2}; }
    if disk != 0 || start > zip.central || zip.central - start < 30 || compressed > zip.bytes || bytes > 536870912 || !sh39_release_zip_read(zip, start, data, 30) { zip.ok = false; return status{code = 2}; }
    usize local_extra = sh39_host_number(data, 28, 2); usize local_bytes = sh39_host_number(data, 22, 4); usize local_compressed = sh39_host_number(data, 18, 4);
    usize local_crc = sh39_host_number(data, 14, 4); bool wide_descriptor = local_bytes == 4294967295 || local_compressed == 4294967295;
    if sh39_host_number(data, 0, 4) != 67324752 || sh39_host_number(data, 6, 2) != flags || sh39_host_number(data, 8, 2) != method || sh39_host_number(data, 26, 2) != name_length ||
        30 + name_length + local_extra > zip.central - start { zip.ok = false; return status{code = 2}; }
    if !sh39_release_zip_read(zip, start + 30, data + 65600, name_length) { zip.ok = false; return status{code = 2}; }
    usize cursor = 0; while cursor < name_length { if *(data + 64 + cursor) != *(data + 65600 + cursor) { zip.ok = false; return status{code = 2}; } cursor = cursor + 1; }
    if !sh39_release_zip_read(zip, start + 30 + name_length, data + 131200, local_extra) { zip.ok = false; return status{code = 2}; }
    usize ignored_offset = 0; usize ignored_disk = 0;
    if !sh39_release_zip_extended(data + 131200, local_extra, local_bytes, local_compressed, ignored_offset, ignored_disk) { zip.ok = false; return status{code = 2}; }
    if (flags & 8) == 0 {
        if local_crc != crc || local_bytes != bytes || local_compressed != compressed { zip.ok = false; return status{code = 2}; }
    } else if (local_crc != 0 && local_crc != crc) || (local_bytes != 0 && local_bytes != bytes) || (local_compressed != 0 && local_compressed != compressed) { zip.ok = false; return status{code = 2}; }
    usize offset = start + 30 + name_length + local_extra;
    if compressed > zip.central - offset || (method == 0 && compressed != bytes) { zip.ok = false; return status{code = 2}; }
    usize end = offset + compressed;
    if (flags & 8) != 0 {
        usize descriptor_bytes = 12; if wide_descriptor { descriptor_bytes = 20; }
        if zip.central - end < descriptor_bytes || !sh39_release_zip_read(zip, end, data, descriptor_bytes) { zip.ok = false; return status{code = 2}; }
        usize prefix = 0;
        if sh39_host_number(data, 0, 4) == 134695760 {
            prefix = 4; if zip.central - end < descriptor_bytes + 4 || !sh39_release_zip_read(zip, end, data, descriptor_bytes + 4) { zip.ok = false; return status{code = 2}; }
        }
        usize width = 4; if wide_descriptor { width = 8; }
        if sh39_host_number(data, prefix, 4) != crc || sh39_host_number(data, prefix + 4, width) != compressed || sh39_host_number(data, prefix + 4 + width, width) != bytes { zip.ok = false; return status{code = 2}; }
        end = end + descriptor_bytes + prefix;
    }
    text original; text normalized; bool directory;
    status named = sh39_release_zip_name(zip, name_length, flags, names, out original, out normalized, out directory); if !named.ok { zip.ok = false; return named; }
    entry = Sh39ReleaseZipEntry{name = normalized, original = original, offset = offset, compressed = compressed, bytes = bytes, crc = crc, method = method, start = start, end = end, directory = directory};
    zip.cursor = zip.cursor + record; zip.ordinal = zip.ordinal + 1; return status{code = 0};
}
