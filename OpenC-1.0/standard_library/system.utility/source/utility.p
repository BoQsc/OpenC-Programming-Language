import system.memory;
import system.text;

export struct Instant { u64 milliseconds; }
export struct Deadline { u64 monotonic_milliseconds; }
export struct WallTime { i64 unix_milliseconds; }

external(c, "GetTickCount64") u64 clock_ticks();
external(c, "GetSystemTimeAsFileTime") unsafe void clock_wall(ptr byte output);
external(c, "Sleep") unsafe void clock_sleep(u32 milliseconds);
external(c, "BCryptGenRandom") unsafe i32 system_random(usize algorithm, ptr byte output, u32 count, u32 flags);

export usize byte_limit() { return 1048576; }
export u64 deadline_limit_ms() { return 86400000; }
export u64 sleep_limit_ms() { return 300000; }

u8 load_byte(ref const memory.Bytes value, usize index) { unsafe { return cast(u8, *(value.data + index)); } }
void store_byte(ref memory.Bytes value, usize index, u8 character) { unsafe { *(value.data + index) = cast(byte, character); } }
u8 text_byte(text value, usize index) { u8 character; status read = text.byte_at(value, index, out character); if !read.ok { return 0; } return character; }

export Instant monotonic() { u64 ticks; unsafe { ticks = clock_ticks(); } return Instant{milliseconds = ticks}; }

export status elapsed(Instant start, out u64 milliseconds) {
    Instant now = monotonic(); if now.milliseconds < start.milliseconds { return status{code = 2}; }
    milliseconds = now.milliseconds - start.milliseconds; return status{code = 0};
}

export status deadline(u64 milliseconds, out Deadline result) {
    if milliseconds > deadline_limit_ms() { return status{code = 2}; }
    Instant now = monotonic();
    u64 maximum = 18446744073709551615;
    if now.milliseconds > maximum - milliseconds { return status{code = 2}; }
    result = Deadline{monotonic_milliseconds = now.milliseconds + milliseconds}; return status{code = 0};
}

export u64 remaining(Deadline value) {
    Instant now = monotonic(); if now.milliseconds >= value.monotonic_milliseconds { return 0; }
    return value.monotonic_milliseconds - now.milliseconds;
}

export bool expired(Deadline value) { return remaining(value) == 0; }

export status wall_time(out WallTime result) {
    memory.Bytes buffer; status allocated = memory.allocate(8, out buffer); if !allocated.ok { return allocated; } scope memory.bytes_destroy(buffer);
    unsafe { clock_wall(buffer.data); }
    u64 ticks = 0; usize index = 0;
    while index < 8 { ticks = ticks | (cast(u64, load_byte(buffer, index)) << cast(u32, index * 8)); index = index + 1; }
    i64 milliseconds = cast(i64, ticks / 10000) - 11644473600000;
    result = WallTime{unix_milliseconds = milliseconds}; return status{code = 0};
}

export status sleep(u64 milliseconds) {
    if milliseconds > sleep_limit_ms() { return status{code = 2}; }
    unsafe { clock_sleep(cast(u32, milliseconds)); } return status{code = 0};
}

export status random_bytes(usize count, out memory.Bytes result) {
    if count > byte_limit() { return status{code = 2}; }
    memory.Bytes buffer; status allocated = memory.allocate(count, out buffer); if !allocated.ok { return allocated; }
    if count != 0 {
        i32 generated; unsafe { generated = system_random(0, buffer.data, cast(u32, count), 2); }
        if generated != 0 { memory.bytes_destroy(buffer); return status{code = 3}; }
    }
    result = buffer; return status{code = 0};
}

u8 hex_digit(u8 value) { if value < 10 { return value + 48; } return value + 87; }
i32 hex_value(u8 value) {
    if value >= 48 && value <= 57 { return cast(i32, value - 48); }
    if value >= 65 && value <= 70 { return cast(i32, value - 55); }
    if value >= 97 && value <= 102 { return cast(i32, value - 87); } return -1;
}

export status hex_encode(ref const memory.Bytes value, out text result) {
    if value.length > byte_limit() / 2 { return status{code = 2}; }
    memory.Bytes buffer; status allocated = memory.allocate(value.length * 2, out buffer); if !allocated.ok { return allocated; } scope memory.bytes_destroy(buffer);
    usize index = 0;
    while index < value.length {
        u8 character = load_byte(value, index); store_byte(buffer, index * 2, hex_digit(character >> 4)); store_byte(buffer, index * 2 + 1, hex_digit(character & 15)); index = index + 1;
    }
    return text.decode_utf8(buffer, out result);
}

export status hex_decode(text value, out memory.Bytes result) {
    usize length = text.byte_length(value); if length > byte_limit() { return status{code = 2}; } if length % 2 != 0 { return status{code = 1}; }
    usize index = 0;
    while index < length { if hex_value(text_byte(value, index)) < 0 { return status{code = 1}; } index = index + 1; }
    memory.Bytes buffer; status allocated = memory.allocate(length / 2, out buffer); if !allocated.ok { return allocated; }
    index = 0;
    while index < length / 2 {
        store_byte(buffer, index, cast(u8, hex_value(text_byte(value, index * 2)) * 16 + hex_value(text_byte(value, index * 2 + 1)))); index = index + 1;
    }
    result = buffer; return status{code = 0};
}

u8 base64_digit(u32 value) {
    if value < 26 { return cast(u8, value + 65); } if value < 52 { return cast(u8, value - 26 + 97); }
    if value < 62 { return cast(u8, value - 52 + 48); } if value == 62 { return 43; } return 47;
}

i32 base64_value(u8 value) {
    if value >= 65 && value <= 90 { return cast(i32, value - 65); }
    if value >= 97 && value <= 122 { return cast(i32, value - 97 + 26); }
    if value >= 48 && value <= 57 { return cast(i32, value - 48 + 52); }
    if value == 43 { return 62; } if value == 47 { return 63; } return -1;
}

export status base64_encode(ref const memory.Bytes value, out text result) {
    if value.length > byte_limit() / 4 * 3 { return status{code = 2}; }
    usize length = (value.length + 2) / 3 * 4;
    memory.Bytes buffer; status allocated = memory.allocate(length, out buffer); if !allocated.ok { return allocated; } scope memory.bytes_destroy(buffer);
    usize index = 0; usize written = 0;
    while index < value.length {
        usize left = value.length - index; u32 block = cast(u32, load_byte(value, index)) << 16;
        if left > 1 { block = block | (cast(u32, load_byte(value, index + 1)) << 8); }
        if left > 2 { block = block | cast(u32, load_byte(value, index + 2)); }
        store_byte(buffer, written, base64_digit((block >> 18) & 63)); store_byte(buffer, written + 1, base64_digit((block >> 12) & 63));
        u8 third = 61; u8 fourth = 61; if left > 1 { third = base64_digit((block >> 6) & 63); } if left > 2 { fourth = base64_digit(block & 63); }
        store_byte(buffer, written + 2, third); store_byte(buffer, written + 3, fourth);
        index = index + 3; written = written + 4;
    }
    return text.decode_utf8(buffer, out result);
}

export status base64_decode(text value, out memory.Bytes result) {
    usize length = text.byte_length(value); if length > byte_limit() { return status{code = 2}; } if length % 4 != 0 { return status{code = 1}; }
    usize padding = 0;
    if length != 0 { if text_byte(value, length - 1) == 61 { padding = 1; } if text_byte(value, length - 2) == 61 { padding = padding + 1; } }
    usize index = 0;
    while index < length {
        u8 character = text_byte(value, index);
        if index < length - padding { if base64_value(character) < 0 { return status{code = 1}; } }
        else { if character != 61 { return status{code = 1}; } }
        index = index + 1;
    }
    if padding == 2 { if (cast(u32, base64_value(text_byte(value, length - 3))) & 15) != 0 { return status{code = 1}; } }
    if padding == 1 { if (cast(u32, base64_value(text_byte(value, length - 2))) & 3) != 0 { return status{code = 1}; } }
    usize count = length / 4 * 3 - padding;
    memory.Bytes buffer; status allocated = memory.allocate(count, out buffer); if !allocated.ok { return allocated; }
    index = 0; usize written = 0;
    while index < length {
        u32 block = 0; usize part = 0;
        while part < 4 { u8 character = text_byte(value, index + part); u32 digit = 0; if character != 61 { digit = cast(u32, base64_value(character)); } block = (block << 6) | digit; part = part + 1; }
        if written < count { store_byte(buffer, written, cast(u8, (block >> 16) & 255)); written = written + 1; }
        if written < count { store_byte(buffer, written, cast(u8, (block >> 8) & 255)); written = written + 1; }
        if written < count { store_byte(buffer, written, cast(u8, block & 255)); written = written + 1; }
        index = index + 4;
    }
    result = buffer; return status{code = 0};
}

u32 add_words(u32 first, u32 second, u32 third, u32 fourth, u32 fifth) {
    return cast(u32, (cast(u64, first) + cast(u64, second) + cast(u64, third) + cast(u64, fourth) + cast(u64, fifth)) & 4294967295);
}

u32 rotate(u32 value, u32 count) { return (value >> count) | cast(u32, (cast(u64, value) << (32 - count)) & 4294967295); }

u32 load_word(ref const memory.Bytes value, usize index) {
    return (cast(u32, load_byte(value, index)) << 24) | (cast(u32, load_byte(value, index + 1)) << 16) | (cast(u32, load_byte(value, index + 2)) << 8) | cast(u32, load_byte(value, index + 3));
}

void store_word(ref memory.Bytes value, usize index, u32 word) {
    store_byte(value, index, cast(u8, (word >> 24) & 255)); store_byte(value, index + 1, cast(u8, (word >> 16) & 255));
    store_byte(value, index + 2, cast(u8, (word >> 8) & 255)); store_byte(value, index + 3, cast(u8, word & 255));
}

export resource Sha256 {
    memory.Bytes buffer;
    u64 total;
    u64 limit;
    usize used;
    bool finished;
}

export status sha256_begin(u64 byte_limit, out Sha256 result) {
    if byte_limit > 2305843009213693951 { return status{code = 2}; }
    memory.Bytes buffer;
    status allocated = memory.allocate(96, out buffer);
    if !allocated.ok { return allocated; }
    u32[8] initial = {1779033703,3144134277,1013904242,2773480762,1359893119,2600822924,528734635,1541459225};
    usize index = 0;
    while index < 8 { store_word(buffer, index * 4, initial[index]); index = index + 1; }
    result = Sha256{own buffer = buffer, total = 0, limit = byte_limit, used = 0, finished = false};
    return status{code = 0};
}

export void sha256_destroy(own Sha256 value) { memory.bytes_destroy(value.buffer); }

void sha256_block(ref Sha256 hash) {
    u32[64] constants = {1116352408,1899447441,3049323471,3921009573,961987163,1508970993,2453635748,2870763221,3624381080,310598401,607225278,1426881987,1925078388,2162078206,2614888103,3248222580,3835390401,4022224774,264347078,604807628,770255983,1249150122,1555081692,1996064986,2554220882,2821834349,2952996808,3210313671,3336571891,3584528711,113926993,338241895,666307205,773529912,1294757372,1396182291,1695183700,1986661051,2177026350,2456956037,2730485921,2820302411,3259730800,3345764771,3516065817,3600352804,4094571909,275423344,430227734,506948616,659060556,883997877,958139571,1322822218,1537002063,1747873779,1955562222,2024104815,2227730452,2361852424,2428436474,2756734187,3204031479,3329325298};
    u32[64] schedule = {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0};
    usize index = 0;
    while index < 16 { schedule[index] = load_word(hash.buffer, 32 + index * 4); index = index + 1; }
        while index < 64 {
            u32 earlier = schedule[index - 15]; u32 later = schedule[index - 2];
            u32 first_sigma = rotate(earlier, 7) ^ rotate(earlier, 18) ^ (earlier >> 3);
            u32 second_sigma = rotate(later, 17) ^ rotate(later, 19) ^ (later >> 10);
            schedule[index] = add_words(schedule[index - 16], first_sigma, schedule[index - 7], second_sigma, 0); index = index + 1;
        }
        u32 first = load_word(hash.buffer, 0); u32 second = load_word(hash.buffer, 4); u32 third = load_word(hash.buffer, 8); u32 fourth = load_word(hash.buffer, 12);
        u32 fifth = load_word(hash.buffer, 16); u32 sixth = load_word(hash.buffer, 20); u32 seventh = load_word(hash.buffer, 24); u32 eighth = load_word(hash.buffer, 28);
        index = 0;
        while index < 64 {
            u32 sigma = rotate(fifth, 6) ^ rotate(fifth, 11) ^ rotate(fifth, 25);
            u32 choose = (fifth & sixth) ^ ((~fifth) & seventh);
            u32 temporary = add_words(eighth, sigma, choose, constants[index], schedule[index]);
            u32 other_sigma = rotate(first, 2) ^ rotate(first, 13) ^ rotate(first, 22);
            u32 majority = (first & second) ^ (first & third) ^ (second & third);
            u32 other = add_words(other_sigma, majority, 0, 0, 0);
            eighth = seventh; seventh = sixth; sixth = fifth; fifth = add_words(fourth, temporary, 0, 0, 0);
            fourth = third; third = second; second = first; first = add_words(temporary, other, 0, 0, 0);
            index = index + 1;
        }
        store_word(hash.buffer, 0, add_words(load_word(hash.buffer, 0), first, 0, 0, 0)); store_word(hash.buffer, 4, add_words(load_word(hash.buffer, 4), second, 0, 0, 0)); store_word(hash.buffer, 8, add_words(load_word(hash.buffer, 8), third, 0, 0, 0)); store_word(hash.buffer, 12, add_words(load_word(hash.buffer, 12), fourth, 0, 0, 0));
        store_word(hash.buffer, 16, add_words(load_word(hash.buffer, 16), fifth, 0, 0, 0)); store_word(hash.buffer, 20, add_words(load_word(hash.buffer, 20), sixth, 0, 0, 0)); store_word(hash.buffer, 24, add_words(load_word(hash.buffer, 24), seventh, 0, 0, 0)); store_word(hash.buffer, 28, add_words(load_word(hash.buffer, 28), eighth, 0, 0, 0));
}

export status sha256_update(ref Sha256 hash, ref const memory.Bytes chunk, usize start, usize count) {
    if hash.finished { return status{code = 5}; }
    if start > chunk.length || count > chunk.length - start { return status{code = 6}; }
    if cast(u64, count) > hash.limit - hash.total { return status{code = 2}; }
    usize index = 0;
    while index < count {
        store_byte(hash.buffer, 32 + hash.used, load_byte(chunk, start + index));
        hash.used = hash.used + 1;
        if hash.used == 64 { sha256_block(hash); hash.used = 0; }
        index = index + 1;
    }
    hash.total = hash.total + cast(u64, count);
    return status{code = 0};
}

export status sha256_finish(ref Sha256 hash, out memory.Bytes result) {
    if hash.finished { return status{code = 5}; }
    memory.Bytes digest;
    status allocated = memory.allocate(32, out digest);
    if !allocated.ok { return allocated; }
    store_byte(hash.buffer, 32 + hash.used, 128);
    usize index = hash.used + 1;
    while index < 64 { store_byte(hash.buffer, 32 + index, 0); index = index + 1; }
    if hash.used >= 56 {
        sha256_block(hash);
        index = 0;
        while index < 64 { store_byte(hash.buffer, 32 + index, 0); index = index + 1; }
    }
    u64 bits = hash.total * 8;
    index = 0;
    while index < 8 { store_byte(hash.buffer, 95 - index, cast(u8, (bits >> cast(u32, index * 8)) & 255)); index = index + 1; }
    sha256_block(hash);
    memory.copy(digest, hash.buffer, 32);
    hash.finished = true;
    result = digest;
    return status{code = 0};
}

export status sha256(ref const memory.Bytes value, out memory.Bytes result) {
    if value.length > byte_limit() { return status{code = 2}; }
    Sha256 hash;
    status created = sha256_begin(cast(u64, value.length), out hash);
    if !created.ok { return created; }
    scope sha256_destroy(hash);
    status updated = sha256_update(hash, value, 0, value.length);
    if !updated.ok { return updated; }
    return sha256_finish(hash, out result);
}
