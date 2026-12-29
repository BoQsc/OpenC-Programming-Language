import system.memory;
import system.text;

export resource TextBuilder {
    memory.Bytes buffer;
    usize used;
}

export resource TextList {
    memory.Bytes buffer;
    usize count;
    usize used;
    usize item_limit;
    usize byte_limit;
}

export resource JsonDocument {
    memory.Bytes buffer;
    usize value_limit;
    usize used;
    usize count;
    usize node_limit;
    usize depth_limit;
    u64 revision;
}

export struct JsonNode {
    ptr const byte owner;
    u64 revision;
    usize index;
}

struct JsonReader {
    usize cursor;
    usize comparison_work;
}

u8 load_byte(ref const memory.Bytes buffer, usize offset) {
    unsafe { return cast(u8, *(buffer.data + offset)); }
}

void store_byte(ref memory.Bytes buffer, usize offset, u8 value) {
    unsafe { *(buffer.data + offset) = cast(byte, value); }
}

usize load_word(ref const memory.Bytes buffer, usize offset) {
    usize value = 0;
    usize part = 0;
    while part < 8 {
        value = value | (cast(usize, load_byte(buffer, offset + part)) << cast(u32, part * 8));
        part = part + 1;
    }
    return value;
}

void store_word(ref memory.Bytes buffer, usize offset, usize value) {
    usize part = 0;
    while part < 8 {
        store_byte(buffer, offset + part, cast(u8, (value >> cast(u32, part * 8)) & 255));
        part = part + 1;
    }
}

void copy_range(ref memory.Bytes destination, usize offset, ref const memory.Bytes source, usize start, usize count) {
    usize cursor = 0;
    while cursor < count {
        store_byte(destination, offset + cursor, load_byte(source, start + cursor));
        cursor = cursor + 1;
    }
}

status copy_text(ref memory.Bytes destination, usize offset, text value) {
    usize count = text.byte_length(value);
    usize cursor = 0;
    while cursor < count {
        u8 character;
        status read = text.byte_at(value, cursor, out character);
        if !read.ok { return status{code = 3}; }
        store_byte(destination, offset + cursor, character);
        cursor = cursor + 1;
    }
    return status{code = 0};
}

status range_text(ref const memory.Bytes source, usize start, usize count, out text result) {
    memory.Bytes snapshot;
    status allocated = memory.allocate(count, out snapshot);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(snapshot);
    copy_range(snapshot, 0, source, start, count);
    return text.decode_utf8(snapshot, out result);
}

export status builder(usize byte_limit, out TextBuilder result) {
    if byte_limit > 1048576 { return status{code = 2}; }
    memory.Bytes buffer;
    status allocated = memory.allocate(byte_limit, out buffer);
    if !allocated.ok { return allocated; }
    result = TextBuilder{own buffer = buffer, used = 0};
    return status{code = 0};
}

export void builder_destroy(own TextBuilder value) {
    memory.bytes_destroy(value.buffer);
}

export status append(ref TextBuilder target, text value) {
    usize count = text.byte_length(value);
    if count > target.buffer.length - target.used { return status{code = 2}; }
    status copied = copy_text(target.buffer, target.used, value);
    if !copied.ok { return copied; }
    target.used = target.used + count;
    return status{code = 0};
}

export status finish(ref const TextBuilder value, out text result) {
    return range_text(value.buffer, 0, value.used, out result);
}

export status text_list(usize item_limit, usize byte_limit, out TextList result) {
    if item_limit > 4096 || byte_limit > 1048576 { return status{code = 2}; }
    memory.Bytes buffer;
    status allocated = memory.allocate(item_limit * 16 + byte_limit, out buffer);
    if !allocated.ok { return allocated; }
    result = TextList{own buffer = buffer, count = 0, used = 0, item_limit = item_limit, byte_limit = byte_limit};
    return status{code = 0};
}

export void list_destroy(own TextList value) {
    memory.bytes_destroy(value.buffer);
}

export status list_append(ref TextList target, text value) {
    usize count = text.byte_length(value);
    if target.count == target.item_limit || count > target.byte_limit - target.used { return status{code = 2}; }
    status copied = copy_text(target.buffer, target.item_limit * 16 + target.used, value);
    if !copied.ok { return copied; }
    store_word(target.buffer, target.count * 16, target.used);
    store_word(target.buffer, target.count * 16 + 8, count);
    target.used = target.used + count;
    target.count = target.count + 1;
    return status{code = 0};
}

export usize list_count(ref const TextList value) { return value.count; }

export status list_at(ref const TextList value, usize index, out text result) {
    if index >= value.count { return status{code = 6}; }
    usize offset = load_word(value.buffer, index * 16);
    usize count = load_word(value.buffer, index * 16 + 8);
    return range_text(value.buffer, value.item_limit * 16 + offset, count, out result);
}

export status list_finish(ref const TextList value, text separator, usize byte_limit, out text result) {
    if byte_limit > 1048576 { return status{code = 2}; }
    usize separator_length = text.byte_length(separator);
    usize required = value.used;
    if required > byte_limit { return status{code = 2}; }
    if value.count > 1 {
        if separator_length > (byte_limit - required) / (value.count - 1) { return status{code = 2}; }
        required = required + separator_length * (value.count - 1);
    }
    TextBuilder output;
    status created = builder(required, out output);
    if !created.ok { return created; }
    scope builder_destroy(output);
    usize index = 0;
    while index < value.count {
        if index > 0 {
            status separated = append(output, separator);
            if !separated.ok { return separated; }
        }
        usize offset = load_word(value.buffer, index * 16);
        usize count = load_word(value.buffer, index * 16 + 8);
        copy_range(output.buffer, output.used, value.buffer, value.item_limit * 16 + offset, count);
        output.used = output.used + count;
        index = index + 1;
    }
    return finish(output, out result);
}

status list_append_range(ref TextList target, ref const memory.Bytes source, usize start, usize count) {
    if target.count == target.item_limit || count > target.byte_limit - target.used { return status{code = 2}; }
    text item;
    status decoded = range_text(source, start, count, out item);
    if !decoded.ok { return decoded; }
    return list_append(target, item);
}

export status list_split(text source, text delimiter, usize item_limit, usize byte_limit, out TextList result) {
    usize source_length = text.byte_length(source);
    usize delimiter_length = text.byte_length(delimiter);
    if delimiter_length == 0 { return status{code = 3}; }
    if item_limit == 0 || item_limit > 4096 || byte_limit > 1048576 ||
        source_length > 1048576 || delimiter_length > 1048576 { return status{code = 2}; }
    memory.Bytes input;
    status encoded = text.encode_utf8(source, out input);
    if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(input);
    memory.Bytes separator;
    status encoded_separator = text.encode_utf8(delimiter, out separator);
    if !encoded_separator.ok { return encoded_separator; }
    scope memory.bytes_destroy(separator);
    memory.Bytes prefix;
    status allocated = memory.allocate(delimiter_length * 8, out prefix);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(prefix);
    store_word(prefix, 0, 0);
    usize position = 1;
    usize matched = 0;
    while position < delimiter_length {
        u8 character = load_byte(separator, position);
        while matched > 0 && character != load_byte(separator, matched) {
            matched = load_word(prefix, (matched - 1) * 8);
        }
        if character == load_byte(separator, matched) { matched = matched + 1; }
        store_word(prefix, position * 8, matched);
        position = position + 1;
    }
    TextList parts;
    status created = text_list(item_limit, byte_limit, out parts);
    if !created.ok { return created; }
    position = 0;
    matched = 0;
    usize beginning = 0;
    while position < source_length {
        u8 character = load_byte(input, position);
        while matched > 0 && character != load_byte(separator, matched) {
            matched = load_word(prefix, (matched - 1) * 8);
        }
        if character == load_byte(separator, matched) { matched = matched + 1; }
        position = position + 1;
        if matched == delimiter_length {
            status part_added = list_append_range(parts, input, beginning, position - delimiter_length - beginning);
            if !part_added.ok { list_destroy(parts); return part_added; }
            beginning = position;
            matched = 0;
        }
    }
    status tail_added = list_append_range(parts, input, beginning, source_length - beginning);
    if !tail_added.ok { list_destroy(parts); return tail_added; }
    result = parts;
    return status{code = 0};
}

usize node_word(ref const JsonDocument document, usize index, usize field) {
    return load_word(document.buffer, document.value_limit + index * 72 + field * 8);
}

void node_store(ref JsonDocument document, usize index, usize field, usize value) {
    store_word(document.buffer, document.value_limit + index * 72 + field * 8, value);
}

void skip_space(ref JsonReader reader, ref const memory.Bytes source) {
    while reader.cursor < source.length {
        u8 character = load_byte(source, reader.cursor);
        if character != 32 && character != 9 && character != 10 && character != 13 { break; }
        reader.cursor = reader.cursor + 1;
    }
}

bool is_digit(u8 value) { return value >= 48 && value <= 57; }

status hex_unit(ref JsonReader reader, ref const memory.Bytes source, out u32 result) {
    if source.length - reader.cursor < 4 { return status{code = 3}; }
    u32 value = 0;
    usize index = 0;
    while index < 4 {
        u8 character = load_byte(source, reader.cursor);
        u32 digit = 0;
        if character >= 48 && character <= 57 { digit = cast(u32, character - 48); }
        else if character >= 65 && character <= 70 { digit = cast(u32, character - 65) + 10; }
        else if character >= 97 && character <= 102 { digit = cast(u32, character - 97) + 10; }
        else { return status{code = 3}; }
        value = value * 16 + digit;
        reader.cursor = reader.cursor + 1;
        index = index + 1;
    }
    result = value;
    return status{code = 0};
}

void scalar_bytes(ref JsonDocument document, u32 scalar) {
    if scalar < 128 {
        store_byte(document.buffer, document.used, cast(u8, scalar));
        document.used = document.used + 1;
    } else if scalar < 2048 {
        store_byte(document.buffer, document.used, cast(u8, cast(u32, 192) | (scalar >> 6)));
        store_byte(document.buffer, document.used + 1, cast(u8, cast(u32, 128) | (scalar & cast(u32, 63))));
        document.used = document.used + 2;
    } else if scalar < 65536 {
        store_byte(document.buffer, document.used, cast(u8, cast(u32, 224) | (scalar >> 12)));
        store_byte(document.buffer, document.used + 1, cast(u8, cast(u32, 128) | ((scalar >> 6) & cast(u32, 63))));
        store_byte(document.buffer, document.used + 2, cast(u8, cast(u32, 128) | (scalar & cast(u32, 63))));
        document.used = document.used + 3;
    } else {
        store_byte(document.buffer, document.used, cast(u8, cast(u32, 240) | (scalar >> 18)));
        store_byte(document.buffer, document.used + 1, cast(u8, cast(u32, 128) | ((scalar >> 12) & cast(u32, 63))));
        store_byte(document.buffer, document.used + 2, cast(u8, cast(u32, 128) | ((scalar >> 6) & cast(u32, 63))));
        store_byte(document.buffer, document.used + 3, cast(u8, cast(u32, 128) | (scalar & cast(u32, 63))));
        document.used = document.used + 4;
    }
}

status read_string(ref JsonDocument document, ref JsonReader reader, ref const memory.Bytes source, out usize start, out usize length) {
    if reader.cursor >= source.length || load_byte(source, reader.cursor) != 34 { return status{code = 3}; }
    reader.cursor = reader.cursor + 1;
    usize beginning = document.used;
    while reader.cursor < source.length {
        u8 character = load_byte(source, reader.cursor);
        reader.cursor = reader.cursor + 1;
        if character == 34 {
            start = beginning;
            length = document.used - beginning;
            return status{code = 0};
        }
        if character < 32 { return status{code = 3}; }
        if character != 92 {
            store_byte(document.buffer, document.used, character);
            document.used = document.used + 1;
        } else {
            if reader.cursor == source.length { return status{code = 3}; }
            u8 escaped = load_byte(source, reader.cursor);
            reader.cursor = reader.cursor + 1;
            if escaped == 117 {
                u32 scalar;
                status decoded = hex_unit(reader, source, out scalar);
                if !decoded.ok { return decoded; }
                if scalar >= 55296 && scalar <= 56319 {
                    if source.length - reader.cursor < 6 { return status{code = 3}; }
                    if load_byte(source, reader.cursor) != 92 || load_byte(source, reader.cursor + 1) != 117 { return status{code = 3}; }
                    reader.cursor = reader.cursor + 2;
                    u32 low;
                    status decoded_low = hex_unit(reader, source, out low);
                    if !decoded_low.ok { return decoded_low; }
                    if low < 56320 || low > 57343 { return status{code = 3}; }
                    scalar = 65536 + (scalar - 55296) * 1024 + low - 56320;
                } else if scalar >= 56320 && scalar <= 57343 { return status{code = 3}; }
                scalar_bytes(document, scalar);
            } else {
                u8 decoded = escaped;
                if escaped == 98 { decoded = 8; }
                else if escaped == 102 { decoded = 12; }
                else if escaped == 110 { decoded = 10; }
                else if escaped == 114 { decoded = 13; }
                else if escaped == 116 { decoded = 9; }
                else if escaped != 34 && escaped != 92 && escaped != 47 { return status{code = 3}; }
                store_byte(document.buffer, document.used, decoded);
                document.used = document.used + 1;
            }
        }
    }
    return status{code = 3};
}

status scan_number(ref JsonReader reader, ref const memory.Bytes source) {
    if reader.cursor < source.length && load_byte(source, reader.cursor) == 45 { reader.cursor = reader.cursor + 1; }
    if reader.cursor == source.length { return status{code = 3}; }
    u8 first = load_byte(source, reader.cursor);
    if first == 48 { reader.cursor = reader.cursor + 1; }
    else {
        if first < 49 || first > 57 { return status{code = 3}; }
        while reader.cursor < source.length && is_digit(load_byte(source, reader.cursor)) { reader.cursor = reader.cursor + 1; }
    }
    if reader.cursor < source.length && load_byte(source, reader.cursor) == 46 {
        reader.cursor = reader.cursor + 1;
        usize beginning = reader.cursor;
        while reader.cursor < source.length && is_digit(load_byte(source, reader.cursor)) { reader.cursor = reader.cursor + 1; }
        if reader.cursor == beginning { return status{code = 3}; }
    }
    if reader.cursor < source.length {
        u8 character = load_byte(source, reader.cursor);
        if character == 101 || character == 69 {
            reader.cursor = reader.cursor + 1;
            if reader.cursor < source.length {
                u8 sign = load_byte(source, reader.cursor);
                if sign == 43 || sign == 45 { reader.cursor = reader.cursor + 1; }
            }
            usize beginning = reader.cursor;
            while reader.cursor < source.length && is_digit(load_byte(source, reader.cursor)) { reader.cursor = reader.cursor + 1; }
            if reader.cursor == beginning { return status{code = 3}; }
        }
    }
    return status{code = 0};
}

bool same_range(ref const memory.Bytes values, usize left, usize left_count, usize right, usize right_count) {
    if left_count != right_count { return false; }
    usize cursor = 0;
    while cursor < left_count {
        if load_byte(values, left + cursor) != load_byte(values, right + cursor) { return false; }
        cursor = cursor + 1;
    }
    return true;
}

status parse_value(ref JsonDocument document, ref JsonReader reader, ref const memory.Bytes source, usize depth, out usize result) {
    skip_space(reader, source);
    if reader.cursor == source.length { return status{code = 3}; }
    if depth > document.depth_limit || document.count == document.node_limit { return status{code = 2}; }
    usize index = document.count;
    document.count = document.count + 1;
    usize field = 0;
    while field < 9 { node_store(document, index, field, 0); field = field + 1; }
    u8 character = load_byte(source, reader.cursor);
    if character == 123 || character == 91 {
        bool object = character == 123;
        usize kind = 5;
        u8 ending = 93;
        if object { kind = 6; ending = 125; }
        node_store(document, index, 0, kind);
        reader.cursor = reader.cursor + 1;
        skip_space(reader, source);
        if reader.cursor < source.length && load_byte(source, reader.cursor) == ending {
            reader.cursor = reader.cursor + 1;
            result = index;
            return status{code = 0};
        }
        usize previous = 0;
        while true {
            usize key_start;
            usize key_length;
            if object {
                status key_read = read_string(document, reader, source, out key_start, out key_length);
                if !key_read.ok { return key_read; }
                usize existing = node_word(document, index, 1);
                while existing != 0 {
                    if key_length + 1 > 1048576 - reader.comparison_work { return status{code = 2}; }
                    reader.comparison_work = reader.comparison_work + key_length + 1;
                    usize existing_index = existing - 1;
                    if same_range(document.buffer, key_start, key_length, node_word(document, existing_index, 6), node_word(document, existing_index, 7)) { return status{code = 7}; }
                    existing = node_word(document, existing_index, 2);
                }
                skip_space(reader, source);
                if reader.cursor == source.length || load_byte(source, reader.cursor) != 58 { return status{code = 3}; }
                reader.cursor = reader.cursor + 1;
            } else { key_start = 0; key_length = 0; }
            usize child;
            status parsed = parse_value(document, reader, source, depth + 1, out child);
            if !parsed.ok { return parsed; }
            node_store(document, child, 6, key_start);
            node_store(document, child, 7, key_length);
            node_store(document, child, 8, index + 1);
            if previous == 0 { node_store(document, index, 1, child + 1); }
            else { node_store(document, previous - 1, 2, child + 1); }
            previous = child + 1;
            node_store(document, index, 4, child + 1);
            node_store(document, index, 3, node_word(document, index, 3) + 1);
            skip_space(reader, source);
            if reader.cursor == source.length { return status{code = 3}; }
            u8 separator = load_byte(source, reader.cursor);
            reader.cursor = reader.cursor + 1;
            if separator == ending { break; }
            if separator != 44 { return status{code = 3}; }
            skip_space(reader, source);
        }
    } else if character == 34 {
        usize beginning;
        usize count;
        status decoded = read_string(document, reader, source, out beginning, out count);
        if !decoded.ok { return decoded; }
        node_store(document, index, 0, 4);
        node_store(document, index, 4, beginning);
        node_store(document, index, 5, count);
    } else if character == 45 || is_digit(character) {
        usize beginning = reader.cursor;
        status scanned = scan_number(reader, source);
        if !scanned.ok { return scanned; }
        usize count = reader.cursor - beginning;
        copy_range(document.buffer, document.used, source, beginning, count);
        node_store(document, index, 0, 3);
        node_store(document, index, 4, document.used);
        node_store(document, index, 5, count);
        document.used = document.used + count;
    } else {
        text expected = "null";
        usize kind = 1;
        usize boolean = 0;
        if character == 116 { expected = "true"; kind = 2; boolean = 1; }
        else if character == 102 { expected = "false"; kind = 2; }
        else if character != 110 { return status{code = 3}; }
        usize count = text.byte_length(expected);
        if count > source.length - reader.cursor { return status{code = 3}; }
        usize cursor = 0;
        while cursor < count {
            u8 required;
            status fetched = text.byte_at(expected, cursor, out required);
            if !fetched.ok { return status{code = 3}; }
            if load_byte(source, reader.cursor + cursor) != required { return status{code = 3}; }
            cursor = cursor + 1;
        }
        reader.cursor = reader.cursor + count;
        node_store(document, index, 0, kind);
        node_store(document, index, 4, boolean);
    }
    result = index;
    return status{code = 0};
}

export void json_destroy(own JsonDocument document) {
    memory.bytes_destroy(document.buffer);
}

status parse_complete(ref JsonDocument document, ref const memory.Bytes source) {
    JsonReader reader = JsonReader{cursor = 0, comparison_work = 0};
    usize root;
    status parsed = parse_value(document, reader, source, 0, out root);
    if !parsed.ok { return parsed; }
    skip_space(reader, source);
    if reader.cursor != source.length { return status{code = 3}; }
    return status{code = 0};
}

status parse_storage(ref const memory.Bytes source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result) {
    if byte_limit > 1048576 || node_limit == 0 || node_limit > 4096 || depth_limit > 64 { return status{code = 2}; }
    if source.length > byte_limit { return status{code = 2}; }
    memory.Bytes buffer;
    status allocated = memory.allocate(byte_limit + node_limit * 72, out buffer);
    if !allocated.ok { return allocated; }
    JsonDocument document = JsonDocument{own buffer = buffer, value_limit = byte_limit, used = 0, count = 0, node_limit = node_limit, depth_limit = depth_limit, revision = 1};
    status parsed = parse_complete(document, source);
    if !parsed.ok { json_destroy(document); return parsed; }
    result = document;
    return status{code = 0};
}

export status json_parse(text source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result) {
    if text.byte_length(source) > byte_limit || byte_limit > 1048576 { return status{code = 2}; }
    memory.Bytes encoded;
    status converted = text.encode_utf8(source, out encoded);
    if !converted.ok { return converted; }
    scope memory.bytes_destroy(encoded);
    return parse_storage(encoded, byte_limit, node_limit, depth_limit, out result);
}

export status json_parse_bytes(ref const memory.Bytes source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result) {
    if source.length > byte_limit || byte_limit > 1048576 { return status{code = 2}; }
    status validated = validate_utf8(source);
    if !validated.ok { return validated; }
    return parse_storage(source, byte_limit, node_limit, depth_limit, out result);
}

status validate_utf8(ref const memory.Bytes source) {
    usize cursor = 0;
    while cursor < source.length {
        u8 first = load_byte(source, cursor);
        usize following = 0;
        if first < 128 { following = 0; }
        else if first >= 194 && first <= 223 { following = 1; }
        else if first >= 224 && first <= 239 { following = 2; }
        else if first >= 240 && first <= 244 { following = 3; }
        else { return status{code = 3}; }
        if following >= source.length - cursor { return status{code = 3}; }
        if following > 0 {
            u8 second = load_byte(source, cursor + 1);
            if first == 224 && second < 160 { return status{code = 3}; }
            if first == 237 && second > 159 { return status{code = 3}; }
            if first == 240 && second < 144 { return status{code = 3}; }
            if first == 244 && second > 143 { return status{code = 3}; }
            usize part = 1;
            while part <= following {
                u8 character = load_byte(source, cursor + part);
                if character < 128 || character > 191 { return status{code = 3}; }
                part = part + 1;
            }
        }
        cursor = cursor + following + 1;
    }
    return status{code = 0};
}

JsonNode handle(ref const JsonDocument document, usize index) {
    return JsonNode{owner = document.buffer.data, revision = document.revision, index = index};
}

status validate_node(ref const JsonDocument document, JsonNode node) {
    if node.owner != document.buffer.data || node.revision != document.revision || node.index >= document.count { return status{code = 5}; }
    return status{code = 0};
}

export JsonNode json_root(ref const JsonDocument document) { return handle(document, 0); }
export u64 json_revision(ref const JsonDocument document) { return document.revision; }

export status json_kind(ref const JsonDocument document, JsonNode node, out usize result) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    result = node_word(document, node.index, 0);
    return status{code = 0};
}

export status json_count(ref const JsonDocument document, JsonNode node, out usize result) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    usize kind = node_word(document, node.index, 0);
    if kind != 5 && kind != 6 { return status{code = 4}; }
    result = node_word(document, node.index, 3);
    return status{code = 0};
}

export status json_at(ref const JsonDocument document, JsonNode node, usize index, out JsonNode result) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    usize kind = node_word(document, node.index, 0);
    if kind != 5 && kind != 6 { return status{code = 4}; }
    if index >= node_word(document, node.index, 3) { return status{code = 6}; }
    usize child = node_word(document, node.index, 1);
    usize cursor = 0;
    while cursor < index { child = node_word(document, child - 1, 2); cursor = cursor + 1; }
    result = handle(document, child - 1);
    return status{code = 0};
}

export status json_key(ref const JsonDocument document, JsonNode node, out text result) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    usize parent = node_word(document, node.index, 8);
    if parent == 0 || node_word(document, parent - 1, 0) != 6 { return status{code = 4}; }
    return range_text(document.buffer, node_word(document, node.index, 6), node_word(document, node.index, 7), out result);
}

bool matches_text(ref const memory.Bytes values, usize offset, usize count, text key) {
    if text.byte_length(key) != count { return false; }
    usize cursor = 0;
    while cursor < count {
        u8 character;
        status read = text.byte_at(key, cursor, out character);
        if !read.ok { return false; }
        if character != load_byte(values, offset + cursor) { return false; }
        cursor = cursor + 1;
    }
    return true;
}

export status json_member(ref const JsonDocument document, JsonNode node, text key, out JsonNode result) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    if node_word(document, node.index, 0) != 6 { return status{code = 4}; }
    usize child = node_word(document, node.index, 1);
    while child != 0 {
        usize index = child - 1;
        if matches_text(document.buffer, node_word(document, index, 6), node_word(document, index, 7), key) {
            result = handle(document, index);
            return status{code = 0};
        }
        child = node_word(document, index, 2);
    }
    return status{code = 1};
}

export status json_string(ref const JsonDocument document, JsonNode node, out text result) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    if node_word(document, node.index, 0) != 4 { return status{code = 4}; }
    return range_text(document.buffer, node_word(document, node.index, 4), node_word(document, node.index, 5), out result);
}

export status json_number(ref const JsonDocument document, JsonNode node, out text result) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    if node_word(document, node.index, 0) != 3 { return status{code = 4}; }
    return range_text(document.buffer, node_word(document, node.index, 4), node_word(document, node.index, 5), out result);
}

export status json_boolean(ref const JsonDocument document, JsonNode node, out bool result) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    if node_word(document, node.index, 0) != 2 { return status{code = 4}; }
    result = node_word(document, node.index, 4) != 0;
    return status{code = 0};
}

status valid_number(text value) {
    if text.byte_length(value) == 0 || text.byte_length(value) > 1048576 { return status{code = 3}; }
    memory.Bytes encoded;
    status converted = text.encode_utf8(value, out encoded);
    if !converted.ok { return converted; }
    scope memory.bytes_destroy(encoded);
    JsonReader reader = JsonReader{cursor = 0, comparison_work = 0};
    status scanned = scan_number(reader, encoded);
    if !scanned.ok { return scanned; }
    if reader.cursor != encoded.length { return status{code = 3}; }
    return status{code = 0};
}

status change_scalar(ref JsonDocument document, JsonNode node, usize kind, text value, bool boolean) {
    status valid = validate_node(document, node);
    if !valid.ok { return valid; }
    if document.revision == 18446744073709551615 { return status{code = 2}; }
    if node_word(document, node.index, 0) >= 5 { return status{code = 4}; }
    usize count = text.byte_length(value);
    if count > document.value_limit - document.used { return status{code = 2}; }
    if kind == 3 {
        status number = valid_number(value);
        if !number.ok { return number; }
    }
    usize offset = document.used;
    if kind == 3 || kind == 4 {
        status copied = copy_text(document.buffer, offset, value);
        if !copied.ok { return copied; }
        document.used = document.used + count;
    } else { count = 0; offset = 0; if boolean { offset = 1; } }
    node_store(document, node.index, 0, kind);
    node_store(document, node.index, 4, offset);
    node_store(document, node.index, 5, count);
    document.revision = document.revision + 1;
    return status{code = 0};
}

export status json_set_string(ref JsonDocument document, JsonNode node, text value) { return change_scalar(document, node, 4, value, false); }
export status json_set_number(ref JsonDocument document, JsonNode node, text lexeme) { return change_scalar(document, node, 3, lexeme, false); }
export status json_set_boolean(ref JsonDocument document, JsonNode node, bool value) { return change_scalar(document, node, 2, "", value); }
export status json_set_null(ref JsonDocument document, JsonNode node) { return change_scalar(document, node, 1, "", false); }

status append_scalar(ref JsonDocument document, JsonNode parent, text key, usize kind, text value, bool boolean, bool object) {
    status valid = validate_node(document, parent);
    if !valid.ok { return valid; }
    usize expected = 5;
    if object { expected = 6; }
    if node_word(document, parent.index, 0) != expected { return status{code = 4}; }
    if document.revision == 18446744073709551615 || document.count == document.node_limit { return status{code = 2}; }
    usize depth = 1;
    usize ancestor = node_word(document, parent.index, 8);
    while ancestor != 0 { depth = depth + 1; ancestor = node_word(document, ancestor - 1, 8); }
    if depth > document.depth_limit { return status{code = 2}; }
    usize key_count = 0;
    if object { key_count = text.byte_length(key); }
    usize count = text.byte_length(value);
    if key_count > document.value_limit - document.used { return status{code = 2}; }
    if count > document.value_limit - document.used - key_count { return status{code = 2}; }
    usize previous = node_word(document, parent.index, 4);
    if object {
        usize child = node_word(document, parent.index, 1);
        usize work = 0;
        while child != 0 {
            if key_count + 1 > 1048576 - work { return status{code = 2}; }
            work = work + key_count + 1;
            if matches_text(document.buffer, node_word(document, child - 1, 6), node_word(document, child - 1, 7), key) { return status{code = 7}; }
            child = node_word(document, child - 1, 2);
        }
    }
    if kind == 3 {
        status number = valid_number(value);
        if !number.ok { return number; }
    }
    usize key_start = document.used;
    status key_copied = copy_text(document.buffer, key_start, key);
    if !key_copied.ok { return key_copied; }
    usize offset = key_start + key_count;
    status value_copied = copy_text(document.buffer, offset, value);
    if !value_copied.ok { return value_copied; }
    document.used = offset + count;
    usize index = document.count;
    usize field = 0;
    while field < 9 { node_store(document, index, field, 0); field = field + 1; }
    node_store(document, index, 0, kind);
    if kind == 1 || kind == 2 { offset = 0; if boolean { offset = 1; } }
    node_store(document, index, 4, offset);
    node_store(document, index, 5, count);
    node_store(document, index, 6, key_start);
    node_store(document, index, 7, key_count);
    node_store(document, index, 8, parent.index + 1);
    if previous == 0 { node_store(document, parent.index, 1, index + 1); }
    else { node_store(document, previous - 1, 2, index + 1); }
    node_store(document, parent.index, 4, index + 1);
    node_store(document, parent.index, 3, node_word(document, parent.index, 3) + 1);
    document.count = document.count + 1;
    document.revision = document.revision + 1;
    return status{code = 0};
}

export status json_array_append_string(ref JsonDocument document, JsonNode node, text value) { return append_scalar(document, node, "", 4, value, false, false); }
export status json_array_append_number(ref JsonDocument document, JsonNode node, text lexeme) { return append_scalar(document, node, "", 3, lexeme, false, false); }
export status json_array_append_boolean(ref JsonDocument document, JsonNode node, bool value) { return append_scalar(document, node, "", 2, "", value, false); }
export status json_array_append_null(ref JsonDocument document, JsonNode node) { return append_scalar(document, node, "", 1, "", false, false); }
export status json_object_add_string(ref JsonDocument document, JsonNode node, text key, text value) { return append_scalar(document, node, key, 4, value, false, true); }
export status json_object_add_number(ref JsonDocument document, JsonNode node, text key, text lexeme) { return append_scalar(document, node, key, 3, lexeme, false, true); }
export status json_object_add_boolean(ref JsonDocument document, JsonNode node, text key, bool value) { return append_scalar(document, node, key, 2, "", value, true); }
export status json_object_add_null(ref JsonDocument document, JsonNode node, text key) { return append_scalar(document, node, key, 1, "", false, true); }

status emit_byte(ref TextBuilder output, u8 value) {
    if output.used == output.buffer.length { return status{code = 2}; }
    store_byte(output.buffer, output.used, value);
    output.used = output.used + 1;
    return status{code = 0};
}

u8 hex_digit(u8 value) {
    if value < 10 { return value + 48; }
    return value - 10 + 97;
}

status emit_string(ref const JsonDocument document, usize offset, usize count, ref TextBuilder output) {
    status opened = emit_byte(output, 34);
    if !opened.ok { return opened; }
    usize cursor = 0;
    while cursor < count {
        u8 character = load_byte(document.buffer, offset + cursor);
        if character == 34 || character == 92 {
            status escaped = emit_byte(output, 92);
            if !escaped.ok { return escaped; }
        } else if character < 32 {
            status prefix = append(output, "\\u00");
            if !prefix.ok { return prefix; }
            status high = emit_byte(output, hex_digit(character >> 4));
            if !high.ok { return high; }
            character = hex_digit(character & cast(u8, 15));
        }
        status written = emit_byte(output, character);
        if !written.ok { return written; }
        cursor = cursor + 1;
    }
    return emit_byte(output, 34);
}

status emit_value(ref const JsonDocument document, usize index, ref TextBuilder output) {
    usize kind = node_word(document, index, 0);
    if kind == 1 { return append(output, "null"); }
    if kind == 2 { if node_word(document, index, 4) != 0 { return append(output, "true"); } return append(output, "false"); }
    usize offset = node_word(document, index, 4);
    usize count = node_word(document, index, 5);
    if kind == 3 {
        if count > output.buffer.length - output.used { return status{code = 2}; }
        copy_range(output.buffer, output.used, document.buffer, offset, count);
        output.used = output.used + count;
        return status{code = 0};
    }
    if kind == 4 { return emit_string(document, offset, count, output); }
    u8 beginning = 91;
    u8 ending = 93;
    if kind == 6 { beginning = 123; ending = 125; }
    status opened = emit_byte(output, beginning);
    if !opened.ok { return opened; }
    usize child = node_word(document, index, 1);
    bool first = true;
    while child != 0 {
        if !first {
            status separated = emit_byte(output, 44);
            if !separated.ok { return separated; }
        }
        first = false;
        usize current = child - 1;
        if kind == 6 {
            status key = emit_string(document, node_word(document, current, 6), node_word(document, current, 7), output);
            if !key.ok { return key; }
            status colon = emit_byte(output, 58);
            if !colon.ok { return colon; }
        }
        status emitted = emit_value(document, current, output);
        if !emitted.ok { return emitted; }
        child = node_word(document, current, 2);
    }
    return emit_byte(output, ending);
}

export status json_serialize(ref const JsonDocument document, usize byte_limit, out text result) {
    TextBuilder output;
    status created = builder(byte_limit, out output);
    if !created.ok { return created; }
    scope builder_destroy(output);
    status emitted = emit_value(document, 0, output);
    if !emitted.ok { return emitted; }
    return finish(output, out result);
}

export struct Duration {
    u64 nanoseconds;
}

export status duration_milliseconds(u64 value, out Duration result) {
    if value > 18446744073709 { return status{code = 2}; }
    result = Duration{nanoseconds = value * 1000000};
    return status{code = 0};
}

export status duration_seconds(u64 value, out Duration result) {
    if value > 18446744073 { return status{code = 2}; }
    result = Duration{nanoseconds = value * 1000000000};
    return status{code = 0};
}

export status duration_add(Duration left, Duration right, out Duration result) {
    u64 maximum = 18446744073709551615;
    if right.nanoseconds > maximum - left.nanoseconds { return status{code = 2}; }
    result = Duration{nanoseconds = left.nanoseconds + right.nanoseconds};
    return status{code = 0};
}
