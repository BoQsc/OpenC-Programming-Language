import system.data;
import system.utility;
import system.memory;
import system.text;
import system.io;

status consume(ref data.JsonStreamReader reader, ref const memory.Bytes chunk, usize start, bool final, ref usize events) {
    usize cursor = start;
    while true {
        usize count;
        data.JsonEvent event;
        status read = data.json_stream_next(reader, chunk, cursor, final, out count, out event);
        if !read.ok { return read; }
        cursor = cursor + count;
        if event.kind == 0 { if cursor != chunk.length { return status{code = 99}; } return status{code = 0}; }
        if event.kind == 10 { return status{code = 0}; }
        events = events + 1;
    }
    return status{code = 99};
}

i32 splits() {
    text source = "{\"s\":\"A\\n\\uD83D\\uDE42世界\",\"n\":-0.12300E+004,\"a\":[true,null,false,{},[]]}";
    memory.Bytes input;
    status encoded = text.encode_utf8(source, out input);
    if !encoded.ok { return 1; }
    scope memory.bytes_destroy(input);
    usize length = input.length;
    usize boundary = 0;
    while boundary <= length {
        data.JsonStreamReader reader;
        status created = data.json_stream_reader(1024, 64, 8, out reader);
        if !created.ok { return 2; }
        scope data.json_stream_reader_destroy(reader);
        usize events = 0;
        input.length = boundary;
        status first = consume(reader, input, 0, false, events);
        if !first.ok { return 3; }
        input.length = length;
        status second = consume(reader, input, boundary, true, events);
        if !second.ok { return 4; }
        if events != 16 || !data.json_stream_ended(reader) { io.print(events); return 5; }
        boundary = boundary + 1;
    }
    data.JsonStreamReader single_reader;
    status single_created = data.json_stream_reader(1024, 64, 8, out single_reader);
    if !single_created.ok { return 6; }
    scope data.json_stream_reader_destroy(single_reader);
    memory.Bytes single;
    status allocated = memory.allocate(1, out single);
    if !allocated.ok { return 7; }
    scope memory.bytes_destroy(single);
    usize index = 0;
    usize single_events = 0;
    while index < length {
        u8 character;
        status selected = memory.byte_at(input, index, out character);
        if !selected.ok { return 8; }
        status stored = memory.set_byte(single, 0, character);
        if !stored.ok { return 9; }
        status read = consume(single_reader, single, 0, index + 1 == length, single_events);
        if !read.ok { return 10; }
        index = index + 1;
    }
    if single_events != 16 || !data.json_stream_ended(single_reader) { return 11; }
    data.JsonStreamReader replay;
    status replay_created = data.json_stream_reader(1024, 64, 8, out replay);
    if !replay_created.ok { return 12; }
    scope data.json_stream_reader_destroy(replay);
    data.JsonStreamWriter writer;
    status writer_created = data.json_stream_writer(1024, 512, 8, out writer);
    if !writer_created.ok { return 13; }
    scope data.json_stream_writer_destroy(writer);
    index = 0;
    while true {
        usize count;
        data.JsonEvent event;
        status read = data.json_stream_next(replay, input, index, true, out count, out event);
        if !read.ok { return 14; }
        index = index + count;
        if event.kind == 10 { break; }
        status written = data.json_stream_write(writer, event);
        if !written.ok { return 15; }
    }
    status finished = data.json_stream_finish(writer);
    if !finished.ok { return 16; }
    text output;
    status drained = data.json_stream_drain(writer, out output);
    if !drained.ok { return 17; }
    if output != "{\"s\":\"A\\u000a🙂世界\",\"n\":-0.12300E+004,\"a\":[true,null,false,{},[]]}" { return 18; }
    io.println(output);
    io.println("all two-chunk splits and one-byte chunks preserved");
    return 0;
}

status drain(ref data.JsonStreamWriter writer, ref data.JsonStreamReader reader, ref utility.Sha256 hash, bool final, ref usize events) {
    memory.Bytes bytes;
    status drained = data.json_stream_drain_bytes(writer, out bytes);
    if !drained.ok { return drained; }
    scope memory.bytes_destroy(bytes);
    status updated = utility.sha256_update(hash, bytes, 0, bytes.length);
    if !updated.ok { return updated; }
    return consume(reader, bytes, 0, final, events);
}

status emit(ref data.JsonStreamWriter writer, ref data.JsonStreamReader reader, ref utility.Sha256 hash, data.JsonEvent event, ref usize events) {
    status written = data.json_stream_write(writer, event);
    if written.ok { return written; }
    if written.code != 4 { return written; }
    status flushed = drain(writer, reader, hash, false, events);
    if !flushed.ok { return flushed; }
    return data.json_stream_write(writer, event);
}

i32 main() {
    i32 split_test = splits();
    if split_test != 0 { return split_test; }
    data.JsonStreamWriter writer;
    status writer_created = data.json_stream_writer(2000000, 257, 2, out writer);
    if !writer_created.ok { return 20; }
    scope data.json_stream_writer_destroy(writer);
    data.JsonStreamReader reader;
    status reader_created = data.json_stream_reader(2000000, 64, 2, out reader);
    if !reader_created.ok { return 21; }
    scope data.json_stream_reader_destroy(reader);
    utility.Sha256 hash;
    status hash_created = utility.sha256_begin(2000000, out hash);
    if !hash_created.ok { return 22; }
    scope utility.sha256_destroy(hash);
    usize events = 0;
    status opened = emit(writer, reader, hash, data.JsonEvent{kind = 5, value = "", boolean = false}, events);
    if !opened.ok { return 23; }
    usize index = 0;
    while index < 20000 {
        status written = emit(writer, reader, hash, data.JsonEvent{kind = 4, value = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", boolean = false}, events);
        if !written.ok { io.print(written.code); return 24; }
        index = index + 1;
    }
    status closed = emit(writer, reader, hash, data.JsonEvent{kind = 7, value = "", boolean = false}, events);
    if !closed.ok { return 25; }
    status finished = data.json_stream_finish(writer);
    if !finished.ok { return 26; }
    status flushed = drain(writer, reader, hash, true, events);
    if !flushed.ok { return 27; }
    if events != 20002 || data.json_stream_written(writer) != 1340001 || data.json_stream_consumed(reader) != 1340001 || !data.json_stream_ended(reader) { return 28; }
    memory.Bytes digest;
    status hashed = utility.sha256_finish(hash, out digest);
    if !hashed.ok { return 29; }
    scope memory.bytes_destroy(digest);
    text hex;
    status formatted = utility.hex_encode(digest, out hex);
    if !formatted.ok { return 30; }
    io.println("stream: 1340001 bytes; 20002 events; 257-byte output buffer");
    io.println(hex);
    return 0;
}
