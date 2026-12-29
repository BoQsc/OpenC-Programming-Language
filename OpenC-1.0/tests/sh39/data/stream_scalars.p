import system.data;
import system.memory;
import system.text;
import system.io;

i32 scalar(text source, usize kind, text expected, bool boolean) {
    memory.Bytes input;
    status encoded = text.encode_utf8(source, out input);
    if !encoded.ok { return 1; }
    scope memory.bytes_destroy(input);
    data.JsonStreamReader reader;
    status created = data.json_stream_reader(input.length, 64, 1, out reader);
    if !created.ok { return 2; }
    scope data.json_stream_reader_destroy(reader);
    usize consumed;
    data.JsonEvent event;
    status invalid_start = data.json_stream_next(reader, input, input.length + 1, true, out consumed, out event);
    if invalid_start.ok || invalid_start.code != 6 { return 3; }
    status read = data.json_stream_next(reader, input, 0, true, out consumed, out event);
    if !read.ok { return 4; }
    if event.kind != kind || event.value != expected || event.boolean != boolean { return 5; }
    usize cursor = consumed;
    status ended = data.json_stream_next(reader, input, cursor, true, out consumed, out event);
    if !ended.ok { return 6; }
    if event.kind != 10 || !data.json_stream_ended(reader) { return 7; }
    status again = data.json_stream_next(reader, input, input.length, true, out consumed, out event);
    if !again.ok { return 8; }
    if event.kind != 10 || consumed != 0 { return 9; }
    status late = data.json_stream_next(reader, input, 0, true, out consumed, out event);
    if late.ok || late.code != 5 { return 10; }
    return 0;
}

i32 main() {
    if scalar("\"\"", 4, "", false) != 0 { return 1; }
    if scalar("null", 1, "", false) != 0 { return 2; }
    if scalar("true", 2, "", true) != 0 { return 3; }
    if scalar("false", 2, "", false) != 0 { return 4; }
    if scalar("-0", 3, "-0", false) != 0 { return 5; }
    if scalar("1.2300e-004", 3, "1.2300e-004", false) != 0 { return 6; }
    if scalar("\"é🙂\\b\\f\\r\\t\\/\\\\\\\"\"", 4, "é🙂\u{8}\u{c}\r\t/\\\"", false) != 0 { return 7; }
    memory.Bytes unicode;
    status encoded = text.encode_utf8("\"\\u0000\\u007f\\u0080\\u07ff\\u0800\\uffff\\udbff\\udfff\"", out unicode);
    if !encoded.ok { return 8; }
    scope memory.bytes_destroy(unicode);
    data.JsonStreamReader reader;
    status created = data.json_stream_reader(64, 32, 1, out reader);
    if !created.ok { return 9; }
    scope data.json_stream_reader_destroy(reader);
    usize consumed;
    data.JsonEvent event;
    status read = data.json_stream_next(reader, unicode, 0, true, out consumed, out event);
    if !read.ok { return 10; }
    if event.kind != 4 || text.length(event.value) != 7 { return 11; }
    u32[7] expected = {0,127,128,2047,2048,65535,1114111};
    usize index = 0;
    while index < 7 {
        u32 value;
        status selected = text.scalar_at(event.value, index, out value);
        if !selected.ok { return 12; }
        if value != expected[index] { return 13; }
        index = index + 1;
    }
    data.JsonStreamReader bad_reader;
    status depth_zero = data.json_stream_reader(1, 1, 0, out bad_reader);
    if depth_zero.ok { data.json_stream_reader_destroy(bad_reader); return 14; }
    data.JsonStreamReader too_deep;
    status depth_over = data.json_stream_reader(1, 1, 129, out too_deep);
    if depth_over.ok { data.json_stream_reader_destroy(too_deep); return 15; }
    data.JsonStreamReader too_big;
    status byte_over = data.json_stream_reader(1073741825, 1, 1, out too_big);
    if byte_over.ok { data.json_stream_reader_destroy(too_big); return 16; }
    data.JsonStreamReader too_long;
    status token_over = data.json_stream_reader(64, 1048577, 1, out too_long);
    if token_over.ok { data.json_stream_reader_destroy(too_long); return 17; }
    data.JsonStreamWriter too_small;
    status buffer_under = data.json_stream_writer(64, 1, 1, out too_small);
    if buffer_under.ok { data.json_stream_writer_destroy(too_small); return 18; }
    data.JsonStreamWriter too_large;
    status buffer_over = data.json_stream_writer(64, 1048577, 1, out too_large);
    if buffer_over.ok { data.json_stream_writer_destroy(too_large); return 19; }
    data.JsonStreamWriter writer;
    status writer_created = data.json_stream_writer(2, 2, 1, out writer);
    if !writer_created.ok { return 20; }
    scope data.json_stream_writer_destroy(writer);
    status invalid_kind = data.json_stream_write(writer, data.JsonEvent{kind = 0, value = "", boolean = false});
    if invalid_kind.ok || invalid_kind.code != 3 { return 21; }
    status opened = data.json_stream_write(writer, data.JsonEvent{kind = 5, value = "", boolean = false});
    if !opened.ok { return 22; }
    status oversized = data.json_stream_write(writer, data.JsonEvent{kind = 4, value = "x", boolean = false});
    if oversized.ok || oversized.code != 2 { return 23; }
    status closed = data.json_stream_write(writer, data.JsonEvent{kind = 7, value = "", boolean = false});
    if !closed.ok { return 24; }
    status finished = data.json_stream_finish(writer);
    if !finished.ok { return 25; }
    status twice = data.json_stream_finish(writer);
    if twice.ok || twice.code != 5 { return 26; }
    text output;
    status drained = data.json_stream_drain(writer, out output);
    if !drained.ok { return 27; }
    if output != "[]" { return 28; }
    memory.Bytes empty;
    status empty_drained = data.json_stream_drain_bytes(writer, out empty);
    if !empty_drained.ok { return 29; }
    scope memory.bytes_destroy(empty);
    if empty.length != 0 { return 30; }
    io.println("scalar roots; Unicode boundary scalars; exact limits; terminal states preserved");
    return 0;
}
