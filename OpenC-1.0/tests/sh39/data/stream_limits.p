import system.data;
import system.memory;
import system.text;
import system.io;

i32 rejection(text source, usize bytes, usize token, usize depth, i32 expected) {
    memory.Bytes input;
    status encoded = text.encode_utf8(source, out input);
    if !encoded.ok { return 2; }
    scope memory.bytes_destroy(input);
    usize length = input.length;
    usize boundary = 0;
    while boundary <= length {
        data.JsonStreamReader reader;
        status created = data.json_stream_reader(bytes, token, depth, out reader);
        if !created.ok { return 1; }
        scope data.json_stream_reader_destroy(reader);
        usize cursor = 0;
        bool final = false;
        input.length = boundary;
        while true {
            usize count;
            data.JsonEvent event;
            status read = data.json_stream_next(reader, input, cursor, final, out count, out event);
            if !read.ok {
                if read.code != expected { io.print(read.code); return 3; }
                status sticky = data.json_stream_next(reader, input, 0, true, out count, out event);
                if sticky.ok || sticky.code != 5 { return 4; }
                break;
            }
            if event.kind == 10 { return 5; }
            cursor = cursor + count;
            if event.kind == 0 { input.length = length; final = true; }
        }
        boundary = boundary + 1;
    }
    return 0;
}

i32 main() {
    text[26] invalid = {"", " ", "[", "{", "[1,]", "{\"a\":1,}", "{\"a\" 1}", "{a:1}", "[1 2]", "01", "-", "1.", "1e+", "true false", "tru", "[falsex]", "[}", "{]", "\"\\x\"", "\"\\uD800\"", "\"\\uDC00\"", "\"\\uD800\\u0041\"", "\"\\u12xz\"", "\"line\n\"", "null,", "{\"a\":}"};
    usize index = 0;
    while index < 26 {
        i32 rejected = rejection(invalid[index], 1024, 64, 8, 3);
        if rejected != 0 { io.print(index); return 10 + rejected; }
        index = index + 1;
    }
    if rejection("[[[]]]", 64, 16, 2, 2) != 0 { return 20; }
    if rejection("\"abcd\"", 64, 3, 2, 2) != 0 { return 21; }
    if rejection("\"\\uD83D\\uDE42\"", 64, 3, 2, 2) != 0 { return 22; }
    if rejection("[1,2]", 4, 16, 2, 2) != 0 { return 23; }
    memory.Bytes bad_utf8;
    status allocated = memory.allocate(4, out bad_utf8);
    if !allocated.ok { return 24; }
    scope memory.bytes_destroy(bad_utf8);
    u8[4] bad = {34,192,128,34};
    index = 0;
    while index < 4 {
        status stored = memory.set_byte(bad_utf8, index, bad[index]);
        if !stored.ok { return 25; }
        index = index + 1;
    }
    data.JsonStreamReader reader;
    status created = data.json_stream_reader(4, 4, 1, out reader);
    if !created.ok { return 26; }
    scope data.json_stream_reader_destroy(reader);
    usize count;
    data.JsonEvent event;
    status bad_read = data.json_stream_next(reader, bad_utf8, 0, true, out count, out event);
    if bad_read.ok || bad_read.code != 3 { return 27; }
    data.JsonStreamWriter writer;
    status writer_created = data.json_stream_writer(12, 8, 1, out writer);
    if !writer_created.ok { return 28; }
    scope data.json_stream_writer_destroy(writer);
    status unfinished = data.json_stream_finish(writer);
    if unfinished.ok || unfinished.code != 3 { return 29; }
    status opened = data.json_stream_write(writer, data.JsonEvent{kind = 5, value = "", boolean = false});
    if !opened.ok { return 30; }
    status nested = data.json_stream_write(writer, data.JsonEvent{kind = 6, value = "", boolean = false});
    if nested.ok || nested.code != 2 { return 31; }
    status number = data.json_stream_write(writer, data.JsonEvent{kind = 3, value = "01", boolean = false});
    if number.ok || number.code != 3 { return 32; }
    status first = data.json_stream_write(writer, data.JsonEvent{kind = 4, value = "abcd", boolean = false});
    if !first.ok { return 33; }
    status backpressure = data.json_stream_write(writer, data.JsonEvent{kind = 1, value = "", boolean = false});
    if backpressure.ok || backpressure.code != 4 { return 34; }
    if data.json_stream_written(writer) != 7 || data.json_stream_buffered(writer) != 7 { return 35; }
    text snapshot;
    status drained = data.json_stream_drain(writer, out snapshot);
    if !drained.ok { return 36; }
    status retry = data.json_stream_write(writer, data.JsonEvent{kind = 1, value = "", boolean = false});
    if !retry.ok { return 37; }
    status limit = data.json_stream_write(writer, data.JsonEvent{kind = 7, value = "", boolean = false});
    if limit.ok || limit.code != 2 { return 38; }
    if snapshot != "[\"abcd\"" || data.json_stream_written(writer) != 12 { return 39; }
    text tail;
    status tail_drained = data.json_stream_drain(writer, out tail);
    if !tail_drained.ok { return 40; }
    if tail != ",null" { return 41; }
    data.JsonStreamWriter object;
    status object_created = data.json_stream_writer(64, 8, 2, out object);
    if !object_created.ok { return 42; }
    scope data.json_stream_writer_destroy(object);
    status object_opened = data.json_stream_write(object, data.JsonEvent{kind = 6, value = "", boolean = false});
    if !object_opened.ok { return 43; }
    status no_key = data.json_stream_write(object, data.JsonEvent{kind = 1, value = "", boolean = false});
    if no_key.ok || no_key.code != 3 { return 44; }
    status key = data.json_stream_write(object, data.JsonEvent{kind = 9, value = "x", boolean = false});
    if !key.ok { return 45; }
    status no_value = data.json_stream_write(object, data.JsonEvent{kind = 8, value = "", boolean = false});
    if no_value.ok || no_value.code != 3 { return 46; }
    status value = data.json_stream_write(object, data.JsonEvent{kind = 3, value = "0", boolean = false});
    if !value.ok { return 47; }
    status closed = data.json_stream_write(object, data.JsonEvent{kind = 8, value = "", boolean = false});
    if !closed.ok { return 48; }
    status complete = data.json_stream_finish(object);
    if !complete.ok { return 49; }
    status late = data.json_stream_write(object, data.JsonEvent{kind = 1, value = "", boolean = false});
    if late.ok || late.code != 5 { return 50; }
    text output;
    status final = data.json_stream_drain(object, out output);
    if !final.ok { return 51; }
    io.println(output);
    io.println("26 malformed inputs; UTF-8, surrogate, byte/token/depth limits; atomic drain/retry");
    return 0;
}
