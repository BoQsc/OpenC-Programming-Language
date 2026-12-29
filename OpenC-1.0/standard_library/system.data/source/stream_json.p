import system.memory;
import system.text;

export struct JsonEvent {
    usize kind;
    text value;
    bool boolean;
}

export resource JsonStreamReader {
    memory.Bytes buffer;
    usize token_limit;
    usize depth_limit;
    usize depth;
    usize used;
    usize total;
    usize byte_limit;
    usize mode;
    usize digits;
    u32 unit;
    u32 high;
    bool key;
    bool root;
    bool failed;
    bool finished;
}

export status json_stream_reader(usize byte_limit, usize token_limit, usize depth_limit, out JsonStreamReader result) {
    if byte_limit > 1073741824 || token_limit > 1048576 || depth_limit == 0 || depth_limit > 128 { return status{code = 2}; }
    memory.Bytes buffer;
    status allocated = memory.allocate(token_limit + depth_limit * 8, out buffer);
    if !allocated.ok { return allocated; }
    result = JsonStreamReader{own buffer = buffer, token_limit = token_limit, depth_limit = depth_limit,
        depth = 0, used = 0, total = 0, byte_limit = byte_limit, mode = 0, digits = 0,
        unit = 0, high = 0, key = false, root = false, failed = false, finished = false};
    return status{code = 0};
}

export void json_stream_reader_destroy(own JsonStreamReader value) { memory.bytes_destroy(value.buffer); }
export usize json_stream_consumed(ref const JsonStreamReader value) { return value.total; }
export bool json_stream_ended(ref const JsonStreamReader value) { return value.finished; }

usize stream_state(ref const JsonStreamReader reader) {
    return load_word(reader.buffer, reader.token_limit + (reader.depth - 1) * 8);
}

void stream_state_set(ref JsonStreamReader reader, usize state) {
    store_word(reader.buffer, reader.token_limit + (reader.depth - 1) * 8, state);
}

bool stream_value_allowed(ref const JsonStreamReader reader) {
    if reader.depth == 0 { return !reader.root; }
    usize state = stream_state(reader);
    return state == 2 || state == 5 || state == 7;
}

void stream_accept_value(ref JsonStreamReader reader) {
    if reader.depth == 0 { reader.root = true; }
    else {
        usize state = stream_state(reader);
        if state == 2 { stream_state_set(reader, 3); }
        else { stream_state_set(reader, 6); }
    }
}

bool stream_space(u8 character) { return character == 32 || character == 9 || character == 10 || character == 13; }
bool stream_delimiter(u8 character) { return stream_space(character) || character == 44 || character == 93 || character == 125; }

status stream_put(ref JsonStreamReader reader, u8 character) {
    if reader.used == reader.token_limit { return status{code = 2}; }
    store_byte(reader.buffer, reader.used, character);
    reader.used = reader.used + 1;
    return status{code = 0};
}

status stream_scalar(ref JsonStreamReader reader, u32 scalar) {
    usize count = 1;
    if scalar >= 65536 { count = 4; }
    else if scalar >= 2048 { count = 3; }
    else if scalar >= 128 { count = 2; }
    if count > reader.token_limit - reader.used { return status{code = 2}; }
    usize offset = reader.used;
    if count == 1 { store_byte(reader.buffer, offset, cast(u8, scalar)); }
    else {
        u32 prefix = 192;
        if count == 3 { prefix = 224; }
        if count == 4 { prefix = 240; }
        store_byte(reader.buffer, offset, cast(u8, prefix | (scalar >> cast(u32, (count - 1) * 6))));
        usize index = 1;
        while index < count {
            store_byte(reader.buffer, offset + index, cast(u8, cast(u32, 128) | ((scalar >> cast(u32, (count - index - 1) * 6)) & 63)));
            index = index + 1;
        }
    }
    reader.used = reader.used + count;
    return status{code = 0};
}

status stream_token(ref JsonStreamReader reader, out JsonEvent result) {
    text value;
    status decoded = range_text(reader.buffer, 0, reader.used, out value);
    if !decoded.ok { return status{code = 3}; }
    usize kind = 4;
    bool boolean = false;
    if reader.mode == 6 {
        status valid = valid_number(value);
        if !valid.ok { return status{code = 3}; }
        kind = 3;
    } else if reader.mode == 7 {
        if value == "null" { kind = 1; }
        else if value == "true" { kind = 2; boolean = true; }
        else if value == "false" { kind = 2; }
        else { return status{code = 3}; }
        value = "";
    } else if reader.key { kind = 9; }
    if kind == 9 { stream_state_set(reader, 1); }
    else { stream_accept_value(reader); }
    reader.mode = 0;
    reader.used = 0;
    reader.key = false;
    result = JsonEvent{kind = kind, value = value, boolean = boolean};
    return status{code = 0};
}

status stream_next(ref JsonStreamReader reader, ref const memory.Bytes chunk, usize start, bool final,
    out usize consumed, out JsonEvent result) {
    usize cursor = start;
    while true {
        if reader.mode == 6 || reader.mode == 7 {
            if cursor == chunk.length || stream_delimiter(load_byte(chunk, cursor)) {
                if cursor < chunk.length || final {
                    JsonEvent event;
                    status token = stream_token(reader, out event);
                    if !token.ok { return token; }
                    consumed = cursor - start;
                    result = event;
                    return status{code = 0};
                }
            } else {
                status added = stream_put(reader, load_byte(chunk, cursor));
                if !added.ok { return added; }
                cursor = cursor + 1;
                continue;
            }
        }
        if cursor == chunk.length {
            if final {
                if reader.mode != 0 || reader.depth != 0 || !reader.root { return status{code = 3}; }
                reader.finished = true;
                consumed = cursor - start;
                result = JsonEvent{kind = 10, value = "", boolean = false};
                return status{code = 0};
            }
            consumed = cursor - start;
            result = JsonEvent{kind = 0, value = "", boolean = false};
            return status{code = 0};
        }
        u8 character = load_byte(chunk, cursor);
        cursor = cursor + 1;
        if reader.mode == 1 {
            if character == 34 {
                JsonEvent event;
                status token = stream_token(reader, out event);
                if !token.ok { return token; }
                consumed = cursor - start;
                result = event;
                return status{code = 0};
            }
            if character < 32 { return status{code = 3}; }
            if character == 92 { reader.mode = 2; }
            else {
                status added = stream_put(reader, character);
                if !added.ok { return added; }
            }
            continue;
        }
        if reader.mode == 2 {
            if character == 117 { reader.mode = 3; reader.digits = 0; reader.unit = 0; }
            else {
                u8 decoded = character;
                if character == 98 { decoded = 8; }
                else if character == 102 { decoded = 12; }
                else if character == 110 { decoded = 10; }
                else if character == 114 { decoded = 13; }
                else if character == 116 { decoded = 9; }
                else if character != 34 && character != 92 && character != 47 { return status{code = 3}; }
                status added = stream_put(reader, decoded);
                if !added.ok { return added; }
                reader.mode = 1;
            }
            continue;
        }
        if reader.mode == 3 {
            u32 digit = 0;
            if character >= 48 && character <= 57 { digit = cast(u32, character - 48); }
            else if character >= 65 && character <= 70 { digit = cast(u32, character - 65) + 10; }
            else if character >= 97 && character <= 102 { digit = cast(u32, character - 97) + 10; }
            else { return status{code = 3}; }
            reader.unit = reader.unit * 16 + digit;
            reader.digits = reader.digits + 1;
            if reader.digits == 4 {
                u32 scalar = reader.unit;
                if reader.high != 0 {
                    if scalar < 56320 || scalar > 57343 { return status{code = 3}; }
                    scalar = 65536 + (reader.high - 55296) * 1024 + scalar - 56320;
                    reader.high = 0;
                } else if scalar >= 55296 && scalar <= 56319 {
                    reader.high = scalar;
                    reader.mode = 4;
                    continue;
                } else if scalar >= 56320 && scalar <= 57343 { return status{code = 3}; }
                status added = stream_scalar(reader, scalar);
                if !added.ok { return added; }
                reader.mode = 1;
            }
            continue;
        }
        if reader.mode == 4 {
            if character != 92 { return status{code = 3}; }
            reader.mode = 5;
            continue;
        }
        if reader.mode == 5 {
            if character != 117 { return status{code = 3}; }
            reader.mode = 3; reader.unit = 0; reader.digits = 0;
            continue;
        }
        if stream_space(character) { continue; }
        usize state = 0;
        if reader.depth != 0 { state = stream_state(reader); }
        if character == 93 || character == 125 {
            if reader.depth == 0 { return status{code = 3}; }
            usize kind = 7;
            if character == 125 {
                if state != 0 && state != 3 { return status{code = 3}; }
                kind = 8;
            } else if state != 5 && state != 6 { return status{code = 3}; }
            reader.depth = reader.depth - 1;
            consumed = cursor - start;
            result = JsonEvent{kind = kind, value = "", boolean = false};
            return status{code = 0};
        }
        if character == 58 {
            if reader.depth == 0 || state != 1 { return status{code = 3}; }
            stream_state_set(reader, 2);
            continue;
        }
        if character == 44 {
            if reader.depth == 0 || (state != 3 && state != 6) { return status{code = 3}; }
            usize next = 4;
            if state == 6 { next = 7; }
            stream_state_set(reader, next);
            continue;
        }
        reader.key = reader.depth != 0 && (state == 0 || state == 4);
        if reader.key {
            if character != 34 { return status{code = 3}; }
        } else if !stream_value_allowed(reader) { return status{code = 3}; }
        if character == 34 { reader.mode = 1; reader.used = 0; continue; }
        if character == 91 || character == 123 {
            if reader.depth == reader.depth_limit { return status{code = 2}; }
            stream_accept_value(reader);
            reader.depth = reader.depth + 1;
            usize next = 5;
            usize kind = 5;
            if character == 123 { next = 0; kind = 6; }
            stream_state_set(reader, next);
            consumed = cursor - start;
            result = JsonEvent{kind = kind, value = "", boolean = false};
            return status{code = 0};
        }
        if character == 45 || is_digit(character) { reader.mode = 6; }
        else if character == 116 || character == 102 || character == 110 { reader.mode = 7; }
        else { return status{code = 3}; }
        reader.used = 0;
        status started = stream_put(reader, character);
        if !started.ok { return started; }
    }
    return status{code = 3};
}

export status json_stream_next(ref JsonStreamReader reader, ref const memory.Bytes chunk, usize start, bool final,
    out usize consumed, out JsonEvent result) {
    if reader.failed { return status{code = 5}; }
    if start > chunk.length { return status{code = 6}; }
    if reader.finished {
        if start != chunk.length { return status{code = 5}; }
        consumed = 0; result = JsonEvent{kind = 10, value = "", boolean = false};
        return status{code = 0};
    }
    if chunk.length - start > reader.byte_limit - reader.total { reader.failed = true; return status{code = 2}; }
    usize count;
    JsonEvent event;
    status read = stream_next(reader, chunk, start, final, out count, out event);
    if !read.ok { reader.failed = true; return read; }
    reader.total = reader.total + count;
    consumed = count; result = event;
    return status{code = 0};
}

export resource JsonStreamWriter {
    memory.Bytes buffer;
    usize capacity;
    usize used;
    usize total;
    usize byte_limit;
    usize depth;
    usize depth_limit;
    bool root;
    bool finished;
}

export status json_stream_writer(usize byte_limit, usize buffer_bytes, usize depth_limit, out JsonStreamWriter result) {
    if byte_limit > 1073741824 || buffer_bytes < 2 || buffer_bytes > 1048576 || depth_limit == 0 || depth_limit > 128 { return status{code = 2}; }
    memory.Bytes buffer;
    status allocated = memory.allocate(buffer_bytes + depth_limit * 8, out buffer);
    if !allocated.ok { return allocated; }
    result = JsonStreamWriter{own buffer = buffer, capacity = buffer_bytes, used = 0, total = 0,
        byte_limit = byte_limit, depth = 0, depth_limit = depth_limit, root = false, finished = false};
    return status{code = 0};
}

export void json_stream_writer_destroy(own JsonStreamWriter value) { memory.bytes_destroy(value.buffer); }
export usize json_stream_buffered(ref const JsonStreamWriter value) { return value.used; }
export usize json_stream_written(ref const JsonStreamWriter value) { return value.total; }

void stream_write_byte(ref JsonStreamWriter writer, u8 character) {
    store_byte(writer.buffer, writer.used, character);
    writer.used = writer.used + 1;
}

void stream_write_text(ref JsonStreamWriter writer, text value) {
    usize index = 0;
    while index < text.byte_length(value) {
        u8 character;
        status read = text.byte_at(value, index, out character);
        if !read.ok { return; }
        stream_write_byte(writer, character);
        index = index + 1;
    }
}

usize stream_quoted_size(text value) {
    usize count = 2;
    usize index = 0;
    while index < text.byte_length(value) {
        u8 character;
        status read = text.byte_at(value, index, out character);
        if !read.ok { return 6291458; }
        usize added = 1;
        if character < 32 { added = 6; }
        else if character == 34 || character == 92 { added = 2; }
        count = count + added;
        index = index + 1;
    }
    return count;
}

void stream_write_quoted(ref JsonStreamWriter writer, text value) {
    stream_write_byte(writer, 34);
    usize index = 0;
    while index < text.byte_length(value) {
        u8 character;
        status read = text.byte_at(value, index, out character);
        if !read.ok { return; }
        if character == 34 || character == 92 { stream_write_byte(writer, 92); }
        else if character < 32 {
            stream_write_text(writer, "\\u00");
            stream_write_byte(writer, hex_digit(character >> 4));
            character = hex_digit(character & 15);
        }
        stream_write_byte(writer, character);
        index = index + 1;
    }
    stream_write_byte(writer, 34);
}

export status json_stream_write(ref JsonStreamWriter writer, JsonEvent event) {
    if writer.finished { return status{code = 5}; }
    usize kind = event.kind;
    if kind < 1 || kind > 9 { return status{code = 3}; }
    if text.byte_length(event.value) > 1048576 { return status{code = 2}; }
    usize state = 0;
    if writer.depth != 0 { state = load_word(writer.buffer, writer.capacity + (writer.depth - 1) * 8); }
    bool comma = false;
    if kind == 9 {
        if writer.depth == 0 || (state != 0 && state != 3) { return status{code = 3}; }
        comma = state == 3;
    } else if kind == 7 || kind == 8 {
        if writer.depth == 0 { return status{code = 3}; }
        if kind == 7 { if state != 5 && state != 6 { return status{code = 3}; } }
        else if state != 0 && state != 3 { return status{code = 3}; }
    } else {
        if writer.depth == 0 { if writer.root { return status{code = 3}; } }
        else if state != 2 && state != 5 && state != 6 { return status{code = 3}; }
        comma = writer.depth != 0 && state == 6;
        if (kind == 5 || kind == 6) && writer.depth == writer.depth_limit { return status{code = 2}; }
    }
    usize required = 1;
    if kind == 1 { required = 4; }
    if kind == 2 { required = 5; if event.boolean { required = 4; } }
    if kind == 3 {
        status valid = valid_number(event.value);
        if !valid.ok { return status{code = 3}; }
        required = text.byte_length(event.value);
    }
    if kind == 4 || kind == 9 { required = stream_quoted_size(event.value); }
    if kind == 9 { required = required + 1; }
    if comma { required = required + 1; }
    if required > writer.capacity || required > writer.byte_limit - writer.total { return status{code = 2}; }
    if required > writer.capacity - writer.used { return status{code = 4}; }
    if comma { stream_write_byte(writer, 44); }
    if kind == 1 { stream_write_text(writer, "null"); }
    else if kind == 2 {
        if event.boolean { stream_write_text(writer, "true"); }
        else { stream_write_text(writer, "false"); }
    } else if kind == 3 { stream_write_text(writer, event.value); }
    else if kind == 4 || kind == 9 {
        stream_write_quoted(writer, event.value);
        if kind == 9 { stream_write_byte(writer, 58); }
    } else if kind == 5 { stream_write_byte(writer, 91); }
    else if kind == 6 { stream_write_byte(writer, 123); }
    else if kind == 7 { stream_write_byte(writer, 93); }
    else { stream_write_byte(writer, 125); }
    writer.total = writer.total + required;
    if kind == 9 { store_word(writer.buffer, writer.capacity + (writer.depth - 1) * 8, 2); }
    else if kind == 7 || kind == 8 { writer.depth = writer.depth - 1; }
    else {
        if writer.depth == 0 { writer.root = true; }
        else {
            usize next = 6;
            if state == 2 { next = 3; }
            store_word(writer.buffer, writer.capacity + (writer.depth - 1) * 8, next);
        }
        if kind == 5 || kind == 6 {
            usize next = 5;
            if kind == 6 { next = 0; }
            store_word(writer.buffer, writer.capacity + writer.depth * 8, next);
            writer.depth = writer.depth + 1;
        }
    }
    return status{code = 0};
}

export status json_stream_drain(ref JsonStreamWriter writer, out text result) {
    text chunk;
    status copied = range_text(writer.buffer, 0, writer.used, out chunk);
    if !copied.ok { return copied; }
    writer.used = 0;
    result = chunk;
    return status{code = 0};
}

export status json_stream_drain_bytes(ref JsonStreamWriter writer, out memory.Bytes result) {
    memory.Bytes chunk;
    status allocated = memory.allocate(writer.used, out chunk);
    if !allocated.ok { return allocated; }
    copy_range(chunk, 0, writer.buffer, 0, writer.used);
    writer.used = 0;
    result = chunk;
    return status{code = 0};
}

export status json_stream_finish(ref JsonStreamWriter writer) {
    if writer.finished { return status{code = 5}; }
    if !writer.root || writer.depth != 0 { return status{code = 3}; }
    writer.finished = true;
    return status{code = 0};
}
