import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
u32 winmd_sha_rotr(u32 value, usize amount) {
    return (value >> amount) | winmd_sha_shl(value, 32 - amount);
}

u32 winmd_sha_add4(u32 a, u32 b, u32 c, u32 d) {
    return cast_unchecked(
        u32,
        (cast(u64, a) + cast(u64, b) + cast(u64, c) + cast(u64, d)) &
            cast(u64, 4294967295)
    );
}

u32 winmd_sha_add5(u32 a, u32 b, u32 c, u32 d, u32 e) {
    return winmd_sha_add2(winmd_sha_add4(a, b, c, d), e);
}

u32 winmd_sha_k(usize index) {
    if index == 0 { return 1116352408; }
    if index == 1 { return 1899447441; }
    if index == 2 { return 3049323471; }
    if index == 3 { return 3921009573; }
    if index == 4 { return 961987163; }
    if index == 5 { return 1508970993; }
    if index == 6 { return 2453635748; }
    if index == 7 { return 2870763221; }
    if index == 8 { return 3624381080; }
    if index == 9 { return 310598401; }
    if index == 10 { return 607225278; }
    if index == 11 { return 1426881987; }
    if index == 12 { return 1925078388; }
    if index == 13 { return 2162078206; }
    if index == 14 { return 2614888103; }
    if index == 15 { return 3248222580; }
    if index == 16 { return 3835390401; }
    if index == 17 { return 4022224774; }
    if index == 18 { return 264347078; }
    if index == 19 { return 604807628; }
    if index == 20 { return 770255983; }
    if index == 21 { return 1249150122; }
    if index == 22 { return 1555081692; }
    if index == 23 { return 1996064986; }
    if index == 24 { return 2554220882; }
    if index == 25 { return 2821834349; }
    if index == 26 { return 2952996808; }
    if index == 27 { return 3210313671; }
    if index == 28 { return 3336571891; }
    if index == 29 { return 3584528711; }
    if index == 30 { return 113926993; }
    if index == 31 { return 338241895; }
    if index == 32 { return 666307205; }
    if index == 33 { return 773529912; }
    if index == 34 { return 1294757372; }
    if index == 35 { return 1396182291; }
    if index == 36 { return 1695183700; }
    if index == 37 { return 1986661051; }
    if index == 38 { return 2177026350; }
    if index == 39 { return 2456956037; }
    if index == 40 { return 2730485921; }
    if index == 41 { return 2820302411; }
    if index == 42 { return 3259730800; }
    if index == 43 { return 3345764771; }
    if index == 44 { return 3516065817; }
    if index == 45 { return 3600352804; }
    if index == 46 { return 4094571909; }
    if index == 47 { return 275423344; }
    if index == 48 { return 430227734; }
    if index == 49 { return 506948616; }
    if index == 50 { return 659060556; }
    if index == 51 { return 883997877; }
    if index == 52 { return 958139571; }
    if index == 53 { return 1322822218; }
    if index == 54 { return 1537002063; }
    if index == 55 { return 1747873779; }
    if index == 56 { return 1955562222; }
    if index == 57 { return 2024104815; }
    if index == 58 { return 2227730452; }
    if index == 59 { return 2361852424; }
    if index == 60 { return 2428436474; }
    if index == 61 { return 2756734187; }
    if index == 62 { return 3204031479; }
    return 3329325298;
}

u32 winmd_sha_add2(u32 left, u32 right) {
    return cast_unchecked(
        u32, (cast(u64, left) + cast(u64, right)) & cast(u64, 4294967295)
    );
}

u32 winmd_sha_shl(u32 value, usize amount) {
    return cast_unchecked(
        u32,
        (cast(u64, value) << amount) & cast(u64, 4294967295)
    );
}

unsafe usize read_usize(ptr byte data, usize offset) {
    return memory.load_usize(data + offset);
}

unsafe void write_usize(ptr byte data, usize offset, usize value) {
    memory.store_usize(data + offset, value);
}

usize sh39_library_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); }
    if value >= 65 && value <= 70 { return cast(usize, value - 55); } return 256;
}

unsafe usize sh39_host_number(ptr byte data, usize offset, usize width) {
    usize value = 0; usize index = 0;
    while index < width { value = value | (cast(usize, cast(u8, *(data + offset + index))) << (index * 8)); index = index + 1; } return value;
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

struct JsonState {
    usize cursor;
    bool failed;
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

void project_json_skip_space(text source, ref JsonState state) {
    usize length = text.byte_length(source);
    while state.cursor < length && project_json_space(byte_at_or_zero(source, state.cursor)) {
        state.cursor = state.cursor + 1;
    }
}

struct TextSpan {
    usize start;
    usize length;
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

bool cli_contains_byte(text value, u8 expected) {
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        if byte_at_or_zero(value, cursor) == expected { return true; }
        cursor = cursor + 1;
    }
    return false;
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

bool is_hex_digit(u8 value) {
    return is_digit(value) ||
        (value >= 65 && value <= 70) ||
        (value >= 97 && value <= 102);
}

bool project_json_escape(u8 value) {
    return value == 34 || value == 47 || value == 92 || value == 98 ||
        value == 102 || value == 110 || value == 114 || value == 116;
}

bool is_digit(u8 value) {
    return value >= 48 && value <= 57;
}

bool project_json_space(u8 value) {
    return value == 32 || value == 9 || value == 10 || value == 13;
}

struct Sh39PlatformChecks { DBuffer values; usize total; usize passed; }

