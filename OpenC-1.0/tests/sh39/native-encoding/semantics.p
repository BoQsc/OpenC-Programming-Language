import system.text;

struct WideZero { u64[1024] values; u8 tail; }

usize identity(usize value) { return value; }

unsafe i32 main() {
    WideZero zero;
    usize index = 0;
    while index < 1024 {
        if zero.values[index] != cast(u64, 0) { return 1; }
        index = index + 1;
    }
    if zero.tail != cast(u8, 0) { return 2; }
    text[5] names = {"alpha", "", "世界", "embedded\0NUL", "line\nquote\""};
    if names[0] != "alpha" || names[1] != "" || names[2] != "世界" ||
        text.byte_length(names[3]) != 12 || names[4] != "line\nquote\"" { return 3; }
    names[0] = "changed";
    if names[0] != "changed" || names[2] != "世界" { return 4; }
    u8[5] bytes = {0, 1, 127, 128, 255};
    u16[3] words = {0, 32768, 65535};
    u32[3] dwords = {0, 2147483648, 4294967295};
    u64[3] qwords = {0, 4294967296, 18446744073709551615};
    bool[3] flags = {true, false, true};
    if bytes[4] != cast(u8, 255) || words[2] != cast(u16, 65535) ||
        dwords[2] != cast(u32, 4294967295) || qwords[2] != ~cast(u64, 0) ||
        !flags[0] || flags[1] || !flags[2] { return 5; }
    usize[3] mixed = {1, identity(9), 3};
    if mixed[1] != 9 { return 6; }
    u64 dirty = cast(u64, 18446744073709551615);
    if cast_unchecked(u8, dirty) != cast(u8, 255) ||
        cast_unchecked(u16, dirty) != cast(u16, 65535) ||
        cast_unchecked(u32, dirty) != cast(u32, 4294967295) ||
        cast_unchecked(i8, dirty) != cast(i8, -1) ||
        cast_unchecked(i16, dirty) != cast(i16, -1) ||
        cast_unchecked(i32, dirty) != -1 { return 7; }
    return 0;
}
