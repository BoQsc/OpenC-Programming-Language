import system.memory;
import system.text;
import system.process;

external(c, "oc_path_join") status runtime_join(text left, text right, out memory.Bytes bytes);
external(c, "oc_path_is_absolute") bool runtime_is_absolute(text path);

export status join(text left, text right, out memory.Bytes bytes) {
    return runtime_join(left, right, out bytes);
}

export bool is_absolute(text value) {
    return runtime_is_absolute(value);
}

// Lexical Windows normalization keeps relative paths relative and never reads
// the filesystem. UTF-8 bytes within each component are copied unchanged.
status normalize_bytes(text value, out memory.Bytes result) {
    usize length = text.byte_length(value);
    memory.Bytes output;
    status allocated = memory.allocate(length + 3, out output);
    if !allocated.ok { return allocated; }
    usize input = 0; usize written = 0; usize prefix = 0;
    usize depth = 0; usize protected_depth = 0; bool rooted = false;
    unsafe {
        if length >= 2 && text.byte_at_unchecked(value,1) == cast(byte,58) {
            *output.data = cast(byte,text.byte_at_unchecked(value,0)); *(output.data+1) = cast(byte,58);
            written = 2; input = 2; prefix = 2;
        }
        if input < length && (text.byte_at_unchecked(value,input) == cast(byte,47) || text.byte_at_unchecked(value,input) == cast(byte,92)) {
            rooted = true;
            *(output.data+written) = cast(byte,47); written = written + 1; input = input + 1;
            if prefix == 0 && input < length && (text.byte_at_unchecked(value,input) == cast(byte,47) || text.byte_at_unchecked(value,input) == cast(byte,92)) {
                *(output.data+written) = cast(byte,47); written = written + 1; protected_depth = 2;
            }
            prefix = written;
        }
        while input < length {
            while input < length && (text.byte_at_unchecked(value,input) == cast(byte,47) || text.byte_at_unchecked(value,input) == cast(byte,92)) { input = input + 1; }
            usize start = input;
            while input < length && text.byte_at_unchecked(value,input) != cast(byte,47) && text.byte_at_unchecked(value,input) != cast(byte,92) { input = input + 1; }
            usize count = input - start;
            if count == 0 { continue; }
            bool dot = count == 1 && text.byte_at_unchecked(value,start) == cast(byte,46);
            if dot { continue; }
            bool parent = count == 2 && text.byte_at_unchecked(value,start) == cast(byte,46) && text.byte_at_unchecked(value,start+1) == cast(byte,46);
            if parent {
                if depth > protected_depth {
                    usize previous = written;
                    while previous > prefix && *(output.data+previous-1) != cast(byte,47) { previous = previous - 1; }
                    bool previous_parent = written - previous == 2 && *(output.data+previous) == cast(byte,46) && *(output.data+previous+1) == cast(byte,46);
                    if !previous_parent {
                        written = previous;
                        if written > prefix { written = written - 1; }
                        depth = depth - 1;
                        continue;
                    }
                }
                if rooted { continue; }
            }
            if written > prefix { *(output.data+written) = cast(byte,47); written = written + 1; }
            usize at = start;
            while at < input { *(output.data+written) = cast(byte,text.byte_at_unchecked(value,at)); written = written + 1; at = at + 1; }
            depth = depth + 1;
        }
        if written == 0 || (!rooted && written == prefix) { *(output.data+written) = cast(byte,46); written = written + 1; }
    }
    output.length = written;
    result = output; return status{code = 0};
}

export text normalize(text value) {
    memory.Bytes output; status prepared = normalize_bytes(value, out output);
    if !prepared.ok { return ""; } scope memory.bytes_destroy(output);
    text normalized;
    status decoded = text.decode_utf8(output, out normalized);
    if !decoded.ok { return ""; }
    return normalized;
}

bool native_separator(text value, usize index) {
    if index >= text.byte_length(value) { return false; }
    unsafe { u8 octet = text.byte_at_unchecked(value, index); return octet == 47 || octet == 92; }
}

bool native_drive(text value, usize offset) {
    usize length = text.byte_length(value);
    if offset > length || length - offset < 2 { return false; }
    unsafe { u8 letter = text.byte_at_unchecked(value, offset); return ((letter >= 65 && letter <= 90) || (letter >= 97 && letter <= 122)) && text.byte_at_unchecked(value, offset + 1) == 58; }
}

export status native(text value, out memory.Bytes result) {
    usize length = text.byte_length(value); if length == 0 || length > 131068 { return status{code = 2}; }
    unsafe { usize checked_cursor = 0; while checked_cursor < length { if text.byte_at_unchecked(value, checked_cursor) == 0 { return status{code = 2}; } checked_cursor = checked_cursor + 1; } }
    bool network = native_separator(value, 0) && native_separator(value, 1);
    bool drive = native_drive(value, 0); bool absolute = network || (drive && native_separator(value, 2));
    if drive && !absolute { return status{code = 2}; }
    usize offset = 0; bool explicit_network = false;
    if network && length >= 4 {
        bool device = false; unsafe { device = text.byte_at_unchecked(value, 2) == 46 && native_separator(value, 3); }
        if device { return status{code = 2}; }
        bool extended = false; unsafe { extended = text.byte_at_unchecked(value, 2) == 63 && native_separator(value, 3); }
        if extended {
            bool unc = false;
            if length >= 8 { unsafe { unc = (text.byte_at_unchecked(value, 4) | 32) == 117 && (text.byte_at_unchecked(value, 5) | 32) == 110 && (text.byte_at_unchecked(value, 6) | 32) == 99 && native_separator(value, 7); } }
            if unc { offset = 8; explicit_network = true; }
            else if length >= 7 && native_drive(value, 4) && native_separator(value, 6) { offset = 4; }
            else { return status{code = 2}; }
        }
    }
    usize extra = 0; if !absolute { extra = 131072; }
    memory.Bytes joined; status joined_allocated = memory.allocate(length + extra + 3, out joined); if !joined_allocated.ok { return joined_allocated; }
    scope memory.bytes_destroy(joined); usize used = 0;
    if !absolute {
        text base = process.current_directory(); usize base_length = text.byte_length(base);
        if base_length == 0 || base_length > 131068 { return status{code = 2}; }
        if native_separator(value, 0) { if !native_drive(base, 0) { return status{code = 2}; } base_length = 2; offset = 1; }
        unsafe { while used < base_length { *(joined.data + used) = cast(byte, text.byte_at_unchecked(base, used)); used = used + 1; } }
        unsafe { *(joined.data + used) = cast(byte, 47); } used = used + 1;
    } else if explicit_network { unsafe { *joined.data = cast(byte, 47); *(joined.data + 1) = cast(byte, 47); } used = 2; }
    unsafe { while offset < length { *(joined.data + used) = cast(byte, text.byte_at_unchecked(value, offset)); used = used + 1; offset = offset + 1; } }
    joined.length = used;
    memory.Bytes normalized; status normalized_status = normalize_bytes(text.from_utf8(joined.data, joined.length), out normalized);
    if !normalized_status.ok { return normalized_status; } scope memory.bytes_destroy(normalized);
    text normalized_value = text.from_utf8(normalized.data, normalized.length);
    bool normalized_network = native_separator(normalized_value, 0) && native_separator(normalized_value, 1);
    if !normalized_network && !(native_drive(normalized_value, 0) && native_separator(normalized_value, 2)) { return status{code = 2}; }
    text prefix = "\\\\?\\"; usize source_offset = 0;
    if normalized_network { prefix = "\\\\?\\UNC\\"; source_offset = 2; }
    usize prefix_length = text.byte_length(prefix);
    memory.Bytes name; status name_allocated = memory.allocate(prefix_length + normalized.length - source_offset, out name);
    if !name_allocated.ok { return name_allocated; } scope memory.bytes_destroy(name);
    unsafe {
        usize cursor = 0; while cursor < prefix_length { *(name.data + cursor) = cast(byte, text.byte_at_unchecked(prefix, cursor)); cursor = cursor + 1; }
        while source_offset < normalized.length { byte octet = *(normalized.data + source_offset); if octet == cast(byte, 47) { octet = cast(byte, 92); } *(name.data + cursor) = octet; cursor = cursor + 1; source_offset = source_offset + 1; }
    }
    memory.Bytes encoded; status converted = text.encode_utf16(text.from_utf8(name.data, name.length), true, out encoded);
    if !converted.ok { return converted; }
    if encoded.length > 65534 { memory.bytes_destroy(encoded); return status{code = 2}; }
    result = encoded; return status{code = 0};
}

export struct PathParts {
    text directory;
    text filename;
    text stem;
    text extension;
}

export status parts(text value, out PathParts result) {
    if text.byte_length(value) == 0 || text.byte_length(value) > 16000 { return status{code = 2}; }
    text cleaned = normalize(value); usize length = text.byte_length(cleaned);
    if length == 0 { return status{code = 2}; }
    unsafe { usize index = 0; while index < length { if text.byte_at_unchecked(cleaned, index) == 0 { return status{code = 2}; } index = index + 1; } }
    if text.starts_with(cleaned, "//") {
        usize separators = 0;
        unsafe { usize index = 2; while index < length { if text.byte_at_unchecked(cleaned, index) == 47 { separators = separators + 1; } index = index + 1; } }
        if separators == 0 { return status{code = 2}; }
        if separators == 1 { result = PathParts{directory = cleaned, filename = "", stem = "", extension = ""}; return status{code = 0}; }
    }
    usize start = 0; usize dot = length; usize cursor = 0;
    unsafe {
        while cursor < length {
            byte character = cast(byte, text.byte_at_unchecked(cleaned, cursor));
            if character == cast(byte, 0) { return status{code = 2}; }
            if character == cast(byte, 47) || character == cast(byte, 58) { start = cursor + 1; dot = length; }
            else if character == cast(byte, 46) { dot = cursor; }
            cursor = cursor + 1;
        }
    }
    if start == length { result = PathParts{directory = cleaned, filename = "", stem = "", extension = ""}; return status{code = 0}; }
    if dot == start || cleaned == "." || cleaned == ".." { dot = length; }
    usize parent_end = start;
    if start > 1 {
        unsafe { if text.byte_at_unchecked(cleaned, start - 1) == cast(byte, 47) && text.byte_at_unchecked(cleaned, start - 2) != cast(byte, 58) { parent_end = start - 1; } }
    }
    text directory = ".";
    if start != 0 { text parent; status sliced = text.slice_bytes(cleaned, 0, parent_end, out parent); if !sliced.ok { return sliced; } directory = parent; }
    text filename; status named = text.slice_bytes(cleaned, start, length, out filename); if !named.ok { return named; }
    text stem; status stemmed = text.slice_bytes(cleaned, start, dot, out stem); if !stemmed.ok { return stemmed; }
    text extension; status extended = text.slice_bytes(cleaned, dot, length, out extension); if !extended.ok { return extended; }
    result = PathParts{directory = directory, filename = filename, stem = stem, extension = extension};
    return status{code = 0};
}
