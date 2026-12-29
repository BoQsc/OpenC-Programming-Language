import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
bool span_equals_ascii(text source, usize start, usize length, text expected) {
    return length == text.byte_length(expected) &&
        starts_with_ascii(source, start, expected);
}

unsafe ptr byte sh28_platform_pointer(usize value) { return null; }

unsafe bool module_cache_compiler_file_hash(text path, ref DBuffer output) {
    ptr byte digest = memory.alloc(32);
    scope memory.free(digest);
    if digest == null { return false; }
    if cli_cache_file_sha256_runtime(path, 33554432, digest) {
        usize index = 0;
        while index < 32 {
            u8 value = cast(u8, *(digest + index));
            d_put(output, project_hex_digit(value / 16));
            d_put(output, project_hex_digit(value % 16));
            index = index + 1;
        }
    } else {
        ptr byte data;
        usize length;
        status loaded = cli_coff_read_bounded_object(path, 33554432, out data, out length);
        if !loaded.ok { return false; }
        module_cache_compiler_hash(data, length, output);
        memory.free(data);
    }
    return output.ok && output.length == 64;
}

unsafe void module_cache_digest(ptr byte data, usize length, ref DBuffer output) {
    if length >= 4096 { module_cache_compiler_hash(data, length, output); }
    else { winmd_sha256_hex(data, length, output); }
}

// The platform acceleration is optional. The exact OpenC implementation is
// the fallback and remains the oracle for all source and object digests.
unsafe void module_cache_compiler_hash(ptr byte data, usize length, ref DBuffer output) {
    ptr byte digest = memory.alloc(32);
    scope memory.free(digest);
    if cli_cache_sha256_runtime(data, length, digest) {
        usize index = 0;
        while index < 32 {
            u8 value = cast(u8, *(digest + index));
            d_put(output, project_hex_digit(value / 16));
            d_put(output, project_hex_digit(value % 16));
            index = index + 1;
        }
    } else { winmd_sha256_hex(data, length, output); }
}

unsafe bool cli_cache_sha256_runtime(ptr byte data, usize length, ptr byte digest) {
    return false;
}

unsafe bool cli_cache_file_sha256_runtime(text path, usize limit, ptr byte digest) {
    return false;
}

// Compiler-private native runtime hook. Older bootstrap compilers emit this
// fail-closed body; the next native generation owns the bounded reader.
unsafe status cli_coff_read_bounded_object(
    text object_path,
    usize max_bytes,
    out ptr byte data,
    out usize length
) {
    return status{ code = 1 };
}

bool sh39_platform_word_byte(u8 value) { return (value >= 48 && value <= 57) || (value >= 65 && value <= 90) || (value >= 97 && value <= 122) || value == 95; }

usize native_parse_usize(text value) {
    usize result = 0;
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, cursor);
        if octet < 48 || octet > 57 { return 0; }
        result = result * 10 + cast(usize, octet - 48);
        cursor = cursor + 1;
    }
    return result;
}

unsafe text sh39_library_next(text array, ref JsonState state) {
    project_json_skip_space(array, state);
    if state.cursor == 0 { if !project_json_take(array, state, 91) { return ""; } }
    else if byte_at_or_zero(array, state.cursor) == 44 { state.cursor = state.cursor + 1; }
    project_json_skip_space(array, state); if byte_at_or_zero(array, state.cursor) == 93 { state.cursor = state.cursor + 1; return ""; }
    usize start = state.cursor; if !sh39_json_value(array, state, 1) { state.failed = true; return ""; }
    text value = sh39_library_slice(array, start, state.cursor - start); project_json_skip_space(array, state);
    if byte_at_or_zero(array, state.cursor) != 44 && byte_at_or_zero(array, state.cursor) != 93 { state.failed = true; return ""; } return value;
}

unsafe text sh39_library_decode(text raw) {
    usize length = text.byte_length(raw); if length < 2 || byte_at_or_zero(raw, 0) != 34 || byte_at_or_zero(raw, length - 1) != 34 { return ""; }
    DBuffer decoded = d_buffer_create(length + 1); usize cursor = 1; usize end = length - 1;
    while decoded.ok && cursor < end {
        u8 value = byte_at_or_zero(raw, cursor); cursor = cursor + 1;
        if value != 92 { if value < 32 || value == 34 { decoded.ok = false; break; } d_put_byte(decoded, value); continue; }
        if cursor == end { decoded.ok = false; break; } u8 escaped = byte_at_or_zero(raw, cursor); cursor = cursor + 1;
        if escaped == 34 || escaped == 92 || escaped == 47 { d_put_byte(decoded, escaped); }
        else if escaped == 98 { d_put_byte(decoded, 8); } else if escaped == 102 { d_put_byte(decoded, 12); }
        else if escaped == 110 { d_put_byte(decoded, 10); } else if escaped == 114 { d_put_byte(decoded, 13); } else if escaped == 116 { d_put_byte(decoded, 9); }
        else if escaped == 117 {
            if end - cursor < 4 { decoded.ok = false; break; } usize scalar = 0; usize count = 0;
            while count < 4 { usize digit = sh39_library_digit(byte_at_or_zero(raw, cursor)); if digit > 15 { decoded.ok = false; break; } scalar = scalar * 16 + digit; cursor = cursor + 1; count = count + 1; }
            if !decoded.ok { break; }
            if scalar >= 55296 && scalar <= 56319 {
                if end - cursor < 6 || byte_at_or_zero(raw, cursor) != 92 || byte_at_or_zero(raw, cursor + 1) != 117 { decoded.ok = false; break; }
                cursor = cursor + 2; usize low = 0; count = 0;
                while count < 4 { usize digit = sh39_library_digit(byte_at_or_zero(raw, cursor)); if digit > 15 { decoded.ok = false; break; } low = low * 16 + digit; cursor = cursor + 1; count = count + 1; }
                if !decoded.ok || low < 56320 || low > 57343 { decoded.ok = false; break; } scalar = 65536 + (scalar - 55296) * 1024 + low - 56320;
            } else if scalar >= 56320 && scalar <= 57343 { decoded.ok = false; break; }
            sh28_platform_put_scalar(decoded, scalar);
        } else { decoded.ok = false; }
    }
    if !decoded.ok { d_buffer_destroy(decoded); return ""; } return d_buffer_text(decoded);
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

unsafe void sh28_platform_put_scalar(ref DBuffer buffer, usize scalar) {
    if scalar < 128 { d_put_byte(buffer, cast(u8, scalar)); }
    else if scalar < 2048 {
        d_put_byte(buffer, cast(u8, (scalar >> 6) | cast(usize, 192)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    } else if scalar < 65536 {
        d_put_byte(buffer, cast(u8, (scalar >> 12) | cast(usize, 224)));
        d_put_byte(buffer, cast(u8, ((scalar >> 6) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    } else {
        d_put_byte(buffer, cast(u8, (scalar >> 18) | cast(usize, 240)));
        d_put_byte(buffer, cast(u8, ((scalar >> 12) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, ((scalar >> 6) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    }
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

unsafe usize sh39_platform_directory(ref DBuffer bytes, ref Sh39PlatformPe image, usize index, bool size) {
    if !image.valid || index >= 16 { return 0; } usize offset = image.optional_offset + 112 + index * 8; if size { offset = offset + 4; }
    return sh39_platform_number(bytes, offset, 4);
}

unsafe bool sh39_json_valid(text source) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !sh39_json_value(source, state, 0) { return false; }
    project_json_skip_space(source, state);
    return !state.failed && state.cursor == text.byte_length(source);
}

unsafe bool sh39_platform_json_equal(text left, text right, usize depth) {
    if depth > 16 || left == "" || right == "" { return false; }
    u8 kind = byte_at_or_zero(left, 0); if kind != byte_at_or_zero(right, 0) { return false; }
    if kind == 34 { return sh39_library_decode(left) == sh39_library_decode(right); }
    if kind == 91 {
        JsonState first = JsonState{cursor = 0, failed = false}; JsonState second = JsonState{cursor = 0, failed = false};
        while !first.failed && !second.failed {
            text one = sh39_library_next(left, first); text two = sh39_library_next(right, second);
            if one == "" || two == "" { return one == "" && two == "" && !first.failed && !second.failed; }
            if !sh39_platform_json_equal(one, two, depth + 1) { return false; }
        }
        return false;
    }
    if kind != 123 { return left == right; }
    usize[2] counts = {0, 0}; text[2] objects = {left, right}; usize side = 0;
    while side < 2 {
        JsonState state = JsonState{cursor = 0, failed = false}; text object = objects[side]; if !project_json_take(object, state, 123) { return false; }
        while !state.failed {
            project_json_skip_space(object, state); if byte_at_or_zero(object, state.cursor) == 125 { break; }
            TextSpan key = project_json_string(object, state); text name = sh39_library_slice(object, key.start, key.length);
            if !project_json_take(object, state, 58) { return false; } project_json_skip_space(object, state); usize start = state.cursor;
            if !sh39_json_value(object, state, 1) { return false; }
            if side == 0 && !sh39_platform_json_equal(sh39_library_slice(object, start, state.cursor - start), sh39_library_raw(right, name), depth + 1) { return false; }
            counts[side] = counts[side] + 1; project_json_skip_space(object, state); if byte_at_or_zero(object, state.cursor) == 125 { break; }
            if !project_json_take(object, state, 44) { return false; }
        }
        if !project_json_take(object, state, 125) || state.failed { return false; } side = side + 1;
    }
    return counts[0] == counts[1];
}

unsafe text sh39_library_field(text source, text name) {
    return sh39_library_decode(sh39_library_raw(source, name));
}

unsafe bool sh39_platform_project_bind(text root, text relative, ref DBuffer bindings) {
    text filename = sh39_library_join(root, relative); usize slash = text.byte_length(filename);
    while slash != 0 && byte_at_or_zero(filename, slash - 1) != 47 && byte_at_or_zero(filename, slash - 1) != 92 { slash = slash - 1; }
    text base = sh39_library_slice(filename, 0, slash); DBuffer project = sh39_library_read(filename, 262144);
    bool okay = project.ok && sh39_platform_bind(root, relative, bindings); text modules = sh39_library_raw(d_buffer_text(project), "modules");
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    if !project_json_take(modules, state, 123) { d_buffer_destroy(project); return false; }
    while !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        project_json_string(modules, state); if !project_json_take(modules, state, 58) { break; }
        project_json_skip_space(modules, state); usize start = state.cursor; if !sh39_json_value(modules, state, 1) { break; }
        text paths = sh39_library_slice(modules, start, state.cursor - start); JsonState items = JsonState{cursor = 0, failed = false};
        while !items.failed {
            text item = sh39_library_next(paths, items); if item == "" { break; }
            okay = sh39_library_hash_input(sh39_library_join(base, sh39_library_decode(item)), 33554432, bindings) && okay; count = count + 1;
        }
        if items.failed { okay = false; }
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        if !project_json_take(modules, state, 44) { break; }
    }
    if !project_json_take(modules, state, 125) { okay = false; } d_buffer_destroy(project); return okay && !state.failed && count != 0;
}

unsafe text sh39_platform_cstring(ref DBuffer bytes, ref Sh39PlatformPe image, usize rva) {
    usize length = 0; usize first = sh39_platform_rva(bytes, image, rva, 1); if first == bytes.length { return ""; }
    while length < 4096 {
        usize at = sh39_platform_rva(bytes, image, rva + length, 1); if at != first + length || at == bytes.length { return ""; }
        if *(bytes.data + at) == cast(byte, 0) { return text.from_utf8(bytes.data + first, length); } length = length + 1;
    }
    return "";
}

unsafe void sh28_platform_release_text(text value) {
    ptr byte representation = reinterpret(ptr byte, &value);
    usize address = read_usize(representation, 0);
    if address != 0 { memory.free(sh28_platform_pointer(address)); }
}

unsafe bool sh39_library_put_file(text filename, text value) {
    DBuffer data = d_buffer_create(text.byte_length(value) + 1); d_put(data, value); bool okay = sh39_library_write(filename, data); d_buffer_destroy(data); return okay;
}

unsafe bool sh39_library_hash(text filename, text wanted) {
    DBuffer digest = d_buffer_create(65); bool hashed = cli_workflow_sha256(filename, digest);
    bool same = hashed && digest.ok && digest.length == 64 && d_buffer_text(digest) == wanted; d_buffer_destroy(digest); return same;
}

