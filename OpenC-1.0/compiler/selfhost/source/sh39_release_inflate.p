import system.memory;
import system.text;

struct Sh39ReleaseBits { usize bits; usize count; bool ok; }

unsafe usize sh39_release_bits(ref Sh39ReleaseBits state, ref Sh39ReleaseInput input, usize width) {
    if !state.ok || width > 16 { state.ok = false; return 65536; }
    while state.count < width {
        usize value = sh39_release_input_byte(input); if value > 255 { state.ok = false; return 65536; }
        state.bits = state.bits | (value << state.count); state.count = state.count + 8;
    }
    usize result = state.bits & ((cast(usize, 1) << width) - 1);
    state.bits = state.bits >> width; state.count = state.count - width; return result;
}

unsafe bool sh39_release_tree(ptr byte table, ptr byte lengths, usize count, bool single, bool empty) {
    usize cursor = 0; while cursor < 16 { memory.store_usize(table + cursor * 8, 0); cursor = cursor + 1; }
    usize used = 0; cursor = 0;
    while cursor < count {
        usize length_bits = cast(usize, cast(u8, *(lengths + cursor))); if length_bits > 15 { return false; }
        if length_bits != 0 { memory.store_usize(table + length_bits * 8, memory.load_usize(table + length_bits * 8) + 1); used = used + 1; }
        cursor = cursor + 1;
    }
    if used == 0 { return empty; }
    usize left = 1; usize width = 1; usize offset = 0;
    while width <= 15 {
        usize codes = memory.load_usize(table + width * 8); left = left * 2; if codes > left { return false; } left = left - codes;
        memory.store_usize(table + 2432 + width * 8, offset); offset = offset + codes; width = width + 1;
    }
    if left != 0 && !(single && used == 1 && memory.load_usize(table + 8) == 1) { return false; }
    cursor = 0;
    while cursor < count {
        width = cast(usize, cast(u8, *(lengths + cursor)));
        if width != 0 {
            offset = memory.load_usize(table + 2432 + width * 8);
            memory.store_usize(table + 128 + offset * 8, cursor); memory.store_usize(table + 2432 + width * 8, offset + 1);
        }
        cursor = cursor + 1;
    }
    return true;
}

unsafe usize sh39_release_symbol(ref Sh39ReleaseBits state, ref Sh39ReleaseInput input, ptr byte table) {
    usize code = 0; usize first = 0; usize index = 0; usize width = 1;
    while width <= 15 {
        usize bit = sh39_release_bits(state, input, 1); if !state.ok { return 65536; } code = code | bit;
        usize count = memory.load_usize(table + width * 8);
        if code >= first && code - first < count { return memory.load_usize(table + 128 + (index + code - first) * 8); }
        index = index + count; first = (first + count) * 2; code = code * 2; width = width + 1;
    }
    state.ok = false; return 65536;
}

unsafe bool sh39_release_inflate_trees(ref Sh39ReleaseBits state, ref Sh39ReleaseInput input, ptr byte workspace, usize kind) {
    ptr byte lengths = workspace; ptr byte literal = workspace + 320; ptr byte distance = workspace + 2880;
    if kind == 1 {
        usize fixed_cursor = 0;
        while fixed_cursor < 288 {
            usize width = 8; if fixed_cursor >= 144 && fixed_cursor < 256 { width = 9; } else if fixed_cursor >= 256 && fixed_cursor < 280 { width = 7; }
            *(lengths + fixed_cursor) = cast_unchecked(byte, cast(u8, width)); fixed_cursor = fixed_cursor + 1;
        }
        if !sh39_release_tree(literal, lengths, 288, false, false) { return false; }
        fixed_cursor = 0; while fixed_cursor < 32 { *(lengths + fixed_cursor) = cast(byte, 5); fixed_cursor = fixed_cursor + 1; }
        return sh39_release_tree(distance, lengths, 32, false, false);
    }
    usize literals = sh39_release_bits(state, input, 5) + 257;
    usize distances = sh39_release_bits(state, input, 5) + 1;
    usize codes = sh39_release_bits(state, input, 4) + 4;
    if !state.ok || literals > 286 || distances > 32 { return false; }
    usize[19] order = {16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15};
    usize cursor = 0; while cursor < 19 { *(lengths + cursor) = cast(byte, 0); cursor = cursor + 1; }
    cursor = 0;
    while cursor < codes {
        usize width = sh39_release_bits(state, input, 3); if !state.ok { return false; }
        *(lengths + order[cursor]) = cast_unchecked(byte, cast(u8, width)); cursor = cursor + 1;
    }
    ptr byte code_tree = workspace + 5440;
    if !sh39_release_tree(code_tree, lengths, 19, false, false) { return false; }
    cursor = 0;
    while cursor < literals + distances {
        usize symbol = sh39_release_symbol(state, input, code_tree); if !state.ok { return false; }
        usize repeat = 1; usize value = symbol;
        if symbol == 16 {
            if cursor == 0 { return false; } value = cast(usize, cast(u8, *(lengths + cursor - 1))); repeat = sh39_release_bits(state, input, 2) + 3;
        } else if symbol == 17 { value = 0; repeat = sh39_release_bits(state, input, 3) + 3; }
        else if symbol == 18 { value = 0; repeat = sh39_release_bits(state, input, 7) + 11; }
        else if symbol > 15 { return false; }
        if !state.ok || repeat > literals + distances - cursor { return false; }
        while repeat != 0 { *(lengths + cursor) = cast_unchecked(byte, cast(u8, value)); cursor = cursor + 1; repeat = repeat - 1; }
    }
    if cast(u8, *(lengths + 256)) == 0 { return false; }
    return sh39_release_tree(literal, lengths, literals, true, false) && sh39_release_tree(distance, lengths + literals, distances, true, true);
}

unsafe bool sh39_release_inflate_codes(ref Sh39ReleaseBits state, ref Sh39ReleaseInput input, ref Sh39ReleaseSink sink, ptr byte workspace) {
    while state.ok && sink.ok {
        usize symbol = sh39_release_symbol(state, input, workspace + 320); if !state.ok { return false; }
        if symbol < 256 { if !sh39_release_sink_byte(sink, symbol) { return false; } }
        else if symbol == 256 { return true; }
        else {
            if symbol > 285 { return false; } usize length = symbol - 254;
            if symbol == 285 { length = 258; }
            else if symbol >= 265 {
                usize extra = (symbol - 265) / 4 + 1;
                length = 3 + ((4 + (symbol - 265) % 4) << extra) + sh39_release_bits(state, input, extra);
            }
            usize distance_code = sh39_release_symbol(state, input, workspace + 2880); if !state.ok || distance_code > 29 { return false; }
            usize distance = distance_code + 1;
            if distance_code >= 4 {
                usize extra = distance_code / 2 - 1;
                distance = 1 + ((2 + distance_code % 2) << extra) + sh39_release_bits(state, input, extra);
            }
            if !state.ok || !sh39_release_sink_copy(sink, distance, length) { return false; }
        }
    }
    return false;
}

unsafe bool sh39_release_inflate(ref Sh39ReleaseInput input, ref Sh39ReleaseSink sink) {
    ptr byte workspace = memory.alloc(8000); if workspace == null { return false; } scope memory.free(workspace);
    Sh39ReleaseBits state = Sh39ReleaseBits{bits = 0, count = 0, ok = true}; bool last = false;
    while !last {
        last = sh39_release_bits(state, input, 1) != 0; usize kind = sh39_release_bits(state, input, 2);
        if !state.ok || kind == 3 { return false; }
        if kind == 0 {
            state.bits = 0; state.count = 0;
            usize length = sh39_release_bits(state, input, 16); usize inverse = sh39_release_bits(state, input, 16);
            if !state.ok || (length ^ inverse) != 65535 { return false; }
            usize cursor = 0;
            while cursor < length { if !sh39_release_sink_byte(sink, sh39_release_input_byte(input)) { return false; } cursor = cursor + 1; }
        } else {
            if !sh39_release_inflate_trees(state, input, workspace, kind) || !sh39_release_inflate_codes(state, input, sink, workspace) { return false; }
        }
    }
    return state.ok && input.ok && input.remaining == 0 && input.cursor == input.available && sink.produced == sink.limit;
}

unsafe status sh39_release_unpack_slice(text filename, usize offset, usize compressed, usize expanded, usize method, usize expected_crc, text destination, out text digest) {
    return sh39_release_unpack_slice_bounded(filename, offset, compressed, expanded, method, expected_crc, destination, 67108864, out digest);
}

unsafe status sh39_release_unpack_slice_bounded(text filename, usize offset, usize compressed, usize expanded, usize method, usize expected_crc, text destination, usize limit, out text digest) {
    if limit == 0 || limit > 536870912 || expanded > limit || (method != 0 && method != 8) || (method == 0 && compressed != expanded) || expected_crc > 4294967295 { return status{code = 2}; }
    usize handle; usize size; status opened = sh39_release_stream_open(filename, out handle, out size); if !opened.ok { return opened; } scope sh39_release_handle_close(handle);
    if offset > size || compressed > size - offset || !sh39_release_stream_seek(handle, offset) { return status{code = 2}; }
    usize output = 0;
    if destination != "" { usize created; status fresh = sh39_release_stream_create(destination, out created); if !fresh.ok { return fresh; } output = created; }
    Sh39ReleaseInput input = sh39_release_input_create(handle, compressed); ptr byte input_owner = reinterpret(ptr byte, &input); scope sh39_release_input_destroy_owner(input_owner);
    Sh39ReleaseSink sink = sh39_release_sink_create(output, expanded); ptr byte sink_owner = reinterpret(ptr byte, &sink); scope sh39_release_sink_destroy_owner(sink_owner);
    bool valid = input.ok && sink.ok;
    if valid && method == 8 { valid = sh39_release_inflate(input, sink); }
    else if valid {
        usize cursor = 0;
        while valid && cursor < compressed { valid = sh39_release_sink_byte(sink, sh39_release_input_byte(input)); cursor = cursor + 1; }
        valid = valid && input.ok;
    }
    DBuffer hex = d_buffer_create(65); ptr byte hex_owner = reinterpret(ptr byte, &hex); scope d_buffer_destroy_owner(hex_owner);
    valid = valid && sink.produced == expanded && ((~sink.crc) & 4294967295) == expected_crc && sh39_release_sink_flush(sink) && sh39_release_hash_finish(sink.hash, hex) && hex.length == 64;
    if output != 0 {
        usize[1] arguments = {output}; usize returned = 0; status closed = sh39_host_call("CloseHandle", reinterpret(ptr byte, &arguments), 1, returned);
        valid = valid && closed.ok && returned != 0;
        if !valid { sh39_release_stream_remove(destination); }
    }
    if !valid { return status{code = 2}; } digest = text.concat(d_buffer_text(hex), ""); return status{code = 0};
}
