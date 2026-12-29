import system.memory;

external(c, "oc_text_from_owned_bytes") status runtime_decode_utf8(ref const memory.Bytes bytes, out text value);
external(c, "oc_text_to_utf8") status runtime_encode_utf8(text value, out memory.Bytes bytes);
external(c, "oc_text_scalar_length") usize runtime_scalar_length(text value, u32 span_id);
external(c, "oc_text_scalar_at") status runtime_scalar_at(text value, usize index, out u32 scalar);
external(c, "oc_text_byte_length") usize runtime_byte_length(text value);
external(c, "oc_text_byte_at") status runtime_byte_at(text value, usize index, out u8 byte_value);
external(c, "oc_text_copy_utf8_unchecked") unsafe void copy_utf8_unchecked(ptr byte destination, text value);
external(c, "oc_text_copy_utf8_slice_unchecked") unsafe void copy_utf8_slice_unchecked(ptr byte destination, text value, usize start, usize length);
external(c, "oc_text_equal") bool runtime_equal(text left, text right);
external(c, "oc_text_compare") i32 runtime_compare(text left, text right);
external(c, "oc_text_from_utf8_view") unsafe text from_utf8(ptr byte data, usize length);
external(c, "oc_text_trim") text runtime_trim(text value);
external(c, "oc_text_concat") text runtime_concat(text left, text right);
external(c, "oc_text_slice") status runtime_slice(text value, usize start, usize end, out text result);
external(c, "MultiByteToWideChar") unsafe i32 encode_wide(u32 page, u32 flags, ptr const byte source, i32 count, ptr byte output, i32 capacity);
external(c, "WideCharToMultiByte") unsafe i32 decode_wide(u32 page, u32 flags, ptr const byte source, i32 count, ptr byte output, i32 capacity, ptr byte fallback, ptr byte used_fallback);

export status encode_utf16(text value, bool terminated, out memory.Bytes result) {
    if byte_length(value) > 16777216 { return status{code = 2}; }
    memory.Bytes input; status encoded = encode_utf8(value, out input);
    if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(input);
    i32 units = 0;
    if input.length > 0 { unsafe { units = encode_wide(65001, 8, input.data, cast(i32, input.length), null, 0); } if units <= 0 { return status{code = 3}; } }
    usize size = cast(usize, units) * 2; if terminated { size = size + 2; }
    memory.Bytes wide; status allocated = memory.allocate(size, out wide);
    if !allocated.ok { return allocated; }
    if units > 0 {
        i32 written; unsafe { written = encode_wide(65001, 8, input.data, cast(i32, input.length), wide.data, units); }
        if written != units { memory.bytes_destroy(wide); return status{code = 3}; }
    }
    if terminated { unsafe { *(wide.data + size - 2) = cast(byte, 0); *(wide.data + size - 1) = cast(byte, 0); } }
    result = wide; return status{code = 0};
}

export status decode_utf16(ref const memory.Bytes bytes, bool terminated, out text result) {
    if bytes.length % 2 != 0 || bytes.length > 16777216 { return status{code = 2}; }
    usize size = bytes.length;
    if terminated {
        if size < 2 { return status{code = 2}; }
        unsafe { if *(bytes.data + size - 2) != cast(byte, 0) || *(bytes.data + size - 1) != cast(byte, 0) { return status{code = 2}; } }
        size = size - 2;
    }
    if size == 0 { result = ""; return status{code = 0}; }
    i32 count; unsafe { count = decode_wide(65001, 128, bytes.data, cast(i32, size / 2), null, 0, null, null); }
    if count <= 0 { return status{code = 3}; }
    memory.Bytes utf8; status allocated = memory.allocate(cast(usize, count), out utf8);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(utf8);
    i32 written; unsafe { written = decode_wide(65001, 128, bytes.data, cast(i32, size / 2), utf8.data, count, null, null); }
    if written != count { return status{code = 3}; }
    return decode_utf8(utf8, out result);
}

export text trim(text value) { return runtime_trim(value); }
export text concat(text left, text right) { return runtime_concat(left, right); }
export status slice(text value, usize start, usize end, out text result) { return runtime_slice(value, start, end, out result); }

export status find(text value, text needle, usize start, out usize byte_index) {
    usize length = byte_length(value); usize count = byte_length(needle);
    if start > length { return status{code = 2}; }
    usize cursor = start;
    while count <= length - cursor {
        usize matched = 0;
        while matched < count {
            u8 left; u8 right;
            status left_read = byte_at(value, cursor + matched, out left);
            status right_read = byte_at(needle, matched, out right);
            if !left_read.ok { return status{code = 2}; }
            if !right_read.ok { return status{code = 2}; }
            if left != right { break; }
            matched = matched + 1;
        }
        if matched == count { byte_index = cursor; return status{code = 0}; }
        if cursor == length { break; }
        cursor = cursor + 1;
    }
    return status{code = 1};
}

export status parse_u64(text value, out u64 result) {
    usize length = byte_length(value);
    if length == 0 { return status{code = 1}; }
    u64 parsed = 0; usize cursor = 0;
    u64 maximum = 18446744073709551615;
    while cursor < length {
        u8 character; status read = byte_at(value, cursor, out character);
        if !read.ok { return status{code = 1}; }
        if character < 48 || character > 57 { return status{code = 1}; }
        u64 digit = cast(u64, character - 48);
        if parsed > (maximum - digit) / 10 { return status{code = 2}; }
        parsed = parsed * 10 + digit; cursor = cursor + 1;
    }
    result = parsed; return status{code = 0};
}

export status parse_i64(text value, out i64 result) {
    bool negative = false;
    if byte_length(value) > 0 {
        u8 first; status read = byte_at(value, 0, out first);
        if !read.ok { return status{code = 1}; }
        negative = first == 45;
    }
    text magnitude = value;
    if negative {
        text unsigned_value; status sliced = slice(value, 1, length(value), out unsigned_value);
        if !sliced.ok { return status{code = 1}; }
        magnitude = unsigned_value;
    }
    u64 parsed; status converted = parse_u64(magnitude, out parsed);
    if !converted.ok { return converted; }
    u64 maximum = 9223372036854775807;
    if negative { maximum = maximum + 1; }
    if parsed > maximum { return status{code = 2}; }
    if negative && parsed == 9223372036854775808 { result = -9223372036854775807 - 1; }
    else { i64 signed_value = cast(i64, parsed); if negative { signed_value = -signed_value; } result = signed_value; }
    return status{code = 0};
}

export status format_u64(u64 value, out text result) {
    memory.Bytes buffer; status allocated = memory.allocate(32, out buffer);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer);
    usize count = 0; u64 remaining = value;
    unsafe {
        while true { *(buffer.data + count) = cast(byte, 48 + remaining % 10); count = count + 1; remaining = remaining / 10; if remaining == 0 { break; } }
        usize cursor = 0;
        while cursor < count / 2 { byte saved = *(buffer.data + cursor); *(buffer.data + cursor) = *(buffer.data + count - cursor - 1); *(buffer.data + count - cursor - 1) = saved; cursor = cursor + 1; }
    }
    buffer.length = count; return decode_utf8(buffer, out result);
}

export status format_i64(i64 value, out text result) {
    u64 magnitude = 0;
    if value < 0 { magnitude = cast(u64, -(value + 1)) + 1; } else { magnitude = cast(u64, value); }
    text digits; status formatted = format_u64(magnitude, out digits);
    if !formatted.ok { return formatted; }
    if value < 0 { result = concat("-", digits); } else { result = digits; }
    return status{code = 0};
}

export status format_f64(f64 value, out text result) {
    if value != value { result = "nan"; return status{code = 0}; }
    if value > 1.7976931348623157e308 { result = "inf"; return status{code = 0}; }
    if value < -1.7976931348623157e308 { result = "-inf"; return status{code = 0}; }
    if value == 0.0 { u64 bits = 0; unsafe { bits = reinterpret(u64, value); } if bits >> 63 != 0 { result = "-0.0"; } else { result = "0.0"; } return status{code = 0}; }
    bool negative = value < 0.0; if negative { value = -value; }
    i64 exponent = 0;
    while value >= 10.0 { value = value / 10.0; exponent = exponent + 1; }
    while value < 1.0 { value = value * 10.0; exponent = exponent - 1; }
    memory.Bytes buffer; status allocated = memory.allocate(32, out buffer);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer);
    usize written = 0; usize digit = 0;
    unsafe {
        if negative { *(buffer.data + written) = cast(byte, 45); written = written + 1; }
        while digit < 17 {
            usize whole = 0;
            while value >= 1.0 && whole < 9 { value = value - 1.0; whole = whole + 1; }
            *(buffer.data + written) = cast(byte, whole + 48); written = written + 1;
            value = value * 10.0; digit = digit + 1;
            if value == 0.0 { if digit == 1 { *(buffer.data + written) = cast(byte, 46); *(buffer.data + written + 1) = cast(byte, 48); written = written + 2; } break; }
            if digit == 1 { *(buffer.data + written) = cast(byte, 46); written = written + 1; }
        }
    }
    buffer.length = written;
    text mantissa; status decoded = decode_utf8(buffer, out mantissa);
    if !decoded.ok { return decoded; }
    if exponent == 0 { result = mantissa; return status{code = 0}; }
    text exponent_text; status exponent_formatted = format_i64(exponent, out exponent_text);
    if !exponent_formatted.ok { return exponent_formatted; }
    result = concat(concat(mantissa, "e"), exponent_text); return status{code = 0};
}

export status decode_utf8(ref const memory.Bytes bytes, out text value) {
    return runtime_decode_utf8(bytes, out value);
}

export status encode_utf8(text value, out memory.Bytes bytes) {
    return runtime_encode_utf8(value, out bytes);
}

export usize length(text value) {
    return runtime_scalar_length(value, 0);
}

export status scalar_at(text value, usize index, out u32 scalar) {
    return runtime_scalar_at(value, index, out scalar);
}

export usize byte_length(text value) {
    return runtime_byte_length(value);
}

export status byte_at(text value, usize index, out u8 byte_value) {
    return runtime_byte_at(value, index, out byte_value);
}

export bool equal(text left, text right) {
    return runtime_equal(left, right);
}

export i32 compare(text left, text right) {
    return runtime_compare(left, right);
}

bool matches_bytes(text value, usize offset, text needle) {
    usize count = byte_length(needle);
    if offset > byte_length(value) || count > byte_length(value) - offset { return false; }
    unsafe {
        usize cursor = 0;
        while cursor < count {
            u8 left; u8 right;
            status read_left = byte_at(value, offset + cursor, out left); if !read_left.ok { return false; }
            status read_right = byte_at(needle, cursor, out right); if !read_right.ok { return false; }
            if left != right { return false; }
            cursor = cursor + 1;
        }
    }
    return true;
}

export bool starts_with(text value, text prefix) { return matches_bytes(value, 0, prefix); }

export bool ends_with(text value, text suffix) {
    usize count = byte_length(suffix);
    if count > byte_length(value) { return false; }
    return matches_bytes(value, byte_length(value) - count, suffix);
}

export status slice_bytes(text value, usize start, usize end, out text result) {
    if start > end || end > byte_length(value) || end - start > 1048576 { return status{code = 2}; }
    memory.Bytes buffer; status allocated = memory.allocate(end - start, out buffer);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer);
    unsafe { copy_utf8_slice_unchecked(buffer.data, value, start, end - start); }
    return decode_utf8(buffer, out result);
}

export status strip_prefix(text value, text prefix, out text result) {
    if !starts_with(value, prefix) { return status{code = 1}; }
    return slice_bytes(value, byte_length(prefix), byte_length(value), out result);
}

export status strip_suffix(text value, text suffix, out text result) {
    if !ends_with(value, suffix) { return status{code = 1}; }
    return slice_bytes(value, 0, byte_length(value) - byte_length(suffix), out result);
}

export status replace_all(text value, text needle, text replacement, usize byte_limit, out text result) {
    usize length = byte_length(value); usize count = byte_length(needle); usize added = byte_length(replacement);
    if count == 0 || byte_limit > 1048576 { return status{code = 2}; }
    usize cursor = 0; usize size = 0;
    while cursor < length {
        usize take = 1; usize produce = 1;
        if matches_bytes(value, cursor, needle) { take = count; produce = added; }
        if produce > byte_limit - size { return status{code = 2}; }
        size = size + produce; cursor = cursor + take;
    }
    memory.Bytes buffer; status allocated = memory.allocate(size, out buffer);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer);
    cursor = 0; usize written = 0;
    unsafe {
        while cursor < length {
            if matches_bytes(value, cursor, needle) {
                copy_utf8_slice_unchecked(buffer.data + written, replacement, 0, added);
                cursor = cursor + count; written = written + added;
            } else {
                copy_utf8_slice_unchecked(buffer.data + written, value, cursor, 1);
                cursor = cursor + 1; written = written + 1;
            }
        }
    }
    return decode_utf8(buffer, out result);
}
