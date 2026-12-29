import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh39ReleaseCaseFold { text data; ptr byte rows; usize count; bool ok; }

unsafe usize sh39_release_utf8_scalar(text value, ref usize cursor) {
    usize first = byte_at_or_zero(value, cursor); cursor = cursor + 1;
    if first < 128 { return first; }
    usize count = 1; usize scalar = first & 31;
    if first >= 240 { count = 3; scalar = first & 7; }
    else if first >= 224 { count = 2; scalar = first & 15; }
    while count != 0 { scalar = scalar * 64 + (byte_at_or_zero(value, cursor) & 63); cursor = cursor + 1; count = count - 1; }
    return scalar;
}

unsafe Sh39ReleaseCaseFold sh39_release_casefold_create() {
    ptr byte rows = memory.alloc(38040);
    Sh39ReleaseCaseFold fold = Sh39ReleaseCaseFold{data = sh39_release_casefold_data(), own rows = rows, count = 0, ok = false};
    if fold.rows == null { return fold; }
    usize cursor = 0; usize previous = 0;
    while cursor < text.byte_length(fold.data) {
        usize scalar = sh39_release_utf8_scalar(fold.data, cursor); usize start = cursor;
        while cursor < text.byte_length(fold.data) && byte_at_or_zero(fold.data, cursor) != 0 { cursor = cursor + 1; }
        if fold.count >= 1585 || scalar <= previous || cursor == text.byte_length(fold.data) || cursor == start { return fold; }
        write_usize(fold.rows, fold.count * 24, scalar); write_usize(fold.rows, fold.count * 24 + 8, start); write_usize(fold.rows, fold.count * 24 + 16, cursor - start);
        fold.count = fold.count + 1; previous = scalar; cursor = cursor + 1;
    }
    fold.ok = fold.count == 1585; return fold;
}

unsafe bool sh39_release_casefold(text value, ref const Sh39ReleaseCaseFold fold, ref DBuffer output) {
    output.length = 0; if !fold.ok || !sh28_utf8_valid(value) { return false; } usize cursor = 0;
    while cursor < text.byte_length(value) {
        usize scalar = sh39_release_utf8_scalar(value, cursor); usize first = 0; usize last = fold.count;
        while first < last { usize middle = first + (last - first) / 2; if read_usize(fold.rows, middle * 24) < scalar { first = middle + 1; } else { last = middle; } }
        if first < fold.count && read_usize(fold.rows, first * 24) == scalar {
            d_put(output, sh39_library_slice(fold.data, read_usize(fold.rows, first * 24 + 8), read_usize(fold.rows, first * 24 + 16)));
        } else if !lsp_put_utf8(output, scalar) { return false; }
    }
    return output.ok;
}

unsafe i32 sh39_release_casefold_generate_command() {
    if process.argument_count() != 4 { io.error("usage: openc tool release-casefold-generate CaseFolding-17.0.0.txt FRESH_OUTPUT.p\n"); return 64; }
    DBuffer input = sh39_library_read(process.argument(2), 131072); DBuffer output = d_buffer_create(131072);
    ptr byte input_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(input_owner);
    ptr byte output_owner = reinterpret(ptr byte, &output); scope d_buffer_destroy_owner(output_owner);
    DBuffer input_hash = d_buffer_create(65); ptr byte hash_owner = reinterpret(ptr byte, &input_hash); scope d_buffer_destroy_owner(hash_owner);
    if input.ok { winmd_sha256_hex(input.data, input.length, input_hash); }
    text data = d_buffer_text(input); if !input.ok || !input_hash.ok || d_buffer_text(input_hash) != "ff8d8fefbf123574205085d6714c36149eb946d717a0c585c27f0f4ef58c4183" || !cli_has_prefix(data, "# CaseFolding-17.0.0.txt\n") { return 1; }
    NativeCursor cursor = NativeCursor{value = 0}; usize count = 0; usize previous = 0;
    d_put(output, "text sh39_release_casefold_data() {\n    return \"");
    while cursor.value < input.length {
        TextSpan span = native_next_line(data, cursor); text line = project_slice(data, span.start, span.length);
        usize end = 0; while end < text.byte_length(line) && byte_at_or_zero(line, end) != 59 { end = end + 1; }
        if end < text.byte_length(line) && end + 3 < text.byte_length(line) && (byte_at_or_zero(line, end + 2) == 67 || byte_at_or_zero(line, end + 2) == 70) {
            usize scalar = 0; usize digit = 0;
            while digit < end { if !is_hex_digit(byte_at_or_zero(line, digit)) { return 1; } scalar = scalar * 16 + hex_value(byte_at_or_zero(line, digit)); digit = digit + 1; }
            if scalar <= previous || scalar > 1114111 { return 1; } previous = scalar;
            d_put(output, "\\u{"); d_put(output, project_slice(line, 0, end)); d_put_byte(output, 125);
            usize mapping = end + 5; usize mappings = 0;
            while mapping < text.byte_length(line) && byte_at_or_zero(line, mapping) != 59 {
                if byte_at_or_zero(line, mapping) == 32 { mapping = mapping + 1; }
                else {
                    usize start = mapping;
                    while mapping < text.byte_length(line) && is_hex_digit(byte_at_or_zero(line, mapping)) { mapping = mapping + 1; }
                    if start == mapping || mapping - start > 6 { return 1; }
                    d_put(output, "\\u{"); d_put(output, project_slice(line, start, mapping - start)); d_put_byte(output, 125); mappings = mappings + 1;
                }
            }
            if mappings == 0 || mappings > 3 { return 1; } d_put(output, "\\0"); count = count + 1;
        }
    }
    d_put(output, "\";\n}\n");
    if count != 1585 || !output.ok || !sh39_write_new(process.argument(3), d_buffer_text(output)) { return 1; }
    io.println("Unicode 17.0.0 default full case-fold table: 1585 mappings"); return 0;
}
