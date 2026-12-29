import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
unsafe usize sh39_json_integer(text source, text name) {
    text raw = sh39_json_field(source, name);
    usize index = 0;
    usize result = 0;
    if raw == "" { return ~cast(usize, 0); }
    while index < text.byte_length(raw) {
        u8 digit = byte_at_or_zero(raw, index);
        if digit < 48 || digit > 57 || result > (~cast(usize, 0) - 9) / 10 { return ~cast(usize, 0); }
        result = result * 10 + cast(usize, digit - 48);
        index = index + 1;
    }
    return result;
}

bool native_contains(text value, text expected) {
    return native_find(value, expected) <= text.byte_length(value);
}

struct Sh39PlatformPe { usize optional_offset; usize table; usize sections; usize headers; bool valid; }

unsafe usize sh39_platform_section(ref DBuffer bytes, ref Sh39PlatformPe image, text name) {
    usize index = 0; while image.valid && index < image.sections {
        usize at = image.table + index * 40; usize length = 0; while length < 8 && *(bytes.data + at + length) != cast(byte, 0) { length = length + 1; }
        if text.from_utf8(bytes.data + at, length) == name { return at; } index = index + 1;
    }
    return bytes.length;
}

unsafe usize sh39_platform_number(ref DBuffer bytes, usize offset, usize width) {
    if !sh39_platform_span(bytes, offset, width) || width > 8 { return 0; } return sh39_host_number(bytes.data, offset, width);
}

unsafe bool sh39_platform_span(ref DBuffer bytes, usize offset, usize length) { return bytes.ok && offset <= bytes.length && length <= bytes.length - offset; }

unsafe usize sh39_library_find_bytes(ptr byte source, usize length, ref DBuffer wanted) {
    if wanted.length > length || wanted.length == 0 { return length; } usize offset = 0;
    while offset <= length - wanted.length { usize index = 0; while index < wanted.length && *(source + offset + index) == *(wanted.data + index) { index = index + 1; } if index == wanted.length { return offset; } offset = offset + 1; } return length;
}

unsafe bool sh39_library_unhex(text value, ref DBuffer output) {
    if text.byte_length(value) % 2 != 0 { return false; } usize cursor = 0;
    while cursor < text.byte_length(value) {
        usize high = sh39_library_digit(byte_at_or_zero(value, cursor)); usize low = sh39_library_digit(byte_at_or_zero(value, cursor + 1));
        if high > 15 || low > 15 { return false; } d_put_byte(output, cast(u8, high * 16 + low)); cursor = cursor + 2;
    }
    return output.ok;
}

unsafe Sh39PlatformPe sh39_platform_pe(ref DBuffer bytes) {
    Sh39PlatformPe image = Sh39PlatformPe{optional_offset = 0, table = 0, sections = 0, headers = 0, valid = false};
    if !sh39_platform_span(bytes, 0, 64) || sh39_platform_number(bytes, 0, 2) != 23117 { return image; }
    usize signature = sh39_platform_number(bytes, 60, 4);
    if !sh39_platform_span(bytes, signature, 24) || sh39_platform_number(bytes, signature, 4) != 17744 || sh39_platform_number(bytes, signature + 4, 2) != 34404 { return image; }
    image.optional_offset = signature + 24; usize optional_size = sh39_platform_number(bytes, signature + 20, 2);
    if optional_size != 240 || !sh39_platform_span(bytes, image.optional_offset, optional_size) || sh39_platform_number(bytes, image.optional_offset, 2) != 523 || sh39_platform_number(bytes, image.optional_offset + 108, 4) < 16 { return image; }
    image.table = image.optional_offset + optional_size; image.sections = sh39_platform_number(bytes, signature + 6, 2); image.headers = sh39_platform_number(bytes, image.optional_offset + 60, 4);
    if image.sections == 0 || image.sections > 96 || image.headers > bytes.length || !sh39_platform_span(bytes, image.table, image.sections * 40) { return image; }
    usize index = 0; while index < image.sections {
        usize at = image.table + index * 40;
        if !sh39_platform_span(bytes, sh39_platform_number(bytes, at + 20, 4), sh39_platform_number(bytes, at + 16, 4)) { return image; }
        index = index + 1;
    }
    image.valid = true; return image;
}

unsafe bool sh39_platform_bind(text root, text relative, ref DBuffer bindings) {
    return sh39_library_hash_input(sh39_library_join(root, relative), 33554432, bindings);
}

unsafe bool sh39_library_write(text filename, ref DBuffer data) {
    if !data.ok { return false; } status written = file.write_bytes(filename, data.data, data.length); return written.ok;
}

unsafe void sh39_library_json(ref DBuffer report, text value) { sh39_host_json(report, value); }

unsafe bool sh39_library_remove(text filename) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    usize returned = 0; usize[1] arguments = {sh28_platform_word(wide)};
    status called = sh39_host_call("DeleteFileW", reinterpret(ptr byte, &arguments), 1, returned); return called.ok && returned != 0;
}

// Small, private Win64 bridge. The native backend replaces these bodies;
// the portable bodies permit bootstrap continuity with a prior OpenC seed.
unsafe usize sh28_platform_word(ptr byte value) { return 0; }

unsafe status sh39_host_call(text name, ptr byte arguments, usize count, ref usize result) {
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library); if !opened.ok { return opened; }
    scope sh28_platform_library_close(library);
    usize address; status resolved = sh28_platform_symbol(library, name, out address); if !resolved.ok { return resolved; }
    result = sh28_platform_call(address, arguments, count); return status{code = 0};
}

unsafe void sh39_host_json(ref DBuffer report, text value) {
    d_put_byte(report, 34); usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, cursor); cursor = cursor + 1;
        if character == 34 || character == 92 { d_put_byte(report, 92); d_put_byte(report, character); }
        else if character < 32 {
            d_put(report, "\\u00");
            u8 high = character >> 4; u8 low = character & 15;
            if high < 10 { d_put_byte(report, high + 48); } else { d_put_byte(report, high + 87); }
            if low < 10 { d_put_byte(report, low + 48); } else { d_put_byte(report, low + 87); }
        } else { d_put_byte(report, character); }
    }
    d_put_byte(report, 34);
}

unsafe bool sh39_library_hash_input(text filename, usize limit, ref DBuffer bindings) {
    DBuffer source = sh39_library_read(filename, limit); DBuffer digest = d_buffer_create(65);
    if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    d_put(bindings, filename); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10);
    bool okay = source.ok && digest.ok && digest.length == 64 && bindings.ok; d_buffer_destroy(source); d_buffer_destroy(digest); return okay;
}

unsafe void winmd_sha256_hex(
    ptr byte data,
    usize length,
    ref DBuffer output
) {
    WinmdSha256 state = WinmdSha256{
        a = 1779033703, b = 3144134277, c = 1013904242,
        d = 2773480762, e = 1359893119, f = 2600822924,
        g = 528734635, h = 1541459225
    };
    ptr byte schedule = memory.alloc(64 * size_of(usize));
    usize blocks = length / 64;
    usize block = 0;
    while block < blocks {
        winmd_sha_process(state, data + block * 64, schedule);
        block = block + 1;
    }
    usize tail_length = length - blocks * 64;
    usize final_length = 64;
    if tail_length >= 56 { final_length = 128; }
    ptr byte final_blocks = memory.alloc(final_length);
    usize cursor = 0;
    while cursor < final_length {
        *(final_blocks + cursor) = cast(byte, 0);
        cursor = cursor + 1;
    }
    cursor = 0;
    while cursor < tail_length {
        *(final_blocks + cursor) = *(data + blocks * 64 + cursor);
        cursor = cursor + 1;
    }
    *(final_blocks + tail_length) = cast_unchecked(byte, cast(u8, 128));
    u64 bit_length = cast(u64, length) * cast(u64, 8);
    cursor = 0;
    while cursor < 8 {
        *(final_blocks + final_length - 1 - cursor) = cast_unchecked(
            byte, cast(u8, (bit_length >> (cursor * 8)) & cast(u64, 255))
        );
        cursor = cursor + 1;
    }
    winmd_sha_process(state, final_blocks, schedule);
    if final_length == 128 {
        winmd_sha_process(state, final_blocks + 64, schedule);
    }
    memory.free(final_blocks);
    memory.free(schedule);
    winmd_sha_put_word(output, state.a); winmd_sha_put_word(output, state.b);
    winmd_sha_put_word(output, state.c); winmd_sha_put_word(output, state.d);
    winmd_sha_put_word(output, state.e); winmd_sha_put_word(output, state.f);
    winmd_sha_put_word(output, state.g); winmd_sha_put_word(output, state.h);
}

struct WinmdSha256 {
    u32 a;
    u32 b;
    u32 c;
    u32 d;
    u32 e;
    u32 f;
    u32 g;
    u32 h;
}

unsafe void winmd_sha_process(
    ref WinmdSha256 state,
    ptr byte block,
    ptr byte schedule
) {
    usize index = 0;
    while index < 16 {
        winmd_sha_schedule_set(
            schedule, index, winmd_sha_block_word(block, index)
        );
        index = index + 1;
    }
    while index < 64 {
        u32 before_two = winmd_sha_schedule_word(schedule, index - 2);
        u32 before_fifteen = winmd_sha_schedule_word(schedule, index - 15);
        u32 s1 = winmd_sha_rotr(before_two, 17) ^
            winmd_sha_rotr(before_two, 19) ^ (before_two >> 10);
        u32 s0 = winmd_sha_rotr(before_fifteen, 7) ^
            winmd_sha_rotr(before_fifteen, 18) ^ (before_fifteen >> 3);
        winmd_sha_schedule_set(
            schedule, index,
            winmd_sha_add4(
                winmd_sha_schedule_word(schedule, index - 16),
                s0,
                winmd_sha_schedule_word(schedule, index - 7),
                s1
            )
        );
        index = index + 1;
    }
    u32 a = state.a; u32 b = state.b; u32 c = state.c; u32 d = state.d;
    u32 e = state.e; u32 f = state.f; u32 g = state.g; u32 h = state.h;
    index = 0;
    while index < 64 {
        u32 big_one = winmd_sha_rotr(e, 6) ^
            winmd_sha_rotr(e, 11) ^ winmd_sha_rotr(e, 25);
        u32 choose = (e & f) ^ ((~e) & g);
        u32 temporary_one = winmd_sha_add5(
            h, big_one, choose, winmd_sha_k(index),
            winmd_sha_schedule_word(schedule, index)
        );
        u32 big_zero = winmd_sha_rotr(a, 2) ^
            winmd_sha_rotr(a, 13) ^ winmd_sha_rotr(a, 22);
        u32 majority = (a & b) ^ (a & c) ^ (b & c);
        u32 temporary_two = winmd_sha_add2(big_zero, majority);
        h = g; g = f; f = e; e = winmd_sha_add2(d, temporary_one);
        d = c; c = b; b = a; a = winmd_sha_add2(temporary_one, temporary_two);
        index = index + 1;
    }
    state.a = winmd_sha_add2(state.a, a);
    state.b = winmd_sha_add2(state.b, b);
    state.c = winmd_sha_add2(state.c, c);
    state.d = winmd_sha_add2(state.d, d);
    state.e = winmd_sha_add2(state.e, e);
    state.f = winmd_sha_add2(state.f, f);
    state.g = winmd_sha_add2(state.g, g);
    state.h = winmd_sha_add2(state.h, h);
}

unsafe void winmd_sha_put_word(ref DBuffer output, u32 value) {
    usize shift = 28;
    while shift <= 28 {
        usize digit = cast(usize, (value >> shift) & cast(u32, 15));
        if digit < 10 { d_put_byte(output, cast(u8, 48 + digit)); }
        else { d_put_byte(output, cast(u8, 87 + digit)); }
        if shift == 0 { return; }
        shift = shift - 4;
    }
}

unsafe void winmd_sha_schedule_set(
    ptr byte schedule,
    usize index,
    u32 value
) {
    write_usize(schedule, index * size_of(usize), cast(usize, value));
}

unsafe u32 winmd_sha_block_word(
    ptr byte block,
    usize index
) {
    usize at = index * 4;
    return winmd_sha_shl(cast(u32, cast_unchecked(u8, *(block + at))), 24) |
        winmd_sha_shl(cast(u32, cast_unchecked(u8, *(block + at + 1))), 16) |
        winmd_sha_shl(cast(u32, cast_unchecked(u8, *(block + at + 2))), 8) |
        cast(u32, cast_unchecked(u8, *(block + at + 3)));
}

unsafe u32 winmd_sha_schedule_word(
    ptr byte schedule,
    usize index
) {
    return cast_unchecked(u32, read_usize(
        schedule, index * size_of(usize)
    ));
}

