import system.text;

struct Sh39PlatformPe { usize optional_offset; usize table; usize sections; usize headers; bool valid; }

unsafe bool sh39_platform_span(ref DBuffer bytes, usize offset, usize length) { return bytes.ok && offset <= bytes.length && length <= bytes.length - offset; }

unsafe usize sh39_platform_number(ref DBuffer bytes, usize offset, usize width) {
    if !sh39_platform_span(bytes, offset, width) || width > 8 { return 0; } return sh39_host_number(bytes.data, offset, width);
}

unsafe Sh39PlatformPe sh39_platform_pe(ref DBuffer bytes) {
    Sh39PlatformPe image = Sh39PlatformPe{optional_offset = 0, table = 0, sections = 0, headers = 0, valid = false};
    if !sh39_platform_span(bytes, 0, 64) || sh39_platform_number(bytes, 0, 2) != 23117 { return image; }
    usize signature = sh39_platform_number(bytes, 60, 4);
    if !sh39_platform_span(bytes, signature, 24) || sh39_platform_number(bytes, signature, 4) != 17744 || sh39_platform_number(bytes, signature + 4, 2) != 34404 { return image; }
    image.optional_offset = signature + 24; usize optional_size = sh39_platform_number(bytes, signature + 20, 2);
    if optional_size != 240 || !sh39_platform_span(bytes, image.optional_offset, optional_size) || sh39_platform_number(bytes, image.optional_offset, 2) != 523 || sh39_platform_number(bytes, image.optional_offset + 108, 4) < 16 { return image; }
    image.table = image.optional_offset + optional_size; image.sections = sh39_platform_number(bytes, signature + 6, 2); image.headers = sh39_platform_number(bytes, image.optional_offset + 60, 4);
    if image.sections == 0 || image.sections > 96 || image.headers > bytes.length || !sh39_platform_span(bytes, image.table, image.sections * 40) { return image; }
    usize index = 0; while index < image.sections {
        usize at = image.table + index * 40;
        if !sh39_platform_span(bytes, sh39_platform_number(bytes, at + 20, 4), sh39_platform_number(bytes, at + 16, 4)) { return image; }
        index = index + 1;
    }
    image.valid = true; return image;
}

unsafe usize sh39_platform_rva(ref DBuffer bytes, ref Sh39PlatformPe image, usize rva, usize length) {
    if !image.valid { return bytes.length; }
    if rva < image.headers && length <= image.headers - rva && sh39_platform_span(bytes, rva, length) { return rva; }
    usize index = 0; usize result = bytes.length;
    while index < image.sections {
        usize at = image.table + index * 40; usize start = sh39_platform_number(bytes, at + 12, 4); usize raw = sh39_platform_number(bytes, at + 16, 4);
        if rva >= start && rva - start < raw && length <= raw - (rva - start) {
            usize offset = sh39_platform_number(bytes, at + 20, 4) + rva - start;
            if result != bytes.length || !sh39_platform_span(bytes, offset, length) { return bytes.length; } result = offset;
        }
        index = index + 1;
    }
    return result;
}

unsafe usize sh39_platform_section(ref DBuffer bytes, ref Sh39PlatformPe image, text name) {
    usize index = 0; while image.valid && index < image.sections {
        usize at = image.table + index * 40; usize length = 0; while length < 8 && *(bytes.data + at + length) != cast(byte, 0) { length = length + 1; }
        if text.from_utf8(bytes.data + at, length) == name { return at; } index = index + 1;
    }
    return bytes.length;
}

unsafe text sh39_platform_cstring(ref DBuffer bytes, ref Sh39PlatformPe image, usize rva) {
    usize length = 0; usize first = sh39_platform_rva(bytes, image, rva, 1); if first == bytes.length { return ""; }
    while length < 4096 {
        usize at = sh39_platform_rva(bytes, image, rva + length, 1); if at != first + length || at == bytes.length { return ""; }
        if *(bytes.data + at) == cast(byte, 0) { return text.from_utf8(bytes.data + first, length); } length = length + 1;
    }
    return "";
}

unsafe usize sh39_platform_directory(ref DBuffer bytes, ref Sh39PlatformPe image, usize index, bool size) {
    if !image.valid || index >= 16 { return 0; } usize offset = image.optional_offset + 112 + index * 8; if size { offset = offset + 4; }
    return sh39_platform_number(bytes, offset, 4);
}

unsafe bool sh39_platform_imports(ref DBuffer bytes, ref Sh39PlatformPe image, ref DBuffer dlls, ref DBuffer functions) {
    usize rva = sh39_platform_directory(bytes, image, 1, false); usize size = sh39_platform_directory(bytes, image, 1, true);
    if !image.valid || rva == 0 || size < 20 || size > 1048576 { return false; } usize offset = 0;
    while offset + 20 <= size {
        usize at = sh39_platform_rva(bytes, image, rva + offset, 20); if at == bytes.length { return false; }
        usize lookup = sh39_platform_number(bytes, at, 4); usize name = sh39_platform_number(bytes, at + 12, 4); usize iat = sh39_platform_number(bytes, at + 16, 4);
        if lookup == 0 && name == 0 && iat == 0 { return dlls.ok && functions.ok; }
        text dll = sh39_platform_cstring(bytes, image, name); if dll == "" { return false; }
        usize cursor = 0; while cursor < text.byte_length(dll) { u8 value = byte_at_or_zero(dll, cursor); if value >= 65 && value <= 90 { value = value + 32; } d_put_byte(dlls, value); cursor = cursor + 1; } d_put_byte(dlls, 10);
        if lookup == 0 { lookup = iat; } usize entry = 0; bool terminated = false;
        while entry < 65536 {
            usize thunk = sh39_platform_rva(bytes, image, lookup + entry * 8, 8); if thunk == bytes.length { return false; }
            usize value = sh39_platform_number(bytes, thunk, 8); if value == 0 { terminated = true; break; }
            if value >> 63 != 0 { return false; } text function = sh39_platform_cstring(bytes, image, value + 2); if function == "" { return false; }
            d_put(functions, function); d_put_byte(functions, 10); entry = entry + 1;
        }
        if !terminated { return false; } offset = offset + 20;
    }
    return false;
}

unsafe bool sh39_platform_unwind(ref DBuffer bytes, ref Sh39PlatformPe image, usize expected) {
    usize rva = sh39_platform_directory(bytes, image, 3, false); usize size = sh39_platform_directory(bytes, image, 3, true);
    usize code = sh39_platform_section(bytes, image, ".text"); usize unwind = sh39_platform_section(bytes, image, ".xdata");
    if rva == 0 || size != expected * 12 || expected == 0 || code == bytes.length || unwind == bytes.length { return false; }
    usize code_start = sh39_platform_number(bytes, code + 12, 4); usize code_end = code_start + sh39_platform_number(bytes, code + 8, 4);
    usize info_start = sh39_platform_number(bytes, unwind + 12, 4); usize info_end = info_start + sh39_platform_number(bytes, unwind + 8, 4);
    usize previous_end = code_start; usize index = 0;
    while index < expected {
        usize row = sh39_platform_rva(bytes, image, rva + index * 12, 12); if row == bytes.length { return false; }
        usize start = sh39_platform_number(bytes, row, 4); usize end = sh39_platform_number(bytes, row + 4, 4); usize info = sh39_platform_number(bytes, row + 8, 4);
        if start < previous_end || start >= end || end > code_end || info < info_start || info >= info_end { return false; }
        usize at = sh39_platform_rva(bytes, image, info, 4); if at == bytes.length { return false; }
        usize slots = sh39_platform_number(bytes, at + 2, 1); usize encoded = 4 + ((slots + 1) / 2) * 4;
        if sh39_platform_number(bytes, at, 1) != 1 || sh39_platform_number(bytes, at + 1, 1) > end - start || sh39_platform_number(bytes, at + 3, 1) != 0 || encoded > info_end - info || sh39_platform_rva(bytes, image, info, encoded) == bytes.length { return false; }
        if index == 0 && start != sh39_platform_number(bytes, image.optional_offset + 16, 4) { return false; }
        previous_end = end; index = index + 1;
    }
    return true;
}
