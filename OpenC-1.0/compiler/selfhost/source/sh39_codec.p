import system.io;
import system.text;
import system.file;
import system.process;

unsafe void sh39_content_encode_literal(text packed, ref DBuffer output) {
    text alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    usize size = sh39_content_packed_size(packed);
    if size > 262144 { output.ok = false; return; }
    d_put(output, "b64:");
    usize at = 0;
    while at < size {
        usize first = sh28_content_octet(packed, at);
        usize second = 0;
        usize third = 0;
        if at + 1 < size { second = sh28_content_octet(packed, at + 1); }
        if at + 2 < size { third = sh28_content_octet(packed, at + 2); }
        if first > 255 || second > 255 || third > 255 { output.ok = false; return; }
        d_put_byte(output, byte_at_or_zero(alphabet, first / 4));
        d_put_byte(output, byte_at_or_zero(alphabet, (first & 3) * 16 + second / 16));
        if at + 1 < size { d_put_byte(output, byte_at_or_zero(alphabet, (second & 15) * 4 + third / 64)); }
        else { d_put(output, "="); }
        if at + 2 < size { d_put_byte(output, byte_at_or_zero(alphabet, third & 63)); }
        else { d_put(output, "="); }
        at = at + 3;
    }
}

unsafe i32 sh39_literal_convert_command() {
    if process.argument_count() != 3 || !cli_has_prefix(process.argument(2), "--output=") {
        io.error("usage: openc tool literal-convert --output=EXISTING-DIRECTORY\n"); return 64;
    }
    text directory = cli_remove_prefix(process.argument(2), "--output=");
    if text.byte_length(directory) == 0 { return 64; }
    usize resource_index = 0;
    usize literal_bytes = 0;
    while resource_index < sh28_content_count() {
        text packed = sh28_content_packed(resource_index);
        DBuffer literal = d_buffer_create(text.byte_length(packed) * 2 + 16);
        sh39_content_encode_literal(packed, literal);
        if !literal.ok || sh39_content_packed_size(d_buffer_text(literal)) != sh28_content_packed_bytes(resource_index) {
            d_buffer_destroy(literal); return 1;
        }
        DBuffer decoded = d_buffer_create(sh28_content_decoded_bytes(resource_index) + 1);
        bool valid = sh28_content_decode(d_buffer_text(literal), sh28_content_decoded_bytes(resource_index), decoded);
        DBuffer digest = d_buffer_create(64);
        if valid { winmd_sha256_hex(decoded.data, decoded.length, digest); }
        valid = valid && digest.ok && d_buffer_text(digest) == sh28_content_sha256(resource_index);
        d_buffer_destroy(digest); d_buffer_destroy(decoded);
        if !valid { d_buffer_destroy(literal); return 1; }
        DBuffer path = d_buffer_create(text.byte_length(directory) + 80);
        d_put(path, directory); d_put(path, "/sh28_content_data_");
        if resource_index < 10 { d_put(path, "0"); }
        d_put_usize(path, resource_index); d_put(path, ".p");
        DBuffer source = d_buffer_create(literal.length + 128);
        d_put(source, "text sh28_content_blob_"); d_put_usize(source, resource_index);
        d_put(source, "() {\n    return \""); d_put(source, d_buffer_text(literal));
        d_put(source, "\";\n}\n");
        literal_bytes = literal_bytes + literal.length;
        d_buffer_destroy(literal);
        if !source.ok || !path.ok { d_buffer_destroy(source); d_buffer_destroy(path); return 1; }
        status written = file.write_text(d_buffer_text(path), d_buffer_text(source));
        d_buffer_destroy(source); d_buffer_destroy(path);
        if !written.ok { io.error("Could not write a converted resource unit.\n"); return 1; }
        resource_index = resource_index + 1;
    }
    io.print("{\"status\":\"PASS\",\"scope\":\"embedded-payload-transcode-only\",\"resources\":");
    io.print(resource_index); io.print(",\"literal_bytes\":"); io.print(literal_bytes); io.println("}");
    return 0;
}

usize sh39_content_base64_digit(u8 value) {
    if value >= 65 && value <= 90 { return cast(usize, value - 65); }
    if value >= 97 && value <= 122 { return cast(usize, value - 97) + 26; }
    if value >= 48 && value <= 57 { return cast(usize, value - 48) + 52; }
    if value == 43 { return 62; }
    if value == 47 { return 63; }
    return 256;
}

usize sh39_content_packed_size(text packed) {
    usize length = text.byte_length(packed);
    if starts_with_ascii(packed, 0, "a85:") || starts_with_ascii(packed, 0, "q85:") { return sh39_content_ascii85_size(packed); }
    if !starts_with_ascii(packed, 0, "b64:") {
        if length > 524288 || length % 2 != 0 { return 262145; }
        return length / 2;
    }
    usize encoded = length - 4;
    if encoded > 349528 || encoded % 4 != 0 { return 262145; }
    usize result = encoded / 4 * 3;
    usize group = 4;
    while group < length {
        usize first = sh39_content_base64_digit(byte_at_or_zero(packed, group));
        usize second = sh39_content_base64_digit(byte_at_or_zero(packed, group + 1));
        if first > 63 || second > 63 { return 262145; }
        u8 third_byte = byte_at_or_zero(packed, group + 2);
        u8 fourth_byte = byte_at_or_zero(packed, group + 3);
        if third_byte == 61 {
            if group + 4 != length || fourth_byte != 61 || (second & 15) != 0 { return 262145; }
            result = result - 2;
        } else {
            usize third = sh39_content_base64_digit(third_byte);
            if third > 63 { return 262145; }
            if fourth_byte == 61 {
                if group + 4 != length || (third & 3) != 0 { return 262145; }
                result = result - 1;
            } else if sh39_content_base64_digit(fourth_byte) > 63 { return 262145; }
        }
        group = group + 4;
    }
    return result;
}

usize sh39_content_ascii85_word(text packed, usize first) {
    usize value = 0; usize cursor = 0;
    bool safe = starts_with_ascii(packed, 0, "q85:");
    while cursor < 5 {
        u8 digit = byte_at_or_zero(packed, first + cursor);
        if safe {
            if digit < 33 || digit > 119 || digit == 34 || digit == 92 { return 4294967296; }
            if digit >= 93 { digit = digit - 1; } if digit >= 35 { digit = digit - 1; }
        } else if digit < 33 || digit > 117 { return 4294967296; }
        value = value * 85 + cast(usize, digit - 33); cursor = cursor + 1;
    }
    if value > 4294967295 { return 4294967296; } return value;
}

usize sh39_content_ascii85_size(text packed) {
    usize length = text.byte_length(packed); u8 padding = byte_at_or_zero(packed, 4);
    if length < 5 || length > 327685 || padding < 48 || padding > 51 || (length - 5) % 5 != 0 { return 262145; }
    usize size = (length - 5) / 5 * 4; usize omitted = cast(usize, padding - 48);
    if omitted > size { return 262145; }
    usize cursor = 5; usize last = 0;
    while cursor < length {
        last = sh39_content_ascii85_word(packed, cursor); if last > 4294967295 { return 262145; } cursor = cursor + 5;
    }
    if omitted != 0 && (last & ((cast(usize, 1) << (omitted * 8)) - 1)) != 0 { return 262145; }
    return size - omitted;
}

unsafe bool sh39_codec_observe(text packed, usize expected, text value, bool valid) {
    DBuffer output = d_buffer_create(expected + 1);
    bool decoded = sh28_content_decode(packed, expected, output);
    bool passed = decoded == valid;
    if valid { passed = passed && d_buffer_text(output) == value; }
    d_buffer_destroy(output);
    return passed;
}

unsafe bool sh39_ascii85_contracts(bool safe) {
    DBuffer raw = d_buffer_create(262144); DBuffer literal = d_buffer_create(327685); bool valid = true; usize scenario = 0;
    while valid && scenario < 259 {
        usize length = scenario; if scenario == 258 { length = 262144; }
        raw.length = 0; literal.length = 0; usize cursor = 0;
        while cursor < length { d_put_byte(raw, cast(u8, (cursor * 197 + 31) & 255)); cursor = cursor + 1; }
        if safe { sh39_resources_q85(literal, raw.data, raw.length); } else { sh39_resources_ascii85(literal, raw.data, raw.length); }
        valid = raw.ok && literal.ok && sh39_content_packed_size(d_buffer_text(literal)) == length && literal.length == 5 + 5 * ((length + 3) / 4);
        cursor = 0;
        while valid && cursor < length { valid = sh28_content_octet(d_buffer_text(literal), cursor) == cast(usize, cast(u8, *(raw.data + cursor))); cursor = cursor + 1; }
        scenario = scenario + 1;
    }
    text[10] malformed = {"a85:", "a85:4", "a85:1", "a85:0!!!!", "a85:0uuuuu", "a85:0 !!!!", "a85:3!!!!\"", "a85:0v!!!!", "a85:0!!!!!x", "a85:0!!!!~"};
    text[10] malformed_safe = {"q85:", "q85:4", "q85:1", "q85:0!!!!", "q85:0wwwww", "q85:0 !!!!", "q85:3!!!!#", "q85:0\"!!!!", "q85:0!!!!!x", "q85:0!!!!\\"};
    usize index = 0;
    while valid && index < 10 { text invalid = malformed[index]; if safe { invalid = malformed_safe[index]; } valid = sh39_content_packed_size(invalid) == 262145; index = index + 1; }
    d_buffer_destroy(raw); d_buffer_destroy(literal); return valid;
}

unsafe i32 sh39_codec_command() {
    if process.argument_count() != 2 { return 64; }
    bool passed = sh39_codec_observe("02616263", 3, "abc", true);
    passed = passed && sh39_codec_observe("b64:AmFiYw==", 3, "abc", true);
    passed = passed && sh39_codec_observe("b64:AGGCAQA=", 6, "aaaaaa", true);
    passed = passed && sh39_codec_observe("b64:", 0, "", true);
    passed = passed && sh39_codec_observe("b64:AB==", 1, "", false);
    passed = passed && sh39_codec_observe("b64:AAAA=", 1, "", false);
    passed = passed && sh39_codec_observe("b64:AmFiYw=A", 3, "", false);
    passed = passed && sh39_codec_observe("b64:=mFi", 3, "", false);
    passed = passed && sh39_codec_observe("b64:gAAA", 3, "", false);
    passed = passed && sh39_codec_observe("b64:gAEA", 3, "", false);
    passed = passed && sh39_codec_observe("b64:AmFiYw==", 2, "", false);
    passed = passed && sh39_codec_observe("0261626z", 3, "", false);
    passed = passed && sh39_ascii85_contracts(false) && sh39_ascii85_contracts(true);
    if !passed { io.error("Embedded literal codec checks failed.\n"); return 1; }
    io.println("{\"status\":\"PASS\",\"scope\":\"literal-codec-component\",\"cases\":12,\"ascii85_cases\":269,\"quoted_safe85_cases\":269}");
    return 0;
}
