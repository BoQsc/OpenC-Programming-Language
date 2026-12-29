import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct JsonState { usize cursor; bool failed; }
struct TextSpan { usize start; usize length; }

usize sh39_library_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); }
    if value >= 65 && value <= 70 { return cast(usize, value - 55); } return 256;
}

unsafe void sh28_platform_put_scalar(ref DBuffer output, usize scalar) {
    if !lsp_put_utf8(output, scalar) { output.ok = false; }
}

bool project_json_space(u8 value) {
    return value == 32 || value == 9 || value == 10 || value == 13;
}

void project_json_skip_space(text source, ref JsonState state) {
    usize length = text.byte_length(source);
    while state.cursor < length && project_json_space(byte_at_or_zero(source, state.cursor)) {
        state.cursor = state.cursor + 1;
    }
}

bool project_json_take(text source, ref JsonState state, u8 expected) {
    project_json_skip_space(source, state);
    if byte_at_or_zero(source, state.cursor) != expected {
        state.failed = true;
        return false;
    }
    state.cursor = state.cursor + 1;
    return true;
}

bool project_json_escape(u8 value) {
    return value == 34 || value == 47 || value == 92 || value == 98 ||
        value == 102 || value == 110 || value == 114 || value == 116;
}

TextSpan project_json_string(text source, ref JsonState state) {
    TextSpan result = TextSpan{ start = state.cursor, length = 0 };
    if !project_json_take(source, state, 34) { return result; }
    usize length = text.byte_length(source);
    result.start = state.cursor;
    while state.cursor < length {
        u8 value = byte_at_or_zero(source, state.cursor);
        if value == 34 {
            result.length = state.cursor - result.start;
            state.cursor = state.cursor + 1;
            return result;
        }
        if value < 32 {
            state.failed = true;
            return result;
        }
        if value == 92 {
            state.cursor = state.cursor + 1;
            u8 escaped = byte_at_or_zero(source, state.cursor);
            if escaped == 117 {
                usize digit = 0;
                while digit < 4 {
                    state.cursor = state.cursor + 1;
                    if !is_hex_digit(byte_at_or_zero(source, state.cursor)) {
                        state.failed = true;
                        return result;
                    }
                    digit = digit + 1;
                }
            } else if !project_json_escape(escaped) {
                state.failed = true;
                return result;
            }
        }
        state.cursor = state.cursor + 1;
    }
    state.failed = true;
    return result;
}

text project_slice(text source, usize start, usize length) {
    text value;
    status sliced = text.slice(source, start, start + length, out value);
    if !sliced.ok { return ""; }
    return value;
}

bool is_digit(u8 value) {
    return value >= 48 && value <= 57;
}

bool is_hex_digit(u8 value) {
    return is_digit(value) ||
        (value >= 65 && value <= 70) ||
        (value >= 97 && value <= 102);
}

bool span_equals_ascii(text source, usize start, usize length, text expected) {
    return length == text.byte_length(expected) &&
        starts_with_ascii(source, start, expected);
}

unsafe bool sh39_json_value(text source, ref JsonState state, usize depth) {
    if depth > 64 { state.failed = true; return false; }
    project_json_skip_space(source, state);
    u8 first = byte_at_or_zero(source, state.cursor);
    if first == 34 {
        project_json_string(source, state);
        return !state.failed;
    }
    if first == 123 || first == 91 {
        state.cursor = state.cursor + 1;
        project_json_skip_space(source, state);
        u8 close = 93;
        if first == 123 { close = 125; }
        if byte_at_or_zero(source, state.cursor) == close { state.cursor = state.cursor + 1; return true; }
        while !state.failed {
            if first == 123 {
                TextSpan key = project_json_string(source, state);
                if state.failed || key.length == 0 { return false; }
                if !project_json_take(source, state, 58) { return false; }
            }
            if !sh39_json_value(source, state, depth + 1) { return false; }
            project_json_skip_space(source, state);
            if byte_at_or_zero(source, state.cursor) == close { state.cursor = state.cursor + 1; return true; }
            if !project_json_take(source, state, 44) { return false; }
            project_json_skip_space(source, state);
        }
        return false;
    }
    text literal = "";
    if first == 116 { literal = "true"; }
    if first == 102 { literal = "false"; }
    if first == 110 { literal = "null"; }
    if literal != "" {
        if !starts_with_ascii(source, state.cursor, literal) { state.failed = true; return false; }
        state.cursor = state.cursor + text.byte_length(literal);
        return true;
    }
    if first == 45 { state.cursor = state.cursor + 1; }
    usize start = state.cursor;
    if byte_at_or_zero(source, state.cursor) == 48 { state.cursor = state.cursor + 1; }
    else {
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
    }
    if state.cursor == start { state.failed = true; return false; }
    if byte_at_or_zero(source, state.cursor) == 46 {
        state.cursor = state.cursor + 1;
        start = state.cursor;
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
        if state.cursor == start { state.failed = true; return false; }
    }
    if byte_at_or_zero(source, state.cursor) == 101 || byte_at_or_zero(source, state.cursor) == 69 {
        state.cursor = state.cursor + 1;
        if byte_at_or_zero(source, state.cursor) == 43 || byte_at_or_zero(source, state.cursor) == 45 { state.cursor = state.cursor + 1; }
        start = state.cursor;
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
        if state.cursor == start { state.failed = true; return false; }
    }
    return true;
}

unsafe bool sh39_json_valid(text source) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !sh39_json_value(source, state, 0) { return false; }
    project_json_skip_space(source, state);
    return !state.failed && state.cursor == text.byte_length(source);
}

unsafe text sh39_json_field(text source, text name) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(source, state, 123) { return ""; }
    text result = "";
    bool found = false;
    project_json_skip_space(source, state);
    while byte_at_or_zero(source, state.cursor) != 125 && !state.failed {
        TextSpan key = project_json_string(source, state);
        text spelling = project_slice(source, key.start, key.length);
        if cli_contains_byte(spelling, 92) { return ""; }
        if !project_json_take(source, state, 58) { return ""; }
        project_json_skip_space(source, state);
        usize start = state.cursor;
        if !sh39_json_value(source, state, 1) { return ""; }
        if spelling == name {
            if found { return ""; }
            found = true;
            result = project_slice(source, start, state.cursor - start);
        }
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 125 { break; }
        if !project_json_take(source, state, 44) { return ""; }
    }
    if !project_json_take(source, state, 125) { return ""; }
    project_json_skip_space(source, state);
    if state.failed || state.cursor != text.byte_length(source) { return ""; }
    return result;
}

unsafe bool sh39_json_string(text raw, ref DBuffer output) {
    output.length = 0;
    if text.byte_length(raw) < 2 || byte_at_or_zero(raw, 0) != 34 || byte_at_or_zero(raw, text.byte_length(raw) - 1) != 34 { return false; }
    usize cursor = 1;
    usize end = text.byte_length(raw) - 1;
    while cursor < end {
        u8 token = byte_at_or_zero(raw, cursor);
        if token < 32 || token == 34 { return false; }
        if token != 92 { d_put_byte(output, token); cursor = cursor + 1; }
        else {
            cursor = cursor + 1;
            if cursor >= end { return false; }
            token = byte_at_or_zero(raw, cursor);
            if token == 117 {
                if cursor + 4 >= end { return false; }
                usize scalar = sh39_json_quad(raw, cursor + 1);
                if scalar > 65535 { return false; }
                cursor = cursor + 5;
                if scalar >= 55296 && scalar <= 56319 {
                    if cursor + 5 >= end || byte_at_or_zero(raw, cursor) != 92 || byte_at_or_zero(raw, cursor + 1) != 117 { return false; }
                    usize low = sh39_json_quad(raw, cursor + 2);
                    if low < 56320 || low > 57343 { return false; }
                    scalar = 65536 + (scalar - 55296) * 1024 + low - 56320;
                    cursor = cursor + 6;
                } else if scalar >= 56320 && scalar <= 57343 { return false; }
                if !lsp_put_utf8(output, scalar) { return false; }
            } else {
                if token == 98 { d_put_byte(output, 8); }
                else if token == 102 { d_put_byte(output, 12); }
                else if token == 110 { d_put_byte(output, 10); }
                else if token == 114 { d_put_byte(output, 13); }
                else if token == 116 { d_put_byte(output, 9); }
                else if token == 34 || token == 92 || token == 47 { d_put_byte(output, token); }
                else { return false; }
                cursor = cursor + 1;
            }
        }
    }
    return output.ok;
}

usize sh39_json_quad(text source, usize cursor) {
    usize result = 0;
    usize index = 0;
    while index < 4 {
        usize digit = lsp_hex_value(byte_at_or_zero(source, cursor + index));
        if digit > 15 { return 65536; }
        result = result * 16 + digit; index = index + 1;
    }
    return result;
}

unsafe usize sh39_json_integer(text source, text name) {
    text raw = sh39_json_field(source, name);
    usize index = 0;
    usize result = 0;
    if raw == "" { return ~cast(usize, 0); }
    while index < text.byte_length(raw) {
        u8 digit = byte_at_or_zero(raw, index);
        if digit < 48 || digit > 57 || result > (~cast(usize, 0) - 9) / 10 { return ~cast(usize, 0); }
        result = result * 10 + cast(usize, digit - 48);
        index = index + 1;
    }
    return result;
}

unsafe void sh39_put_status(ref DBuffer output, bool passed) {
    if passed { d_put(output, "\"PASS\""); } else { d_put(output, "\"FAIL\""); }
}

bool cli_contains_byte(text value, u8 expected) {
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        if byte_at_or_zero(value, cursor) == expected { return true; }
        cursor = cursor + 1;
    }
    return false;
}

usize lsp_hex_value(u8 value) {
    if value >= 48 && value <= 57 {
        return cast(usize, value - 48);
    }
    if value >= 65 && value <= 70 {
        return cast(usize, value - 65 + 10);
    }
    if value >= 97 && value <= 102 {
        return cast(usize, value - 97 + 10);
    }
    return 16;
}

unsafe bool lsp_put_utf8(ref DBuffer output, usize scalar) {
    if scalar <= 127 {
        d_put_byte(output, cast(u8, scalar));
    } else if scalar <= 2047 {
        d_put_byte(output, cast(u8, 192 + scalar / 64));
        d_put_byte(output, cast(u8, 128 + scalar % 64));
    } else if scalar <= 65535 {
        d_put_byte(output, cast(u8, 224 + scalar / 4096));
        d_put_byte(output, cast(u8, 128 + (scalar / 64) % 64));
        d_put_byte(output, cast(u8, 128 + scalar % 64));
    } else if scalar <= 1114111 {
        d_put_byte(output, cast(u8, 240 + scalar / 262144));
        d_put_byte(output, cast(u8, 128 + (scalar / 4096) % 64));
        d_put_byte(output, cast(u8, 128 + (scalar / 64) % 64));
        d_put_byte(output, cast(u8, 128 + scalar % 64));
    } else {
        return false;
    }
    return output.ok;
}

usize native_find(text value, text expected) {
    usize value_length = text.byte_length(value);
    usize expected_length = text.byte_length(expected);
    if expected_length == 0 { return 0; }
    if expected_length > value_length { return value_length + 1; }
    usize index = 0;
    while index + expected_length <= value_length {
        if starts_with_ascii(value, index, expected) { return index; }
        index = index + 1;
    }
    return value_length + 1;
}

bool native_contains(text value, text expected) {
    return native_find(value, expected) <= text.byte_length(value);
}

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

unsafe void native_put_bool(ref DBuffer output, bool value) {
    if value { d_put(output, "true"); }
    else { d_put(output, "false"); }
}

unsafe status sh39_host_call(text name, ptr byte arguments, usize count, ref usize result) {
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library); if !opened.ok { return opened; }
    scope sh28_platform_library_close(library);
    usize address; status resolved = sh28_platform_symbol(library, name, out address); if !resolved.ok { return resolved; }
    result = sh28_platform_call(address, arguments, count); return status{code = 0};
}

unsafe bool sh39_host_quote(ref DBuffer command, text value) {
    d_put_byte(command, 34); usize cursor = 0; usize slashes = 0;
    while cursor < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, cursor); if character == 0 { return false; } cursor = cursor + 1;
        if character == 92 { slashes = slashes + 1; continue; }
        usize count = slashes; if character == 34 { count = slashes * 2 + 1; }
        while count != 0 { d_put_byte(command, 92); count = count - 1; }
        slashes = 0; d_put_byte(command, character);
    }
    slashes = slashes * 2; while slashes != 0 { d_put_byte(command, 92); slashes = slashes - 1; }
    d_put_byte(command, 34); return command.ok;
}

unsafe void sh39_host_json(ref DBuffer report, text value) {
    d_put_byte(report, 34); usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, cursor); cursor = cursor + 1;
        if character == 34 || character == 92 { d_put_byte(report, 92); d_put_byte(report, character); }
        else if character < 32 {
            d_put(report, "\\u00");
            u8 high = character >> 4; u8 low = character & 15;
            if high < 10 { d_put_byte(report, high + 48); } else { d_put_byte(report, high + 87); }
            if low < 10 { d_put_byte(report, low + 48); } else { d_put_byte(report, low + 87); }
        } else { d_put_byte(report, character); }
    }
    d_put_byte(report, 34);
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

unsafe status cli_coff_read_bounded_object(text filename, usize limit, out ptr byte data, out usize length) {
    Sh39FilesHost host = sh39_files_host(); ptr byte owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(owner);
    if !host.ok { return status{code = 1}; }
    DBuffer source = sh39_files_read(host, filename, limit);
    if !source.ok { d_buffer_destroy(source); return status{code = 1}; }
    data = source.data; length = source.length; return status{code = 0};
}

unsafe bool cli_workflow_sha256(text filename, ref DBuffer digest) { return sh39_semantic_hash(filename, 33554432, digest); }

text project_hex_digit(usize value) {
    if value == 0 { return "0"; } if value == 1 { return "1"; } if value == 2 { return "2"; } if value == 3 { return "3"; }
    if value == 4 { return "4"; } if value == 5 { return "5"; } if value == 6 { return "6"; } if value == 7 { return "7"; }
    if value == 8 { return "8"; } if value == 9 { return "9"; } if value == 10 { return "a"; } if value == 11 { return "b"; }
    if value == 12 { return "c"; } if value == 13 { return "d"; } if value == 14 { return "e"; } return "f";
}

unsafe void cli_json_text(ref DBuffer output, text value) { sh39_library_json(output, value); }

unsafe bool sh28_utf8_valid(text value) {
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        usize octet = cast(usize, byte_at_or_zero(value, cursor)); usize scalar = octet; usize count = 0; usize minimum = 0;
        if octet >= 194 && octet < 224 { scalar = octet - 192; count = 1; minimum = 128; }
        else if octet >= 224 && octet < 240 { scalar = octet - 224; count = 2; minimum = 2048; }
        else if octet >= 240 && octet < 245 { scalar = octet - 240; count = 3; minimum = 65536; }
        else if octet >= 128 { return false; }
        cursor = cursor + 1; if count > text.byte_length(value) - cursor { return false; }
        while count > 0 {
            usize continuation = cast(usize, byte_at_or_zero(value, cursor)); if continuation < 128 || continuation >= 192 { return false; }
            scalar = scalar * 64 + continuation - 128; cursor = cursor + 1; count = count - 1;
        }
        if scalar < minimum || scalar > 1114111 || (scalar >= 55296 && scalar <= 57343) || scalar == 0 { return false; }
    }
    return true;
}
