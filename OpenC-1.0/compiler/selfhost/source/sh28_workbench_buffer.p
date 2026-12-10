import system.memory;
import system.text;

// Small, bounded owning byte buffer. Text views never outlive their owner.
struct Sh28Bytes { ptr byte data; usize length; usize capacity; bool ok; }
unsafe void sh28_bulk_move(ptr byte destination, ptr const byte source, usize count) {
    usize destination_address = memory.load_usize(reinterpret(ptr byte, &destination));
    usize source_address = memory.load_usize(reinterpret(ptr byte, &source));
    if destination_address <= source_address {
        usize offset = 0;
        while offset < count { *(destination + offset) = *(source + offset); offset = offset + 1; }
    } else {
        usize remaining = count;
        while remaining > 0 { remaining = remaining - 1; *(destination + remaining) = *(source + remaining); }
    }
}
unsafe void sh28_bulk_clear(ptr byte destination, usize count) {
    usize offset = 0;
    while offset < count { *(destination + offset) = cast(byte, 0); offset = offset + 1; }
}
unsafe void sh28_workbench_zero(ptr byte data, usize n) { sh28_bulk_clear(data,n); }
unsafe void sh28_workbench_copy(ptr byte to, ptr byte from, usize n) { sh28_bulk_move(to,from,n); }
unsafe void sh28_memmove(ptr byte to, ptr byte from, usize n, bool backward) {
    sh28_bulk_move(to,from,n);
}
unsafe Sh28Bytes sh28_bytes(usize capacity) {
    Sh28Bytes result = Sh28Bytes{data = memory.alloc(capacity + 1), length = 0, capacity = capacity, ok = true};
    sh28_workbench_zero(result.data, capacity + 1); return result;
}
unsafe void sh28_free(ref Sh28Bytes value) {
    memory.free(value.data); value.length = 0; value.capacity = 0; value.ok = false;
}
// Capture the stable buffer owner, so cleanup observes its final allocation.
unsafe void sh28_free_owner(ptr byte owner) {
    ref Sh28Bytes value = *(reinterpret(ptr Sh28Bytes, owner));
    sh28_free(value);
}
unsafe text sh28_view(ref Sh28Bytes value) { return text.from_utf8(value.data, value.length); }
unsafe u8 sh28_byte(text value, usize index) {
    if index >= text.byte_length(value) { return 0; } return text.byte_at_unchecked(value, index);
}
unsafe bool sh28_utf8_valid(text value) {
    usize i = 0;
    while i < text.byte_length(value) {
        usize b = cast(usize, sh28_byte(value, i)); usize cp = b; usize count = 0; usize minimum = 0;
        if b >= 194 && b < 224 { cp = b - 192; count = 1; minimum = 128; }
        else if b >= 224 && b < 240 { cp = b - 224; count = 2; minimum = 2048; }
        else if b >= 240 && b < 245 { cp = b - 240; count = 3; minimum = 65536; }
        else if b >= 128 { return false; }
        i = i + 1; if count > text.byte_length(value) - i { return false; }
        while count > 0 {
            usize continuation = cast(usize, sh28_byte(value, i)); if continuation < 128 || continuation >= 192 { return false; }
            cp = cp * 64 + continuation - 128; i = i + 1; count = count - 1;
        }
        if cp < minimum || cp > 1114111 || (cp >= 55296 && cp <= 57343) || cp == 0 { return false; }
    }
    return true;
}
unsafe usize sh28_scalar(text value, usize at) {
    usize cp = cast(usize, sh28_byte(value, at)); usize count = 0;
    if cp >= 240 { cp = cp - 240; count = 3; }
    else if cp >= 224 { cp = cp - 224; count = 2; }
    else if cp >= 192 { cp = cp - 192; count = 1; }
    while count > 0 { at = at + 1; cp = cp * 64 + cast(usize, sh28_byte(value, at) % 64); count = count - 1; } return cp;
}
unsafe text sh28_slice(text value, usize start, usize count) {
    // Caller bounds byte offsets; copy into an owned buffer for durable strings.
    ptr byte data = memory.alloc(count + 1);
    text.copy_utf8_slice_unchecked(data, value, start, count);
    *(data + count) = cast(byte, 0);
    return text.from_utf8(data, count);
}
unsafe void sh28_put(ref Sh28Bytes target, text value) {
    usize count = text.byte_length(value);
    if count > target.capacity - target.length { target.ok = false; return; }
    text.copy_utf8_unchecked(target.data + target.length, value);
    target.length = target.length + count; *(target.data + target.length) = cast(byte, 0);
}
unsafe void sh28_octet(ref Sh28Bytes target, u8 value) {
    if target.length == target.capacity { target.ok = false; return; }
    *(target.data + target.length) = cast(byte, value); target.length = target.length + 1;
    *(target.data + target.length) = cast(byte, 0);
}
unsafe void sh28_clear(ref Sh28Bytes target) { target.length = 0; target.ok = true; *target.data = cast(byte, 0); }
unsafe bool sh28_set(ref Sh28Bytes target, text value) {
    if text.byte_length(value) > target.capacity { return false; }
    // The value may be a view of target (Save uses the existing path).
    // Do not write a terminator until the source bytes have been copied.
    usize n = text.byte_length(value); text.copy_utf8_unchecked(target.data, value);
    target.length = n; target.ok = true; *(target.data + n) = cast(byte, 0); return true;
}
unsafe void sh28_number(ref Sh28Bytes target, usize value) {
    if value >= 10 { sh28_number(target, value / 10); }
    sh28_octet(target, cast(u8, 48 + value % 10));
}
unsafe bool sh28_prefix(text value, text prefix) {
    usize i = 0; if text.byte_length(value) < text.byte_length(prefix) { return false; }
    while i < text.byte_length(prefix) { if sh28_byte(value, i) != sh28_byte(prefix, i) { return false; } i = i + 1; }
    return true;
}
unsafe void sh28_utf8(ref Sh28Bytes target, usize cp) {
    if cp < 128 { sh28_octet(target, cast(u8, cp)); return; }
    if cp < 2048 { sh28_octet(target, cast(u8, 192 + cp / 64)); }
    else {
        if cp < 65536 { sh28_octet(target, cast(u8, 224 + cp / 4096)); }
        else { sh28_octet(target, cast(u8, 240 + cp / 262144)); sh28_octet(target, cast(u8, 128 + cp / 4096 % 64)); }
        sh28_octet(target, cast(u8, 128 + cp / 64 % 64));
    }
    sh28_octet(target, cast(u8, 128 + cp % 64));
}
unsafe usize sh28_prev(text value, usize cursor) {
    if cursor == 0 { return 0; } cursor = cursor - 1;
    while cursor > 0 && sh28_byte(value, cursor) >= 128 && sh28_byte(value, cursor) < 192 { cursor = cursor - 1; }
    return cursor;
}
unsafe usize sh28_next(text value, usize cursor) {
    usize count = text.byte_length(value); if cursor >= count { return count; } cursor = cursor + 1;
    while cursor < count && sh28_byte(value, cursor) >= 128 && sh28_byte(value, cursor) < 192 { cursor = cursor + 1; }
    return cursor;
}
