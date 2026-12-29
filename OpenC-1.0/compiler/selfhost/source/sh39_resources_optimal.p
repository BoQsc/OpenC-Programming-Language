import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_resources_optimal_matches(ptr byte raw, usize length, ptr byte heads, ptr byte previous, ptr byte longest, ptr byte distances) {
    usize bucket = 0; while bucket < 65536 { write_usize(heads, bucket * 8, 0); bucket = bucket + 1; }
    usize at = 0;
    while at < length {
        usize best = 0; usize distance = 0;
        if at + 3 <= length {
            usize key = sh39_resources_key(raw, at); usize hash = ((key * 2654435761) >> 8) & 65535; usize link = read_usize(heads, hash * 8); usize candidates = 0;
            while link != 0 && candidates < 256 {
                usize earlier = link - 1; usize delta = at - earlier; if delta > 65535 { break; }
                if sh39_resources_key(raw, earlier) == key {
                    candidates = candidates + 1; usize count = 3;
                    while count < 130 && at + count < length && *(raw + earlier + count) == *(raw + at + count) { count = count + 1; }
                    if count > best { best = count; distance = delta; } if best == 130 { break; }
                }
                link = read_usize(previous, earlier * 8);
            }
            write_usize(previous, at * 8, read_usize(heads, hash * 8)); write_usize(heads, hash * 8, at + 1);
        }
        if best < 4 { best = 0; distance = 0; }
        *(longest + at) = cast_unchecked(byte, cast(u8, best)); *(distances + at * 2) = cast_unchecked(byte, cast(u8, distance & 255)); *(distances + at * 2 + 1) = cast_unchecked(byte, cast(u8, distance >> 8)); at = at + 1;
    }
    return true;
}

unsafe bool sh39_resources_compress_optimal(ptr byte raw, usize length, ref DBuffer packed) {
    if length > 262144 || raw == null || packed.data == null { return false; }
    ptr byte heads = memory.alloc(524288); ptr byte previous = memory.alloc((length + 1) * 8); ptr byte longest = memory.alloc(length + 1); ptr byte distances = memory.alloc(length * 2 + 2);
    ptr byte costs = memory.alloc((length + 1) * 8); ptr byte choices = memory.alloc(length + 1);
    if heads == null || previous == null || longest == null || distances == null || costs == null || choices == null { memory.free(heads); memory.free(previous); memory.free(longest); memory.free(distances); memory.free(costs); memory.free(choices); return false; }
    scope memory.free(heads); scope memory.free(previous); scope memory.free(longest); scope memory.free(distances); scope memory.free(costs); scope memory.free(choices);
    if !sh39_resources_optimal_matches(raw, length, heads, previous, longest, distances) { return false; }
    write_usize(costs, length * 8, 0); usize at = length;
    while at != 0 {
        at = at - 1; usize best = 2 + read_usize(costs, (at + 1) * 8); usize selected = 0; usize count = 2;
        while count <= 128 && count <= length - at {
            usize cost = 1 + count + read_usize(costs, (at + count) * 8); if cost < best { best = cost; selected = count - 1; } count = count + 1;
        }
        usize maximum = cast(usize, cast(u8, *(longest + at))); count = 4;
        while count <= maximum {
            usize cost = 3 + read_usize(costs, (at + count) * 8); if cost < best { best = cost; selected = 128 + count - 3; } count = count + 1;
        }
        write_usize(costs, at * 8, best); *(choices + at) = cast_unchecked(byte, cast(u8, selected));
    }
    packed.length = 0; packed.ok = true; at = 0;
    while at < length && packed.ok {
        usize selected = cast(usize, cast(u8, *(choices + at)));
        if selected < 128 { usize count = selected + 1; sh39_resources_literals(packed, raw, at, count); at = at + count; }
        else {
            usize count = selected - 128 + 3; usize distance = cast(usize, cast(u8, *(distances + at * 2))) | (cast(usize, cast(u8, *(distances + at * 2 + 1))) << 8);
            if distance == 0 || distance > at || count > length - at { packed.ok = false; break; }
            d_put_byte(packed, cast(u8, selected)); d_put_byte(packed, cast(u8, distance & 255)); d_put_byte(packed, cast(u8, distance >> 8)); at = at + count;
        }
    }
    return packed.ok && at == length && packed.length == read_usize(costs, 0);
}

unsafe bool sh39_resources_compress_compact(ptr byte raw, usize length, ref DBuffer packed) {
    if !sh39_resources_compress(raw, length, packed) { return false; }
    DBuffer optimal = d_buffer_create(length + length / 128 + 16); bool valid = sh39_resources_compress_optimal(raw, length, optimal);
    if valid && optimal.length < packed.length { packed.length = 0; d_put_raw(packed, optimal.data, optimal.length); }
    valid = valid && packed.ok; d_buffer_destroy(optimal); return valid;
}

unsafe i32 sh39_resources_codec_check_command() {
    if process.argument_count() != 2 { return 64; }
    bool passed = sh39_resources_codec_tests(); if passed { io.println("resource codec legacy goldens and compact round trips: PASS"); return 0; }
    io.error("resource codec checks: FAIL\n"); return 1;
}
