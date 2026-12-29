import windows.foundation;
import windows.window;
import system.io;
import system.memory;
import system.process;
import system.text;

// C alias names deliberately exercise both native_runtime_name spellings.
external(c, "ocw_utf16_encode") status ocw_utf16_encode(text value, out own ptr byte data, out usize length);
external(c, "ocw_utf16_decode") status ocw_utf16_decode(ptr const byte data, usize units, out own ptr byte bytes, out usize length);
external(c, "ocw_buffer_free") void ocw_buffer_free(ptr byte data);
external(c, "ocw_text_view") unsafe text ocw_text_view(ptr byte data, usize length);

unsafe i32 roundtrip(text input, usize units) {
    foundation.Utf16 wide;
    status encoded = foundation.encode_utf16(input, out wide);
    if !encoded.ok { return 1; }
    if wide.units != units { foundation.utf16_destroy(wide); return 2; }
    if *(wide.data + units * 2) != cast(byte, 0) ||
        *(wide.data + units * 2 + 1) != cast(byte, 0) { foundation.utf16_destroy(wide); return 3; }
    foundation.OwnedText decoded;
    status converted = foundation.decode_utf16(wide, out decoded);
    foundation.utf16_destroy(wide);
    if !converted.ok { return 4; }
    bool same = foundation.view(decoded) == input;
    bool terminated = *(decoded.data + decoded.length) == cast(byte, 0);
    foundation.text_destroy(decoded);
    if !same || !terminated { return 5; }
    return 0;
}

unsafe i32 unicode_checks() {
    if roundtrip("", 0) != 0 { return 10; }
    if roundtrip("ASCII", 5) != 0 { return 11; }
    if roundtrip("Україна 世界 🙂", 13) != 0 { return 12; }
    ptr byte data = memory.alloc(16);
    scope memory.free(data);
    *(data + 0) = cast(byte, 65); *(data + 1) = cast(byte, 0); *(data + 2) = cast(byte, 66);
    if roundtrip(ocw_text_view(data, 3), 3) != 0 { return 13; }
    ptr byte output; usize length;
    *(data + 0) = cast(byte, 192); *(data + 1) = cast(byte, 175);
    status overlong = ocw_utf16_encode(ocw_text_view(data, 2), out output, out length);
    if overlong.ok { ocw_buffer_free(output); return 14; }
    *(data + 0) = cast(byte, 237); *(data + 1) = cast(byte, 160); *(data + 2) = cast(byte, 128);
    status surrogate = ocw_utf16_encode(ocw_text_view(data, 3), out output, out length);
    if surrogate.ok { ocw_buffer_free(output); return 15; }
    *(data + 0) = cast(byte, 240); *(data + 1) = cast(byte, 159);
    status truncated = ocw_utf16_encode(ocw_text_view(data, 2), out output, out length);
    if truncated.ok { ocw_buffer_free(output); return 16; }
    *(data + 0) = cast(byte, 0); *(data + 1) = cast(byte, 216);
    status lone_high = ocw_utf16_decode(data, 1, out output, out length);
    if lone_high.ok { ocw_buffer_free(output); return 17; }
    *(data + 1) = cast(byte, 220);
    status lone_low = ocw_utf16_decode(data, 1, out output, out length);
    if lone_low.ok { ocw_buffer_free(output); return 18; }
    status null_input = ocw_utf16_decode(null, 1, out output, out length);
    if null_input.ok { ocw_buffer_free(output); return 19; }
    status excessive = ocw_utf16_decode(data, 2147483648, out output, out length);
    if excessive.ok { ocw_buffer_free(output); return 20; }
    status empty = ocw_utf16_decode(null, 0, out output, out length);
    if !empty.ok { return 21; }
    bool empty_ok = length == 0 && *output == cast(byte, 0);
    ocw_buffer_free(output); ocw_buffer_free(null);
    if !empty_ok { return 22; }
    // Repeated allocation/free exercises native header ownership accounting.
    usize index = 0;
    while index < 1000 {
        if roundtrip("repeat 🙂", 9) != 0 { return 23; }
        index = index + 1;
    }
    io.println("unicode PASS"); return 0;
}

unsafe usize decimal(text value) {
    usize result = 0; usize at = 0;
    while at < text.byte_length(value) {
        result = result * 10 + cast(usize, text.byte_at_unchecked(value, at) - 48);
        at = at + 1;
    }
    return result;
}

unsafe i32 main() {
    i32 unicode = unicode_checks(); if unicode != 0 { return unicode; }
    foundation.OwnedText message;
    status formatted = foundation.format_error(2, out message);
    if !formatted.ok { return 30; }
    if message.length == 0 { foundation.text_destroy(message); return 31; }
    u8 last = text.byte_at_unchecked(foundation.view(message), message.length - 1);
    if last == 10 || last == 13 { foundation.text_destroy(message); return 32; }
    io.print("error="); io.println(foundation.view(message));
    foundation.text_destroy(message);
    status unknown = foundation.format_error(4294967295, out message);
    if unknown.ok { foundation.text_destroy(message); return 33; }
    // Bad UTF-16 sets an actual thread-local Windows error before last_error.
    ptr byte bad = memory.alloc(2); *bad = cast(byte, 0); *(bad + 1) = cast(byte, 216);
    ptr byte ignored; usize ignored_length;
    status failure = ocw_utf16_decode(bad, 1, out ignored, out ignored_length);
    u32 saved_error = foundation.last_error();
    memory.free(bad);
    if failure.ok || saved_error != 1113 { return 34; }
    window.Window desktop;
    status got = window.desktop(out desktop);
    if !got.ok || !window.valid(desktop) { return 40; }
    window.Window invalid = window.Window{ value = 0 };
    if window.valid(invalid) { return 41; }
    foundation.OwnedText title;
    status invalid_title = window.title(invalid, out title);
    if invalid_title.ok { foundation.text_destroy(title); return 42; }
    window.Window owned = window.Window{ value = decimal(process.argument(0)) };
    if !window.valid(owned) { return 43; }
    status title_read = window.title(owned, out title);
    if !title_read.ok { return 44; }
    bool equal = foundation.view(title) == process.argument(1);
    if process.argument(1) == "--long" {
        equal = title.length == 32760;
        usize at = 0;
        while at < title.length {
            if text.byte_at_unchecked(foundation.view(title), at) != 88 { equal = false; }
            at = at + 1;
        }
    }
    io.print("title="); io.println(foundation.view(title));
    foundation.text_destroy(title);
    if !equal { return 45; }
    io.println("SH28-WINDOWS-NATIVE PASS"); return 0;
}
