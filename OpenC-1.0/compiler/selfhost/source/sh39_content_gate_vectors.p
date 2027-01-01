import system.memory;
import system.text;

unsafe void sh39_content_gate_mt_seed(ptr byte state) {
    write_usize(state, 0, 19650218);
    usize index = 1;
    while index < 624 {
        usize previous = read_usize(state, (index - 1) * 8);
        write_usize(state, index * 8, (1812433253 * (previous ^ (previous >> 30)) + index) & 4294967295); index = index + 1;
    }
    index = 1; usize count = 624;
    while count != 0 {
        usize previous = read_usize(state, (index - 1) * 8);
        usize value = (read_usize(state, index * 8) ^ ((previous ^ (previous >> 30)) * 1664525)) + 28;
        write_usize(state, index * 8, value & 4294967295);
        index = index + 1;
        if index >= 624 { write_usize(state, 0, read_usize(state, 4984)); index = 1; }
        count = count - 1;
    }
    count = 623;
    while count != 0 {
        usize previous = read_usize(state, (index - 1) * 8);
        usize mixed = (read_usize(state, index * 8) ^ ((previous ^ (previous >> 30)) * 1566083941));
        write_usize(state, index * 8, (mixed + 4294967296 - index) & 4294967295);
        index = index + 1;
        if index >= 624 { write_usize(state, 0, read_usize(state, 4984)); index = 1; }
        count = count - 1;
    }
    write_usize(state, 0, 2147483648); write_usize(state, 4992, 624);
}

unsafe usize sh39_content_gate_mt_word(ptr byte state) {
    usize index = read_usize(state, 4992);
    if index >= 624 {
        usize cursor = 0;
        while cursor < 624 {
            usize value = (read_usize(state, cursor * 8) & 2147483648) |
                (read_usize(state, ((cursor + 1) % 624) * 8) & 2147483647);
            usize mixed = read_usize(state, ((cursor + 397) % 624) * 8) ^ (value >> 1);
            if value % 2 != 0 { mixed = mixed ^ 2567483615; }
            write_usize(state, cursor * 8, mixed); cursor = cursor + 1;
        }
        index = 0;
    }
    usize result = read_usize(state, index * 8); write_usize(state, 4992, index + 1);
    result = result ^ (result >> 11);
    result = result ^ ((result << 7) & 2636928640);
    result = result ^ ((result << 15) & 4022730752);
    return (result ^ (result >> 18)) & 4294967295;
}

unsafe usize sh39_content_gate_randbelow(ptr byte state, usize maximum) {
    usize bits = 0; usize value = maximum;
    while value != 0 { bits = bits + 1; value = value >> 1; }
    usize result = maximum;
    while result >= maximum { result = sh39_content_gate_mt_word(state) >> (32 - bits); }
    return result;
}

unsafe bool sh39_content_gate_roundtrip(ref DBuffer raw) {
    DBuffer first = d_buffer_create(raw.length + raw.length / 128 + 16);
    DBuffer second = d_buffer_create(raw.length + raw.length / 128 + 16);
    DBuffer decoded = d_buffer_create(raw.length + 1);
    bool valid = first.data != null && second.data != null && decoded.data != null &&
        sh39_resources_compress(raw.data, raw.length, first) && sh39_resources_compress(raw.data, raw.length, second) &&
        d_buffer_text(first) == d_buffer_text(second) &&
        sh39_resources_decompress(first.data, first.length, raw.length, decoded) && d_buffer_text(decoded) == d_buffer_text(raw);
    d_buffer_destroy(first); d_buffer_destroy(second); d_buffer_destroy(decoded); return valid;
}

unsafe bool sh39_content_gate_vectors(ref Sh39ContentGate gate) {
    ptr byte random = memory.alloc(625 * 8); if random == null { return false; } scope memory.free(random);
    sh39_content_gate_mt_seed(random);
    DBuffer raw = d_buffer_create(262145); ptr byte raw_owner = reinterpret(ptr byte, &raw); scope d_buffer_destroy_owner(raw_owner);
    if raw.data == null { return false; }
    usize index = 0;
    while index < 126 {
        raw.length = 0; raw.ok = true;
        if index == 1 { d_put(raw, "a"); }
        if index == 2 { d_put(raw, "abcXabcY"); }
        if index == 3 { usize at = 0; while at < 262144 { d_put_byte(raw, 97); at = at + 1; } }
        if index == 4 { usize at = 0; while at < 76800 { d_put_byte(raw, cast(u8, at % 256)); at = at + 1; } }
        if index == 5 { usize at = 0; while at < 1024 { d_put(raw, "repeated words and spaces \n"); at = at + 1; } }
        if index >= 6 {
            usize size = sh39_content_gate_randbelow(random, 8192);
            usize[4] alphabets = {2, 8, 64, 256}; usize alphabet = alphabets[sh39_content_gate_randbelow(random, 4)];
            usize at = 0; while at < size { d_put_byte(raw, cast(u8, sh39_content_gate_randbelow(random, alphabet))); at = at + 1; }
        }
        bool valid = raw.ok && sh39_content_gate_roundtrip(raw);
        sh39_content_gate_assert(gate, valid, "retained round-trip and repeated compression vector");
        if !valid { return false; }
        index = index + 1;
    }
    DBuffer packed = d_buffer_create(655361); DBuffer decoded = d_buffer_create(262145);
    ptr byte packed_owner = reinterpret(ptr byte, &packed); scope d_buffer_destroy_owner(packed_owner);
    ptr byte decoded_owner = reinterpret(ptr byte, &decoded); scope d_buffer_destroy_owner(decoded_owner);
    text hostile = "00\080\08001\0800000\080ffff\00041\0\0\0\0";
    usize[9] expected = {1, 3, 3, 3, 3, 0, 1, 262145, 0};
    index = 0;
    while index < 9 {
        packed.length = 0; packed.ok = true;
        usize cursor = 0;
        while cursor < text.byte_length(sh39_ci_table_value(hostile, index)) {
            usize value = lsp_hex_value(byte_at_or_zero(sh39_ci_table_value(hostile, index), cursor)) * 16 + lsp_hex_value(byte_at_or_zero(sh39_ci_table_value(hostile, index), cursor + 1));
            d_put_byte(packed, cast(u8, value)); cursor = cursor + 2;
        }
        if index == 8 { while packed.length < 655361 { d_put_byte(packed, 120); } }
        bool rejected = !sh39_resources_decompress(packed.data, packed.length, expected[index], decoded);
        sh39_content_gate_assert(gate, rejected, "retained hostile decoder vector");
        if !rejected { return false; }
        index = index + 1;
    }
    raw.length = 0; d_put(raw, "abcXabcY"); packed.length = 0;
    bool zero_gain = sh39_resources_compress(raw.data, raw.length, packed) && packed.length == 9;
    sh39_content_gate_assert(gate, zero_gain, "zero-gain references must not split literals"); return zero_gain;
}
