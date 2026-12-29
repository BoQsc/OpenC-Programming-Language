import system.text;

usize cd_line_end(text source, usize start) {
    usize end = start;
    while end < text.byte_length(source) && byte_at_or_zero(source, end) != 10 { end = end + 1; }
    if end < text.byte_length(source) { end = end + 1; }
    return end;
}

unsafe text cd_line(ref Sh39CD context, text source, usize start) {
    usize end = cd_line_end(source, start);
    while end > start && (byte_at_or_zero(source, end - 1) == 10 || byte_at_or_zero(source, end - 1) == 13) { end = end - 1; }
    return cd_slice(context, source, start, end - start);
}

unsafe text cd_header_rule(ref Sh39CD context, text header, bool warning) {
    text prefix = "error["; usize start = 6;
    if warning { prefix = "warning["; start = 8; }
    if !starts_with_ascii(header, 0, prefix) { return ""; }
    usize close = cd_find(header, "]", start); if close == ~cast(usize, 0) { return ""; }
    text rule = cd_slice(context, header, start, close - start);
    if !starts_with_ascii(rule, 0, "OPENC-") && (warning || !starts_with_ascii(rule, 0, "SH28-")) { return ""; }
    usize offset = 0;
    while offset < text.byte_length(rule) {
        u8 character = byte_at_or_zero(rule, offset);
        if !(character >= 65 && character <= 90) && !(character >= 48 && character <= 57) && character != 45 { return ""; }
        offset = offset + 1;
    }
    return rule;
}

unsafe bool cd_wire_location(ref Sh39CD context, text line) {
    text source = cd_diagnostic_tag(context, line, "source", false);
    if !cd_diagnostic_integer(source) { return false; }
    text[4] keys = {"byte", "length", "line", "column"}; usize index = 0;
    text expected = cd_join(context, "source=", source);
    if cd_diagnostic_tag(context, line, "cell", false) == "true" { expected = cd_join(context, expected, " cell=true"); }
    else if cd_diagnostic_tag(context, line, "generated", false) == "true" { expected = cd_join(context, expected, " generated=true"); }
    while index < 4 {
        text value = cd_diagnostic_tag(context, line, keys[index], false);
        if !cd_diagnostic_integer(value) { return false; }
        expected = cd_join(context, expected, cd_join(context, cd_join(context, " ", keys[index]), cd_join(context, "=", value)));
        index = index + 1;
    }
    return cd_find(line, expected, 0) != ~cast(usize, 0);
}

unsafe bool cd_warning_location(ref Sh39CD context, text details) {
    usize source_at = cd_find(details, "source=", 0);
    if source_at == ~cast(usize, 0) || (source_at != 0 && !cd_space(byte_at_or_zero(details, source_at - 1))) { return false; }
    usize byte_at = cd_find(details, " byte=", source_at + 7);
    if byte_at == ~cast(usize, 0) { return false; }
    text source = cd_trim(context, cd_slice(context, details, source_at + 7, byte_at - source_at - 7));
    if source == "" || !sh28_utf8_valid(source) { return false; }
    text start = cd_diagnostic_tag(context, details, "byte", false); text length = cd_diagnostic_tag(context, details, "length", false);
    if !cd_diagnostic_integer(start) || !cd_diagnostic_integer(length) { return false; }
    text span = cd_join(context, cd_join(context, " byte=", start), cd_join(context, " length=", length));
    if !starts_with_ascii(details, byte_at, span) { return false; }
    usize span_end = byte_at + text.byte_length(span);
    if span_end < text.byte_length(details) && byte_at_or_zero(details, span_end) != 32 { return false; }
    if cd_uint(cd_new(context, 2, start)) > ~cast(usize, 0) - cd_uint(cd_new(context, 2, length)) { return false; }
    if starts_with_ascii(details, span_end, " line=") || starts_with_ascii(details, span_end, " column=") {
        text line = cd_diagnostic_tag(context, details, "line", false); text column = cd_diagnostic_tag(context, details, "column", false);
        if !cd_diagnostic_integer(line) || !cd_diagnostic_integer(column) || cd_uint(cd_new(context, 2, line)) == 0 || cd_uint(cd_new(context, 2, column)) == 0 { return false; }
        text coordinates = cd_join(context, cd_join(context, " line=", line), cd_join(context, " column=", column));
        if !starts_with_ascii(details, span_end, coordinates) { return false; }
        usize end = span_end + text.byte_length(coordinates);
        if end < text.byte_length(details) && byte_at_or_zero(details, end) != 32 { return false; }
    }
    return context.ok;
}

unsafe bool cd_cell_location(ref Sh39CD context, text line) {
    usize source = cd_find(line, ": source=0 cell=true byte=", 0);
    if source == ~cast(usize, 0) || !cd_wire_location(context, line) { return false; }
    usize column_start = source; while column_start != 0 && byte_at_or_zero(line, column_start - 1) >= 48 && byte_at_or_zero(line, column_start - 1) <= 57 { column_start = column_start - 1; }
    if column_start == source || column_start == 0 || byte_at_or_zero(line, column_start - 1) != 58 { return false; }
    usize line_end = column_start - 1; usize line_start = line_end;
    while line_start != 0 && byte_at_or_zero(line, line_start - 1) >= 48 && byte_at_or_zero(line, line_start - 1) <= 57 { line_start = line_start - 1; }
    return line_start != line_end && line_start > 1 && byte_at_or_zero(line, line_start - 1) == 58;
}

unsafe usize cd_location_continuation(ref Sh39CD context, text source, usize start, bool call) {
    text line = cd_line(context, source, start); text prefix = "help: "; if call { prefix = "called from"; }
    if starts_with_ascii(line, 0, prefix) {
        usize end = cd_line_end(source, start);
        if cd_wire_location(context, line) { return end; }
        if cd_cell_location(context, cd_line(context, source, end)) { return cd_line_end(source, end); }
    }
    if !call && cd_cell_location(context, line) { return cd_line_end(source, start); }
    return start;
}

unsafe usize cd_excerpt_end(ref Sh39CD context, text source, usize start) {
    text first = cd_line(context, source, start); usize next = cd_line_end(source, start); text second = cd_line(context, source, next);
    if !starts_with_ascii(first, 0, "  | ") || !starts_with_ascii(second, 0, "  | ") { return start; }
    usize offset = 4;
    while offset < text.byte_length(second) && (byte_at_or_zero(second, offset) == 32 || byte_at_or_zero(second, offset) == 9) { offset = offset + 1; }
    if byte_at_or_zero(second, offset) != 94 { return start; } offset = offset + 1;
    while byte_at_or_zero(second, offset) == 126 { offset = offset + 1; }
    if offset != text.byte_length(second) {
        if !starts_with_ascii(second, offset, " phase=") || !cd_diagnostic_integer(cd_slice(context, second, offset + 7, text.byte_length(second) - offset - 7)) { return start; }
    }
    return cd_line_end(source, next);
}

unsafe text cd_program_stderr(ref Sh39CD context, text source) {
    DBuffer output = d_buffer_create(text.byte_length(source) + 1); usize cursor = 0; usize scan = 0;
    while scan < text.byte_length(source) && context.ok {
        usize start = scan; scan = cd_line_end(source, scan); text header = cd_line(context, source, start);
        bool warning = cd_header_rule(context, header, true) != "";
        if !warning && cd_header_rule(context, header, false) == "" { continue; }
        usize after = scan; usize continuation = cd_location_continuation(context, source, after, false);
        bool located = cd_wire_location(context, header) || continuation != after;
        if warning {
            located = cd_warning_location(context, header);
            if !located && continuation != after { located = cd_warning_location(context, cd_line(context, source, after)); }
            if !located { continue; }
        }
        usize prefix_start = cursor;
        if warning && cursor == 0 && (start == 1 && byte_at_or_zero(source, 0) == 10 || start == 2 && starts_with_ascii(source, 0, "\r\n")) { prefix_start = start; }
        d_put(output, cd_slice(context, source, prefix_start, start - prefix_start));
        cursor = after; if continuation != after { cursor = continuation; }
        if located { cursor = cd_excerpt_end(context, source, cursor); }
        while cursor < text.byte_length(source) {
            usize end = cd_location_continuation(context, source, cursor, true);
            if end == cursor { break; } cursor = cd_excerpt_end(context, source, end);
        }
        scan = cursor;
    }
    d_put(output, cd_slice(context, source, cursor, text.byte_length(source) - cursor));
    context.ok = context.ok && output.ok; text result = cd_slice(context, d_buffer_text(output), 0, output.length); d_buffer_destroy(output); return result;
}

unsafe bool cd_expected_warnings_only(ref Sh39CD context, text source, ptr Sh39CDNode allowed) {
    usize offset = 0;
    while offset < text.byte_length(source) {
        text line = cd_line(context, source, offset); offset = cd_line_end(source, offset);
        if cd_header_rule(context, line, false) != "" { return false; }
        text warning = cd_header_rule(context, line, true); if warning != "" && !cd_has(allowed, warning) { return false; }
    }
    text remainder = cd_program_stderr(context, source); usize start = 0; usize end = text.byte_length(remainder);
    while start < end && (byte_at_or_zero(remainder, start) == 10 || byte_at_or_zero(remainder, start) == 13) { start = start + 1; }
    while end > start && (byte_at_or_zero(remainder, end - 1) == 10 || byte_at_or_zero(remainder, end - 1) == 13) { end = end - 1; }
    return context.ok && start == end;
}
