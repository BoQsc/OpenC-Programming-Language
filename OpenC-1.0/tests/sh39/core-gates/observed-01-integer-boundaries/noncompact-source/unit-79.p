import system.memory;
import system.text;

usize sh39_semantic_find(text value, usize start, text needle) {
    usize cursor = start; while cursor < text.byte_length(value) { if starts_with_ascii(value, cursor, needle) { return cursor; } cursor = cursor + 1; } return text.byte_length(value);
}

usize sh39_semantic_line_end(text value, usize start) {
    usize cursor = start; while cursor < text.byte_length(value) && byte_at_or_zero(value, cursor) != 10 { cursor = cursor + 1; } return cursor;
}

usize sh39_semantic_line_after(text value, usize start) {
    usize end = sh39_semantic_line_end(value, start); if end < text.byte_length(value) { return end + 1; } return end;
}

unsafe text sh39_semantic_line(text value, usize start) {
    usize end = sh39_semantic_line_end(value, start); if end > start && byte_at_or_zero(value, end - 1) == 13 { end = end - 1; }
    return sh39_library_slice(value, start, end - start);
}

bool sh39_semantic_digits(text value, ref usize cursor, ref usize result, bool positive) {
    usize start = cursor; result = 0;
    if positive && (byte_at_or_zero(value, cursor) < 49 || byte_at_or_zero(value, cursor) > 57) { return false; }
    while cursor < text.byte_length(value) {
        u8 digit = byte_at_or_zero(value, cursor); if digit < 48 || digit > 57 { break; }
        usize add = cast(usize, digit - 48); if result > (~cast(usize, 0) - add) / 10 { return false; }
        result = result * 10 + add; cursor = cursor + 1;
    }
    return cursor != start;
}

bool sh39_semantic_word_end(text value, usize cursor) { return cursor == text.byte_length(value) || byte_at_or_zero(value, cursor) == 32; }

unsafe bool sh39_semantic_span(text line) {
    usize marker = sh39_semantic_find(line, 0, "source="); if marker == text.byte_length(line) { return false; }
    while marker < text.byte_length(line) {
        bool boundary = marker == 0;
        if marker != 0 { u8 previous = byte_at_or_zero(line, marker - 1); boundary = !((previous >= 65 && previous <= 90) || (previous >= 97 && previous <= 122) || (previous >= 48 && previous <= 57) || previous == 95); }
        if boundary { break; } marker = sh39_semantic_find(line, marker + 1, "source=");
    }
    if marker == text.byte_length(line) { return false; }
    usize source_start = marker + 7; usize bytes_at = sh39_semantic_find(line, source_start, " byte=");
    if bytes_at == text.byte_length(line) || bytes_at == source_start { return false; }
    bool nonspace = false; usize scan = source_start;
    while scan < bytes_at { u8 value = byte_at_or_zero(line, scan); if value != 32 && !(value >= 9 && value <= 13) { nonspace = true; } scan = scan + 1; }
    if !nonspace { return false; }
    ptr byte wide = sh28_platform_utf16(sh39_library_slice(line, source_start, bytes_at - source_start)); if wide == null { return false; } memory.free(wide);
    usize cursor = bytes_at + 6; usize start = 0; usize length = 0;
    if !sh39_semantic_digits(line, cursor, start, false) || !starts_with_ascii(line, cursor, " length=") { return false; }
    cursor = cursor + 8;
    if !sh39_semantic_digits(line, cursor, length, false) || !sh39_semantic_word_end(line, cursor) || start > ~cast(usize, 0) - length { return false; }
    if starts_with_ascii(line, cursor, " line=") || starts_with_ascii(line, cursor, " column=") {
        if !starts_with_ascii(line, cursor, " line=") { return false; } cursor = cursor + 6; usize coordinate = 0;
        if !sh39_semantic_digits(line, cursor, coordinate, true) || !starts_with_ascii(line, cursor, " column=") { return false; } cursor = cursor + 8;
        if !sh39_semantic_digits(line, cursor, coordinate, true) || !sh39_semantic_word_end(line, cursor) { return false; }
    }
    return true;
}

bool sh39_semantic_metadata(text line, usize cursor) {
    usize number = 0;
    if !sh39_semantic_digits(line, cursor, number, false) { return false; }
    if starts_with_ascii(line, cursor, " cell=true") { cursor = cursor + 10; }
    else if starts_with_ascii(line, cursor, " generated=true") { cursor = cursor + 15; }
    text[4] labels = {" byte=", " length=", " line=", " column="}; usize index = 0;
    while index < 4 {
        if !starts_with_ascii(line, cursor, labels[index]) { return false; } cursor = cursor + text.byte_length(labels[index]);
        if !sh39_semantic_digits(line, cursor, number, false) { return false; } index = index + 1;
    }
    if starts_with_ascii(line, cursor, " path=") { return cursor + 6 < text.byte_length(line); }
    return cursor == text.byte_length(line);
}

unsafe bool sh39_semantic_cell_line(text line) {
    usize marker = sh39_semantic_find(line, 0, ": source=0 cell=true byte="); if marker == text.byte_length(line) { return false; }
    usize cursor = marker; usize end = cursor;
    while cursor > 0 && byte_at_or_zero(line, cursor - 1) >= 48 && byte_at_or_zero(line, cursor - 1) <= 57 { cursor = cursor - 1; }
    if cursor == end || cursor == 0 || byte_at_or_zero(line, cursor - 1) != 58 { return false; }
    cursor = cursor - 1; end = cursor;
    while cursor > 0 && byte_at_or_zero(line, cursor - 1) >= 48 && byte_at_or_zero(line, cursor - 1) <= 57 { cursor = cursor - 1; }
    if cursor == end || cursor <= 1 || byte_at_or_zero(line, cursor - 1) != 58 { return false; }
    return sh39_semantic_metadata(line, marker + 9);
}

unsafe usize sh39_semantic_continuation(text source, usize cursor, ref bool located) {
    if cursor >= text.byte_length(source) { return cursor; } text line = sh39_semantic_line(source, cursor);
    if starts_with_ascii(line, 0, "help: ") {
        usize marker = sh39_semantic_find(line, 6, " source=");
        if marker < text.byte_length(line) && sh39_semantic_metadata(line, marker + 8) { located = sh39_semantic_span(line); return sh39_semantic_line_after(source, cursor); }
        usize next = sh39_semantic_line_after(source, cursor);
        if next < text.byte_length(source) {
            text cell = sh39_semantic_line(source, next);
            if sh39_semantic_cell_line(cell) { located = sh39_semantic_span(cell); return sh39_semantic_line_after(source, next); }
        }
    }
    if sh39_semantic_cell_line(line) { located = sh39_semantic_span(line); return sh39_semantic_line_after(source, cursor); }
    return cursor;
}

unsafe usize sh39_semantic_excerpt(text source, usize cursor) {
    if cursor >= text.byte_length(source) { return cursor; }
    text line = sh39_semantic_line(source, cursor); if !starts_with_ascii(line, 0, "  | ") { return cursor; }
    usize next = sh39_semantic_line_after(source, cursor); if next >= text.byte_length(source) { return cursor; }
    text caret = sh39_semantic_line(source, next); if !starts_with_ascii(caret, 0, "  | ") { return cursor; }
    usize scan = 4; while scan < text.byte_length(caret) && (byte_at_or_zero(caret, scan) == 32 || byte_at_or_zero(caret, scan) == 9) { scan = scan + 1; }
    if byte_at_or_zero(caret, scan) != 94 { return cursor; } scan = scan + 1;
    while scan < text.byte_length(caret) && byte_at_or_zero(caret, scan) == 126 { scan = scan + 1; }
    if starts_with_ascii(caret, scan, " phase=") { scan = scan + 7; usize phase = 0; if !sh39_semantic_digits(caret, scan, phase, false) { return cursor; } }
    if scan != text.byte_length(caret) { return cursor; } return sh39_semantic_line_after(source, next);
}

unsafe bool sh39_semantic_token(text tokens, text wanted) {
    JsonState state = JsonState{cursor = 0, failed = false}; bool matched = false; usize count = 0;
    while !state.failed {
        text raw = sh39_library_next(tokens, state); if raw == "" { break; }
        if sh39_library_decode(raw) == wanted { matched = true; } count = count + 1;
    }
    return matched && count != 0 && !state.failed;
}

unsafe bool sh39_semantic_warnings(text source, text allowed) {
    usize cursor = 0;
    while cursor < text.byte_length(source) {
        text line = sh39_semantic_line(source, cursor);
        if line == "" { cursor = sh39_semantic_line_after(source, cursor); continue; }
        if native_contains(line, "\r") || !starts_with_ascii(line, 0, "warning[OPENC-") { return false; }
        usize close = sh39_semantic_find(line, 8, "]"); if close == text.byte_length(line) { return false; }
        text rule = sh39_library_slice(line, 8, close - 8); if !sh39_semantic_token(allowed, rule) { return false; }
        bool located = sh39_semantic_span(line); cursor = sh39_semantic_line_after(source, cursor);
        bool secondary = false; usize continued = sh39_semantic_continuation(source, cursor, secondary); if continued != cursor { cursor = continued; }
        if !located && !secondary { return false; } cursor = sh39_semantic_excerpt(source, cursor);
        while cursor < text.byte_length(source) {
            text call = sh39_semantic_line(source, cursor); usize next = cursor;
            if starts_with_ascii(call, 0, "called from source=") && sh39_semantic_metadata(call, 19) { next = sh39_semantic_line_after(source, cursor); }
            else if call == "called from" {
                usize cell_at = sh39_semantic_line_after(source, cursor);
                if cell_at < text.byte_length(source) && sh39_semantic_cell_line(sh39_semantic_line(source, cell_at)) { next = sh39_semantic_line_after(source, cell_at); }
            }
            if next == cursor { break; } cursor = sh39_semantic_excerpt(source, next);
        }
    }
    return true;
}

unsafe bool sh39_semantic_stream(ref DBuffer actual, text policy, text expected, text tokens) {
    if policy == "any" { return true; }
    if policy == "exact" {
        DBuffer wanted = d_buffer_create(text.byte_length(expected) + 1); d_put(wanted, expected); bool okay = sh39_library_same(actual, wanted); d_buffer_destroy(wanted); return okay;
    }
    if policy == "warnings-only" { return sh39_semantic_warnings(d_buffer_text(actual), tokens); }
    if policy == "contains-any" || policy == "contains-all" || policy == "excludes-all" {
        JsonState state = JsonState{cursor = 0, failed = false}; bool matched = false; bool every = true; usize count = 0;
        while !state.failed {
            text raw = sh39_library_next(tokens, state); if raw == "" { break; } text token = sh39_library_decode(raw); if token == "" { return false; }
            bool present = native_contains(d_buffer_text(actual), token); matched = present || matched; every = present && every; count = count + 1;
        }
        if count == 0 || state.failed { return false; }
        if policy == "contains-all" { return every; } if policy == "excludes-all" { return !matched; } return matched;
    }
    return false;
}

unsafe bool sh39_semantic_exit(i32 actual, text spec) {
    text policy = sh39_library_field(spec, "exit_policy"); if policy == "any" { return true; } if policy == "nonzero" { return actual != 0; } if policy != "one-of" { return false; }
    text codes = sh39_library_raw(spec, "exit_codes"); JsonState state = JsonState{cursor = 0, failed = false}; bool matched = false; usize count = 0;
    while !state.failed {
        text value = sh39_library_next(codes, state); if value == "" { break; } usize code = native_parse_usize(value); if code > 4294967295 { return false; }
        if cast_unchecked(u32, actual) == cast(u32, code) { matched = true; } count = count + 1;
    }
    return matched && count != 0 && !state.failed;
}

unsafe bool sh39_semantic_assert(ref Sh39Capture captured, text spec) {
    usize private_limit = sh39_json_integer(spec, "private_limit"); usize output_limit = sh39_json_integer(spec, "output_limit");
    bool okay = sh39_library_capture_ok(captured, private_limit, output_limit) && captured.peak_private > 0 && captured.peak_job_private > 0 && captured.peak_working_set > 0 && sh39_semantic_exit(captured.exit_code, spec);
    text stdout_tokens = sh39_library_raw(spec, "stdout_tokens"); if stdout_tokens == "" { stdout_tokens = "[]"; }
    okay = sh39_semantic_stream(captured.output, sh39_library_field(spec, "stdout_policy"), sh39_library_field(spec, "stdout"), stdout_tokens) && okay;
    text stream = sh39_library_field(spec, "diagnostic_stream"); text policy = sh39_library_field(spec, "stderr_policy"); text tokens = sh39_library_raw(spec, "stderr_tokens");
    if stream == "stderr" { okay = sh39_semantic_stream(captured.errors, policy, sh39_library_field(spec, "stderr"), tokens) && okay; }
    else if stream == "combined" {
        DBuffer combined = d_buffer_create(captured.output.length + captured.errors.length + 1); d_put_raw(combined, captured.output.data, captured.output.length); d_put_raw(combined, captured.errors.data, captured.errors.length);
        okay = combined.ok && sh39_semantic_stream(combined, policy, sh39_library_field(spec, "stderr"), tokens) && okay; d_buffer_destroy(combined);
    } else { okay = false; }
    return okay;
}
