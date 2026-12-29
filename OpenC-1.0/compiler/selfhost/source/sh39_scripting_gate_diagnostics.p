import system.memory;
import system.path;
import system.text;

u8 sh39_scripting_lower(u8 value) {
    if value >= 65 && value <= 90 { return value + 32; }
    return value;
}

bool sh39_scripting_pattern_at(text source, usize position, text pattern, usize token, usize depth) {
    if depth > 128 { return false; }
    while token < text.byte_length(pattern) {
        u8 expected = byte_at_or_zero(pattern, token);
        if expected == 46 && byte_at_or_zero(pattern, token + 1) == 42 {
            usize end = position;
            while end < text.byte_length(source) && byte_at_or_zero(source, end) != 10 { end = end + 1; }
            while true {
                if sh39_scripting_pattern_at(source, end, pattern, token + 2, depth + 1) { return true; }
                if end == position { return false; }
                end = end - 1;
            }
        }
        if position >= text.byte_length(source) { return false; }
        u8 actual = byte_at_or_zero(source, position);
        if expected == 46 { if actual == 10 { return false; } }
        else if sh39_scripting_lower(expected) != sh39_scripting_lower(actual) { return false; }
        position = position + 1;
        token = token + 1;
    }
    return true;
}

unsafe bool sh39_scripting_pattern(text source, text pattern, usize depth) {
    if depth > 16 || text.byte_length(pattern) > 1024 { return false; }
    usize index = 0;
    usize nesting = 0;
    while index < text.byte_length(pattern) {
        u8 token = byte_at_or_zero(pattern, index);
        if token == 40 { nesting = nesting + 1; }
        else if token == 41 { if nesting == 0 { return false; } nesting = nesting - 1; }
        else if token == 124 && nesting == 0 {
            return sh39_scripting_pattern(source, project_slice(pattern, 0, index), depth + 1) ||
                sh39_scripting_pattern(source, project_slice(pattern, index + 1, text.byte_length(pattern) - index - 1), depth + 1);
        }
        index = index + 1;
    }
    index = 0;
    while index < text.byte_length(pattern) && byte_at_or_zero(pattern, index) != 40 { index = index + 1; }
    if index < text.byte_length(pattern) {
        usize close = index + 1;
        while close < text.byte_length(pattern) && byte_at_or_zero(pattern, close) != 41 { close = close + 1; }
        if close >= text.byte_length(pattern) { return false; }
        usize start = index + 1;
        usize option = start;
        while option <= close {
            if option == close || byte_at_or_zero(pattern, option) == 124 {
                DBuffer expanded = d_buffer_create(text.byte_length(pattern) + 1);
                d_put(expanded, project_slice(pattern, 0, index));
                d_put(expanded, project_slice(pattern, start, option - start));
                d_put(expanded, project_slice(pattern, close + 1, text.byte_length(pattern) - close - 1));
                bool matched = expanded.ok && sh39_scripting_pattern(source, d_buffer_text(expanded), depth + 1);
                d_buffer_destroy(expanded);
                if matched { return true; }
                start = option + 1;
            }
            option = option + 1;
        }
        return false;
    }
    usize position = 0;
    while position <= text.byte_length(source) {
        if sh39_scripting_pattern_at(source, position, pattern, 0, 0) { return true; }
        position = position + 1;
    }
    return false;
}

unsafe bool sh39_scripting_location(text diagnostic, text filename, usize required_line) {
    usize position = 0;
    while position < text.byte_length(diagnostic) {
        if starts_with_ascii(diagnostic, position, filename) {
            usize cursor = position + text.byte_length(filename);
            if byte_at_or_zero(diagnostic, cursor) == 58 {
                cursor = cursor + 1;
                usize line = 0;
                usize start = cursor;
                while byte_at_or_zero(diagnostic, cursor) >= 48 && byte_at_or_zero(diagnostic, cursor) <= 57 {
                    line = line * 10 + cast(usize, byte_at_or_zero(diagnostic, cursor) - 48); cursor = cursor + 1;
                }
                if cursor > start && line > 0 && (required_line == 0 || line == required_line) && byte_at_or_zero(diagnostic, cursor) == 58 {
                    cursor = cursor + 1; start = cursor;
                    while byte_at_or_zero(diagnostic, cursor) >= 48 && byte_at_or_zero(diagnostic, cursor) <= 57 { cursor = cursor + 1; }
                    if cursor > start && (byte_at_or_zero(diagnostic, cursor) == 58 || byte_at_or_zero(diagnostic, cursor) == 10 || byte_at_or_zero(diagnostic, cursor) == 13) { return true; }
                }
            }
        }
        position = position + 1;
    }
    return false;
}

unsafe bool sh39_scripting_diagnostics(text fixture, text message, text source, text source_path, text mode) {
    if sh39_scripting_pattern(message, "SH28-BRIDGE|missing runtime bridge", 0) { return false; }
    text patterns = sh39_json_field(fixture, "diagnostics");
    if patterns != "" {
        JsonState state = JsonState{cursor = 0, failed = false};
        while !state.failed {
            text raw = sh39_scripting_next(patterns, state);
            if raw == "" { break; }
            DBuffer pattern = d_buffer_create(text.byte_length(raw) + 1);
            bool okay = sh39_json_string(raw, pattern) && sh39_scripting_pattern(message, d_buffer_text(pattern), 0);
            d_buffer_destroy(pattern);
            if !okay { return false; }
        }
        if state.failed { return false; }
    } else if sh39_json_field(fixture, "kind") != "\"compile-error\"" &&
        sh39_json_field(fixture, "kind") != "\"runtime-error\"" && message != "" { return false; }
    bool compile_error = sh39_json_field(fixture, "kind") == "\"compile-error\"";
    if compile_error && (mode == "script" || mode == "native-script" || mode == "core") {
        if !sh39_scripting_location(message, "task.p", 0) { return false; }
    }
    text raw_call = sh39_json_field(fixture, "native_callsite");
    if mode == "native-script" && raw_call != "" {
        DBuffer call = d_buffer_create(text.byte_length(raw_call) + 1);
        if !sh39_json_string(raw_call, call) { d_buffer_destroy(call); return false; }
        usize at = native_find(source, d_buffer_text(call));
        d_buffer_destroy(call);
        if at > text.byte_length(source) { return false; }
        usize index = 0;
        usize line = 1;
        usize line_start = 0;
        while index < at {
            if byte_at_or_zero(source, index) == 10 { line = line + 1; line_start = index + 1; }
            index = index + 1;
        }
        DBuffer expected = d_buffer_create(text.byte_length(source_path) + text.byte_length(source) + 128);
        d_put(expected, "called from "); sh39_scripting_windows_path(expected, source_path); d_put(expected, ":");
        d_put_usize(expected, line); d_put(expected, ":"); d_put_usize(expected, at - line_start + 1);
        d_put(expected, "\n");
        DBuffer normalized = d_buffer_create(text.byte_length(message) + 1); sh39_scripting_lf(message, normalized);
        bool okay = native_contains(d_buffer_text(normalized), d_buffer_text(expected));
        usize end = line_start;
        while end < text.byte_length(source) && byte_at_or_zero(source, end) != 10 { end = end + 1; }
        expected.length = 0; d_put(expected, "  | "); d_put(expected, project_slice(source, line_start, end - line_start)); d_put(expected, "\n");
        okay = okay && native_contains(d_buffer_text(normalized), d_buffer_text(expected));
        d_buffer_destroy(normalized); d_buffer_destroy(expected);
        if !okay { return false; }
    }
    return true;
}
