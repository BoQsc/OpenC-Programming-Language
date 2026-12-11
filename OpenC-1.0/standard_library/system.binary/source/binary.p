import system.file;
import system.memory;
import system.text;

export struct Header {
    u32 format;
    u16 machine;
    usize sections;
    u32 timestamp;
    u16 characteristics;
    u32 entry_rva;
    u64 image_base;
    usize section_table;
    usize header_bytes;
    u32 export_rva;
    u32 export_bytes;
    u32 import_rva;
    u32 import_bytes;
    usize import_libraries;
    usize exports;
}

export struct Section {
    text name;
    u32 virtual_address;
    u32 virtual_bytes;
    usize file_offset;
    usize file_bytes;
    u32 characteristics;
}

export struct Import {
    text library;
    text name;
    bool by_ordinal;
    u16 ordinal;
}

export struct Export {
    text name;
    u32 ordinal;
    u32 address;
    bool present;
    text forwarder;
}

export resource Image {
    own ptr byte data;
    usize length;
    Header header;
}

external(c, "oc_memory_allocate") own ptr byte binary_allocate(usize count, usize alignment);
external(c, "oc_memory_release") void binary_release(own ptr byte data);
external(c, "oc_memory_copy") void binary_copy(ptr byte destination, ptr const byte source, usize count);
external(c, "ReadFile") unsafe i32 binary_read(ptr byte handle, ptr byte buffer, u32 count, ptr u32 received, ptr byte overlapped);

bool fits(usize length, usize offset, usize count) { return offset <= length && count <= length - offset; }

unsafe u64 number(ptr const byte data, usize offset, usize count, bool big) {
    u64 value = 0; usize index = 0;
    while index < count {
        usize position = count - index - 1; if big { position = index; }
        value = (value << 8) | cast(u64, cast(u8, *(data + offset + position))); index = index + 1;
    }
    return value;
}

export status read_u8(ref const memory.Bytes bytes, usize offset, out u8 result) {
    if !fits(bytes.length, offset, 1) { return status{code = 2}; }
    unsafe { result = cast(u8, number(bytes.data, offset, 1, false)); } return status{code = 0};
}
export status read_u16(ref const memory.Bytes bytes, usize offset, bool big_endian, out u16 result) {
    if !fits(bytes.length, offset, 2) { return status{code = 2}; }
    unsafe { result = cast(u16, number(bytes.data, offset, 2, big_endian)); } return status{code = 0};
}
export status read_u32(ref const memory.Bytes bytes, usize offset, bool big_endian, out u32 result) {
    if !fits(bytes.length, offset, 4) { return status{code = 2}; }
    unsafe { result = cast(u32, number(bytes.data, offset, 4, big_endian)); } return status{code = 0};
}
export status read_u64(ref const memory.Bytes bytes, usize offset, bool big_endian, out u64 result) {
    if !fits(bytes.length, offset, 8) { return status{code = 2}; }
    unsafe { result = number(bytes.data, offset, 8, big_endian); } return status{code = 0};
}

export status copy(ref const memory.Bytes bytes, usize offset, usize count, out memory.Bytes result) {
    if count > 16777216 || !fits(bytes.length, offset, count) { return status{code = 2}; }
    memory.Bytes copied; status allocated = memory.allocate(count, out copied); if !allocated.ok { return allocated; }
    binary_copy(copied.data, bytes.data + offset, count);
    result = copied; return status{code = 0};
}

unsafe status map_rva(ptr const byte data, usize length, ref const Header header, u32 address, usize count, out usize result) {
    usize requested = cast(usize, address);
    if requested < header.header_bytes && fits(header.header_bytes, requested, count) && fits(length, requested, count) {
        result = requested; return status{code = 0};
    }
    usize index = 0;
    while index < header.sections {
        usize row = header.section_table + index * 40;
        usize start = cast(usize, number(data, row + 12, 4, false));
        usize size = cast(usize, number(data, row + 16, 4, false));
        usize offset = cast(usize, number(data, row + 20, 4, false));
        if requested >= start && fits(size, requested - start, count) && fits(length, offset + requested - start, count) {
            result = offset + requested - start; return status{code = 0};
        }
        index = index + 1;
    }
    return status{code = 3};
}

unsafe status string_length(ptr const byte data, usize length, ref const Header header, u32 address, out usize result) {
    if address == 0 { return status{code = 3}; }
    usize count = 0;
    while count < 4096 {
        if cast(u64, address) + cast(u64, count) > 4294967295 { return status{code = 3}; }
        usize offset; status mapped = map_rva(data, length, header, address + cast(u32, count), 1, out offset);
        if !mapped.ok { return mapped; }
        u8 value = cast(u8, *(data + offset));
        if value == 0 { result = count; return status{code = 0}; }
        if value < 32 || value > 126 { return status{code = 3}; }
        count = count + 1;
    }
    return status{code = 2};
}

unsafe status rva_text(ptr const byte data, usize length, ref const Header header, u32 address, out text result) {
    usize count; status sized = string_length(data, length, header, address, out count); if !sized.ok { return sized; }
    memory.Bytes bytes; status allocated = memory.allocate(count, out bytes); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(bytes);
    usize index = 0;
    while index < count {
        usize offset; status mapped = map_rva(data, length, header, address + cast(u32, index), 1, out offset);
        if !mapped.ok { return mapped; }
        *(bytes.data + index) = *(data + offset); index = index + 1;
    }
    return text.decode_utf8(bytes, out result);
}

unsafe status import_row(ptr const byte data, usize length, ref const Header header, usize index, out usize result) {
    if header.import_rva == 0 || index >= 1024 || index >= cast(usize, header.import_bytes) / 20 { return status{code = 1}; }
    u64 address = cast(u64, header.import_rva) + cast(u64, index) * 20;
    if address > 4294967295 { return status{code = 3}; }
    return map_rva(data, length, header, cast(u32, address), 20, out result);
}

unsafe status validate_imports(ptr const byte data, usize length, ref Header header) {
    if header.import_rva == 0 && header.import_bytes == 0 { header.import_libraries = 0; return status{code = 0}; }
    if header.import_rva == 0 || header.import_bytes < 20 { return status{code = 3}; }
    usize directory; status directory_mapped = map_rva(data, length, header, header.import_rva, cast(usize, header.import_bytes), out directory); if !directory_mapped.ok { return directory_mapped; }
    usize index = 0; usize total = 0;
    while index < 1024 {
        usize row; status located = import_row(data, length, header, index, out row); if !located.ok { return status{code = 3}; }
        u32 lookup = cast(u32, number(data, row, 4, false));
        u32 name = cast(u32, number(data, row + 12, 4, false));
        u32 address_table = cast(u32, number(data, row + 16, 4, false));
        if lookup == 0 && name == 0 && address_table == 0 && number(data, row + 4, 8, false) == 0 {
            header.import_libraries = index; return status{code = 0};
        }
        if name == 0 || address_table == 0 { return status{code = 3}; }
        usize name_length; status named = string_length(data, length, header, name, out name_length); if !named.ok { return named; }
        if name_length == 0 { return status{code = 3}; }
        if lookup == 0 { lookup = address_table; }
        usize symbol = 0;
        while true {
            if symbol >= 4096 || cast(u64, lookup) + cast(u64, symbol) * 8 > 4294967295 || cast(u64, address_table) + cast(u64, symbol) * 8 > 4294967295 { return status{code = 2}; }
            usize slot; status found = map_rva(data, length, header, lookup + cast(u32, symbol * 8), 8, out slot); if !found.ok { return found; }
            usize address_slot; status address_found = map_rva(data, length, header, address_table + cast(u32, symbol * 8), 8, out address_slot); if !address_found.ok { return address_found; }
            u64 entry = number(data, slot, 8, false); if entry == 0 { break; }
            total = total + 1; if total > 4096 { return status{code = 2}; }
            if (entry & 9223372036854775808) != 0 { if (entry & 9223372036854710272) != 0 { return status{code = 3}; } }
            else {
                if entry == 0 || entry > 4294967293 { return status{code = 3}; }
                usize hint; status hinted = map_rva(data, length, header, cast(u32, entry), 2, out hint); if !hinted.ok { return hinted; }
                usize symbol_length; status symbol_named = string_length(data, length, header, cast(u32, entry) + 2, out symbol_length); if !symbol_named.ok { return symbol_named; }
                if symbol_length == 0 { return status{code = 3}; }
            }
            symbol = symbol + 1;
        }
        index = index + 1;
    }
    return status{code = 2};
}

unsafe status validate_exports(ptr const byte data, usize length, ref Header header) {
    if header.export_rva == 0 && header.export_bytes == 0 { header.exports = 0; return status{code = 0}; }
    if header.export_rva == 0 || header.export_bytes < 40 || cast(u64, header.export_rva) + cast(u64, header.export_bytes) > 4294967296 { return status{code = 3}; }
    usize row; status mapped = map_rva(data, length, header, header.export_rva, cast(usize, header.export_bytes), out row); if !mapped.ok { return mapped; }
    usize library_length; status library_named = string_length(data, length, header, cast(u32, number(data, row + 12, 4, false)), out library_length); if !library_named.ok { return library_named; }
    usize count = cast(usize, number(data, row + 20, 4, false));
    usize names = cast(usize, number(data, row + 24, 4, false));
    if count > 4096 || names > 4096 { return status{code = 2}; }
    if count == 0 && names != 0 { return status{code = 3}; }
    u64 base = number(data, row + 16, 4, false); if base + cast(u64, count) > 4294967296 { return status{code = 3}; }
    u32 functions_rva = cast(u32, number(data, row + 28, 4, false));
    u32 names_rva = cast(u32, number(data, row + 32, 4, false));
    u32 ordinals_rva = cast(u32, number(data, row + 36, 4, false));
    usize functions = 0; usize strings = 0; usize ordinals = 0;
    if count > 0 { usize located_functions; status located = map_rva(data, length, header, functions_rva, count * 4, out located_functions); if !located.ok { return located; } functions = located_functions; }
    if names > 0 {
        usize located_strings; status strings_found = map_rva(data, length, header, names_rva, names * 4, out located_strings); if !strings_found.ok { return strings_found; } strings = located_strings;
        usize located_ordinals; status ordinals_found = map_rva(data, length, header, ordinals_rva, names * 2, out located_ordinals); if !ordinals_found.ok { return ordinals_found; } ordinals = located_ordinals;
    }
    usize index = 0;
    while index < count {
        u32 address = cast(u32, number(data, functions + index * 4, 4, false));
        if address != 0 {
            if address >= header.export_rva && cast(u64, address) < cast(u64, header.export_rva) + cast(u64, header.export_bytes) {
                usize forward_length; status forward = string_length(data, length, header, address, out forward_length); if !forward.ok { return forward; }
                if forward_length == 0 || cast(u64, address) + cast(u64, forward_length) + 1 > cast(u64, header.export_rva) + cast(u64, header.export_bytes) { return status{code = 3}; }
            }
        }
        index = index + 1;
    }
    index = 0;
    while index < names {
        if number(data, ordinals + index * 2, 2, false) >= cast(u64, count) { return status{code = 3}; }
        usize name_length; status named = string_length(data, length, header, cast(u32, number(data, strings + index * 4, 4, false)), out name_length); if !named.ok { return named; }
        if name_length == 0 { return status{code = 3}; }
        index = index + 1;
    }
    header.exports = count; return status{code = 0};
}

unsafe status parse(ptr const byte data, usize length, out Header result) {
    if length > 16777216 { return status{code = 2}; }
    if length < 20 { return status{code = 3}; }
    usize offset = 0; bool image = false;
    if number(data, 0, 2, false) == 23117 {
        if length < 64 { return status{code = 3}; }
        usize signature = cast(usize, number(data, 60, 4, false));
        if signature < 64 || !fits(length, signature, 24) { return status{code = 3}; }
        if number(data, signature, 4, false) != 17744 { return status{code = 3}; }
        offset = signature + 4; image = true;
    }
    if number(data, offset, 2, false) != 34404 { return status{code = 4}; }
    usize sections = cast(usize, number(data, offset + 2, 2, false));
    usize optional_bytes = cast(usize, number(data, offset + 16, 2, false));
    if sections == 0 || sections > 96 { return status{code = 2}; }
    usize table = offset + 20 + optional_bytes;
    if !fits(length, table, sections * 40) { return status{code = 3}; }
    Header header = Header{format = 3, machine = 34404, sections = sections,
        timestamp = cast(u32, number(data, offset + 4, 4, false)), characteristics = cast(u16, number(data, offset + 18, 2, false)),
        entry_rva = 0, image_base = 0, section_table = table, header_bytes = 0, export_rva = 0, export_bytes = 0,
        import_rva = 0, import_bytes = 0, import_libraries = 0, exports = 0};
    if image {
        if optional_bytes < 112 { return status{code = 3}; }
        usize start = offset + 20;
        if number(data, start, 2, false) != 523 { return status{code = 4}; }
        usize directories = cast(usize, number(data, start + 108, 4, false));
        if directories > 16 || optional_bytes < 112 + directories * 8 { return status{code = 3}; }
        header.format = 2; header.entry_rva = cast(u32, number(data, start + 16, 4, false));
        header.image_base = number(data, start + 24, 8, false); header.header_bytes = cast(usize, number(data, start + 60, 4, false));
        if header.header_bytes < table + sections * 40 || header.header_bytes > length { return status{code = 3}; }
        if directories > 0 { header.export_rva = cast(u32, number(data, start + 112, 4, false)); header.export_bytes = cast(u32, number(data, start + 116, 4, false)); }
        if directories > 1 { header.import_rva = cast(u32, number(data, start + 120, 4, false)); header.import_bytes = cast(u32, number(data, start + 124, 4, false)); }
    } else { if optional_bytes != 0 { return status{code = 4}; } }
    usize symbols = cast(usize, number(data, offset + 8, 4, false)); usize symbol_count = cast(usize, number(data, offset + 12, 4, false));
    if symbols != 0 || symbol_count != 0 {
        if symbols == 0 || symbol_count > 65536 || !fits(length, symbols, symbol_count * 18 + 4) { return status{code = 3}; }
        usize strings = symbols + symbol_count * 18; usize string_bytes = cast(usize, number(data, strings, 4, false));
        if string_bytes < 4 || !fits(length, strings, string_bytes) { return status{code = 3}; }
    }
    usize index = 0;
    while index < sections {
        usize row = table + index * 40;
        usize name_index = 0;
        while name_index < 8 {
            u8 character = cast(u8, *(data + row + name_index)); if character == 0 { break; }
            if character < 32 || character > 126 { return status{code = 3}; }
            name_index = name_index + 1;
        }
        usize count = cast(usize, number(data, row + 16, 4, false)); usize raw = cast(usize, number(data, row + 20, 4, false));
        if count > 0 && (!fits(length, raw, count) || raw < table + sections * 40 || (image && raw < header.header_bytes)) { return status{code = 3}; }
        usize relocations = cast(usize, number(data, row + 32, 2, false)); usize lines = cast(usize, number(data, row + 34, 2, false));
        if relocations > 0 && !fits(length, cast(usize, number(data, row + 24, 4, false)), relocations * 10) { return status{code = 3}; }
        if lines > 0 && !fits(length, cast(usize, number(data, row + 28, 4, false)), lines * 6) { return status{code = 3}; }
        usize address = cast(usize, number(data, row + 12, 4, false)); usize span = cast(usize, number(data, row + 8, 4, false)); if count > span { span = count; }
        if cast(u64, address) + cast(u64, span) > 4294967296 || (image && span > 0 && address < header.header_bytes) { return status{code = 3}; }
        usize previous = 0;
        while previous < index {
            usize other = table + previous * 40;
            usize other_raw = cast(usize, number(data, other + 20, 4, false)); usize other_count = cast(usize, number(data, other + 16, 4, false));
            if count > 0 && other_count > 0 && raw < other_raw + other_count && other_raw < raw + count { return status{code = 3}; }
            if image {
                usize other_address = cast(usize, number(data, other + 12, 4, false)); usize other_span = cast(usize, number(data, other + 8, 4, false)); if other_count > other_span { other_span = other_count; }
                if span > 0 && other_span > 0 && address < other_address + other_span && other_address < address + span { return status{code = 3}; }
            }
            previous = previous + 1;
        }
        index = index + 1;
    }
    if image {
        status imports = validate_imports(data, length, header); if !imports.ok { return imports; }
        status exports = validate_exports(data, length, header); if !exports.ok { return exports; }
    }
    result = header; return status{code = 0};
}

export status inspect(ref const memory.Bytes bytes, out Image result) {
    unsafe {
    Header header; status parsed = parse(bytes.data, bytes.length, out header); if !parsed.ok { return parsed; }
    ptr byte data = binary_allocate(bytes.length, 1); if data == null { return status{code = 5}; }
    binary_copy(data, bytes.data, bytes.length);
    result = Image{own data = data, length = bytes.length, header = header}; return status{code = 0};
    }
}

status consume_bytes(own memory.Bytes bytes, out Image result) {
    unsafe {
        Header header; status parsed = parse(bytes.data, bytes.length, out header);
        if !parsed.ok { memory.bytes_destroy(bytes); return parsed; }
        usize length = bytes.length;
        result = Image{own data = bytes.data, length = length, header = header}; return status{code = 0};
    }
}

export status load(text path, out Image result) {
    file.DirectoryEntry entry; status observed = file.info(path, out entry); if !observed.ok { return observed; }
    if entry.is_directory || entry.is_symlink || entry.size > 16777216 { return status{code = 2}; }
    file.File source; status opened = file.open_read(path, out source); if !opened.ok { return opened; }
    scope file.close(source);
    memory.Bytes probe; status probe_allocated = memory.allocate(1, out probe); if !probe_allocated.ok { return probe_allocated; }
    scope memory.bytes_destroy(probe);
    memory.Bytes bytes; status allocated = memory.allocate(cast(usize, entry.size), out bytes); if !allocated.ok { return allocated; }
    usize used = 0;
    unsafe {
        while used < bytes.length {
            usize count = bytes.length - used; if count > 1048576 { count = 1048576; }
            u32 received = 0; i32 read = binary_read(source.handle, bytes.data + used, cast(u32, count), &received, null);
            if read == 0 || cast(usize, received) > count { memory.bytes_destroy(bytes); return status{code = 6}; }
            if received == 0 { break; }
            used = used + cast(usize, received);
        }
    }
    u32 extra = 0; i32 probed;
    unsafe { probed = binary_read(source.handle, probe.data, 1, &extra, null); }
    if probed == 0 { memory.bytes_destroy(bytes); return status{code = 6}; }
    if extra != 0 { memory.bytes_destroy(bytes); return status{code = 2}; }
    bytes.length = used;
    return consume_bytes(bytes, out result);
}

export void close(own Image image) { binary_release(image.data); }
export Header header(ref const Image image) { return image.header; }

export status rva_offset(ref const Image image, u32 address, usize count, out usize offset) {
    if image.header.format != 2 { return status{code = 4}; }
    unsafe { return map_rva(image.data, image.length, image.header, address, count, out offset); }
}

export status section(ref const Image image, usize index, out Section result) {
    if index >= image.header.sections { return status{code = 1}; }
    usize row = image.header.section_table + index * 40; usize count = 0;
    unsafe { while count < 8 && *(image.data + row + count) != cast(byte, 0) { count = count + 1; } }
    memory.Bytes bytes; status allocated = memory.allocate(count, out bytes); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(bytes);
    unsafe { usize cursor = 0; while cursor < count { u8 value = cast(u8, *(image.data + row + cursor)); if value < 32 || value > 126 { return status{code = 3}; } *(bytes.data + cursor) = cast(byte, value); cursor = cursor + 1; } }
    text name; status decoded = text.decode_utf8(bytes, out name); if !decoded.ok { return decoded; }
    unsafe {
        result = Section{name = name, virtual_address = cast(u32, number(image.data, row + 12, 4, false)), virtual_bytes = cast(u32, number(image.data, row + 8, 4, false)),
            file_offset = cast(usize, number(image.data, row + 20, 4, false)), file_bytes = cast(usize, number(image.data, row + 16, 4, false)), characteristics = cast(u32, number(image.data, row + 36, 4, false))};
    }
    return status{code = 0};
}

export status import_library(ref const Image image, usize index, out text result) {
    if index >= image.header.import_libraries { return status{code = 1}; }
    unsafe {
        usize row; status found = import_row(image.data, image.length, image.header, index, out row); if !found.ok { return found; }
        return rva_text(image.data, image.length, image.header, cast(u32, number(image.data, row + 12, 4, false)), out result);
    }
}

export status import_symbol(ref const Image image, usize library_index, usize index, out Import result) {
    if library_index >= image.header.import_libraries { return status{code = 1}; }
    if index >= 4096 { return status{code = 2}; }
    unsafe {
        usize row; status located = import_row(image.data, image.length, image.header, library_index, out row); if !located.ok { return located; }
        u32 lookup = cast(u32, number(image.data, row, 4, false)); if lookup == 0 { lookup = cast(u32, number(image.data, row + 16, 4, false)); }
        usize cursor = 0; u64 entry = 0;
        while cursor <= index {
            if cast(u64, lookup) + cast(u64, cursor) * 8 > 4294967295 { return status{code = 3}; }
            usize slot; status mapped = map_rva(image.data, image.length, image.header, lookup + cast(u32, cursor * 8), 8, out slot); if !mapped.ok { return mapped; }
            entry = number(image.data, slot, 8, false); if entry == 0 { return status{code = 1}; } cursor = cursor + 1;
        }
        text library; status library_named = import_library(image, library_index, out library); if !library_named.ok { return library_named; }
        bool by_ordinal = (entry & 9223372036854775808) != 0; text name = ""; u16 ordinal = 0;
        if by_ordinal { ordinal = cast(u16, entry & 65535); }
        else { text named; status decoded = rva_text(image.data, image.length, image.header, cast(u32, entry) + 2, out named); if !decoded.ok { return decoded; } name = named; }
        result = Import{library = library, name = name, by_ordinal = by_ordinal, ordinal = ordinal};
        return status{code = 0};
    }
}

export status export_symbol(ref const Image image, usize index, out Export result) {
    if index >= image.header.exports { return status{code = 1}; }
    unsafe {
        usize row; status found = map_rva(image.data, image.length, image.header, image.header.export_rva, 40, out row); if !found.ok { return found; }
        usize count = image.header.exports; usize names = cast(usize, number(image.data, row + 24, 4, false));
        usize functions; status functions_found = map_rva(image.data, image.length, image.header, cast(u32, number(image.data, row + 28, 4, false)), count * 4, out functions); if !functions_found.ok { return functions_found; }
        u32 address = cast(u32, number(image.data, functions + index * 4, 4, false));
        text name = ""; text forwarder = "";
        if names > 0 {
            usize strings; status strings_found = map_rva(image.data, image.length, image.header, cast(u32, number(image.data, row + 32, 4, false)), names * 4, out strings); if !strings_found.ok { return strings_found; }
            usize ordinals; status ordinals_found = map_rva(image.data, image.length, image.header, cast(u32, number(image.data, row + 36, 4, false)), names * 2, out ordinals); if !ordinals_found.ok { return ordinals_found; }
            usize cursor = 0;
            while cursor < names {
                if number(image.data, ordinals + cursor * 2, 2, false) == cast(u64, index) {
                    text named; status decoded = rva_text(image.data, image.length, image.header, cast(u32, number(image.data, strings + cursor * 4, 4, false)), out named); if !decoded.ok { return decoded; } name = named; break;
                }
                cursor = cursor + 1;
            }
        }
        if address >= image.header.export_rva && cast(u64, address) < cast(u64, image.header.export_rva) + cast(u64, image.header.export_bytes) {
            text forwarded; status decoded = rva_text(image.data, image.length, image.header, address, out forwarded); if !decoded.ok { return decoded; } forwarder = forwarded;
        }
        result = Export{name = name, ordinal = cast(u32, number(image.data, row + 16, 4, false)) + cast(u32, index), address = address, present = address != 0, forwarder = forwarder};
        return status{code = 0};
    }
}
