import system.memory;
import system.text;

unsafe usize sh39_resources_key(ptr byte raw, usize at) {
    return cast(usize, *(raw + at)) | (cast(usize, *(raw + at + 1)) << 8) |
        (cast(usize, *(raw + at + 2)) << 16);
}

unsafe void sh39_resources_literals(ref DBuffer packed, ptr byte raw, usize first, usize count) {
    if count == 0 { return; }
    d_put_byte(packed, cast(u8, count - 1));
    d_put_raw(packed, raw + first, count);
}

unsafe bool sh39_resources_compress(ptr byte raw, usize length, ref DBuffer packed) {
    if length > 262144 || raw == null || packed.data == null { return false; }
    ptr byte heads = memory.alloc(65536 * 8);
    ptr byte previous = memory.alloc((length + 1) * 8);
    if heads == null || previous == null {
        memory.free(heads); memory.free(previous); return false;
    }
    scope memory.free(heads); scope memory.free(previous);
    usize bucket = 0;
    while bucket < 65536 { write_usize(heads, bucket * 8, 0); bucket = bucket + 1; }
    packed.length = 0; packed.ok = true;
    usize at = 0; usize literal_start = 0; usize literals = 0;
    while at < length && packed.ok {
        usize best = 0; usize distance = 0;
        if at + 3 <= length {
            usize key = sh39_resources_key(raw, at);
            usize hash = ((key * 2654435761) >> 8) & 65535;
            usize link = read_usize(heads, hash * 8);
            usize candidates = 0;
            while link != 0 && candidates < 256 {
                usize earlier = link - 1;
                usize delta = at - earlier;
                if delta > 65535 { break; }
                if sh39_resources_key(raw, earlier) == key {
                    candidates = candidates + 1;
                    usize count = 3;
                    while count < 130 && at + count < length &&
                        *(raw + earlier + count) == *(raw + at + count) { count = count + 1; }
                    if count > best { best = count; distance = delta; }
                    if best == 130 { break; }
                }
                link = read_usize(previous, earlier * 8);
            }
        }
        usize used = 1;
        if best >= 4 {
            used = best;
            sh39_resources_literals(packed, raw, literal_start, literals); literals = 0;
            d_put_byte(packed, cast(u8, 128 + best - 3));
            d_put_byte(packed, cast(u8, distance & 255));
            d_put_byte(packed, cast(u8, distance >> 8));
        } else {
            if literals == 0 { literal_start = at; }
            literals = literals + 1;
            if literals == 128 { sh39_resources_literals(packed, raw, literal_start, literals); literals = 0; }
        }
        usize index = at;
        while index < at + used {
            if index + 3 <= length {
                usize key = sh39_resources_key(raw, index);
                usize hash = ((key * 2654435761) >> 8) & 65535;
                write_usize(previous, index * 8, read_usize(heads, hash * 8));
                write_usize(heads, hash * 8, index + 1);
            }
            index = index + 1;
        }
        at = at + used;
    }
    sh39_resources_literals(packed, raw, literal_start, literals);
    return packed.ok;
}

unsafe bool sh39_resources_decompress(ptr byte packed, usize length, usize expected, ref DBuffer raw) {
    raw.length = 0; raw.ok = true;
    if expected > 262144 || length > 655360 || expected > raw.capacity ||
        raw.data == null || packed == null { return false; }
    usize at = 0;
    while at < length {
        usize token = cast(usize, *(packed + at)); at = at + 1;
        usize count = token + 1;
        if token >= 128 { count = token - 128 + 3; }
        if count > expected - raw.length { return false; }
        if token < 128 {
            if count > length - at { return false; }
            d_put_raw(raw, packed + at, count); at = at + count;
        } else {
            if length - at < 2 { return false; }
            usize delta = cast(usize, *(packed + at)) | (cast(usize, *(packed + at + 1)) << 8);
            at = at + 2;
            if delta == 0 || delta > raw.length { return false; }
            usize index = 0;
            while index < count {
                d_put_byte(raw, cast(u8, *(raw.data + raw.length - delta))); index = index + 1;
            }
        }
    }
    return raw.ok && raw.length == expected;
}

unsafe void sh39_resources_base64(ref DBuffer output, ptr byte raw, usize length) {
    DBuffer hexadecimal = d_buffer_create(length * 2 + 1);
    ptr byte hexadecimal_owner = reinterpret(ptr byte, &hexadecimal); scope d_buffer_destroy_owner(hexadecimal_owner);
    if hexadecimal.data == null { output.ok = false; return; }
    usize at = 0;
    while at < length {
        usize value = cast(usize, *(raw + at));
        d_put(hexadecimal, project_hex_digit(value / 16));
        d_put(hexadecimal, project_hex_digit(value % 16));
        at = at + 1;
    }
    if !hexadecimal.ok { output.ok = false; return; }
    sh39_content_encode_literal(d_buffer_text(hexadecimal), output);
}

unsafe void sh39_resources_ascii85(ref DBuffer output, ptr byte raw, usize length) {
    sh39_resources_fixed85(output, raw, length, false);
}

unsafe void sh39_resources_q85(ref DBuffer output, ptr byte raw, usize length) {
    sh39_resources_fixed85(output, raw, length, true);
}

unsafe void sh39_resources_fixed85(ref DBuffer output, ptr byte raw, usize length, bool safe) {
    if length > 262144 || (raw == null && length != 0) { output.ok = false; return; }
    if safe { d_put(output, "q85:"); } else { d_put(output, "a85:"); }
    d_put_byte(output, cast(u8, 48 + (4 - length % 4) % 4));
    usize cursor = 0;
    while cursor < length {
        usize word = 0; usize index = 0;
        while index < 4 {
            word = word << 8;
            if cursor + index < length { word = word | cast(usize, cast(u8, *(raw + cursor + index))); }
            index = index + 1;
        }
        usize place = 52200625; index = 0;
        while index < 5 {
            usize digit = word / place; usize character = 33 + digit;
            if safe { if digit >= 1 { character = character + 1; } if digit >= 58 { character = character + 1; } }
            d_put_byte(output, cast(u8, character)); word = word % place; place = place / 85; index = index + 1;
        }
        cursor = cursor + 4;
    }
}
