import system.io;
import system.memory;
import system.text;

struct ThreeBytes { u8 first; u8 second; u8 third; }
struct SevenBytes { u8 first; u8 second; u8 third; u8 fourth; u8 fifth; u8 sixth; u8 seventh; }
struct OptionalNeighbor { optional bool value; i32 neighbor; }
struct ConstructorPadding { u8 first; u64 middle; u8 last; }
struct ConstructorFull { u64 left; u64 right; }
struct ConstructorNested { ConstructorPadding value; u64 tail; }
struct ConstructorArrayPadding { u8[9] values; u64 canary; }

unsafe bool constructor_initialization_probe() {
    u8 literal_byte = 255; u64 literal_word = 0x1122334455667788; f64 literal_float = 1.25; bool literal_flag = true; text literal_text = "literal-initializer";
    if literal_byte != 255 || literal_word != 0x1122334455667788 || literal_float != 1.25 || !literal_flag || literal_text != "literal-initializer" { return false; }
    usize assigned = 0; ptr usize alias = &assigned; *alias = 17; if assigned != 17 { return false; }
    ConstructorPadding padded = ConstructorPadding{last = 193, first = 17, middle = 0x1122334455667788};
    if size_of(ConstructorPadding) != 24 || padded.first != 17 || padded.middle != 0x1122334455667788 || padded.last != 193 { return false; }
    ptr byte raw = reinterpret(ptr byte, &padded); usize index = 1;
    while index < 8 { if *(raw + index) != cast(byte, 0) { return false; } index = index + 1; }
    index = 17; while index < 24 { if *(raw + index) != cast(byte, 0) { return false; } index = index + 1; }
    ConstructorFull full = ConstructorFull{right = 0xffffffffffffffff, left = 0x1122334455667788};
    if full.left != 0x1122334455667788 || full.right != 0xffffffffffffffff { return false; }
    ConstructorNested nested = ConstructorNested{tail = 0x8877665544332211, value = padded};
    if size_of(ConstructorNested) != 32 || nested.value.middle != padded.middle || nested.value.first != 17 || nested.value.last != 193 || nested.tail != 0x8877665544332211 { return false; }
    ptr byte nested_raw = reinterpret(ptr byte, &nested); index = 1;
    while index < 8 { if *(nested_raw + index) != cast(byte, 0) { return false; } index = index + 1; }
    u64[10] words = {0, 1, 2, 3, 4, 5, 6, 7, 8, 0xffffffffffffffff}; index = 0;
    while index < 9 { if words[index] != index { return false; } index = index + 1; }
    if words[9] != 0xffffffffffffffff { return false; }
    u8[9] bytes = {1, 2, 3, 4, 5, 6, 7, 8, 255};
    ConstructorArrayPadding array = ConstructorArrayPadding{canary = 0x1122334455667788, values = bytes};
    if size_of(ConstructorArrayPadding) != 24 || array.values[0] != 1 || array.values[8] != 255 || array.canary != 0x1122334455667788 { return false; }
    ptr byte array_raw = reinterpret(ptr byte, &array); index = 9;
    while index < 16 { if *(array_raw + index) != cast(byte, 0) { return false; } index = index + 1; }
    return true;
}
ThreeBytes forward_three(ThreeBytes value) { return value; }
SevenBytes forward_seven(SevenBytes value) { return value; }

text empty_leaf() { return ""; }
text plain_leaf() { return "constant-view"; }
text unicode_leaf() { return "a\0世界🙂"; }
text escaped_leaf() { return "quote:\" slash:\\ tab:\t newline:\n"; }
text ignored_parameter(i32 unused) { return "parameter"; }
text ignored_many(i64 first, i64 second, i64 third, i64 fourth, i64 fifth, i64 sixth) { return "stack-parameters"; }
i64 ignored_float(f64 unused) { return 0x1122334455667788; }
text forwarded_leaf() { return plain_leaf(); }
void leaf_cleanup() { io.print("cleanup:"); }
text scoped_leaf() { scope leaf_cleanup(); return "scope"; }
text multiple_scopes() { scope leaf_cleanup(); scope leaf_cleanup(); return "two-scopes"; }
text conditional_literal(i32 choice) {
    if choice == 0 { return ""; }
    if choice == 1 { return "one\0世界🙂"; }
    if choice == 2 { return "quote:\" slash:\\ tab:\t newline:\n"; }
    return "fallback";
}
text conditional_scoped(i32 choice) {
    scope leaf_cleanup();
    if choice == 0 { return "zero"; }
    return "scoped-fallback";
}
i8 small_leaf() { return 7; }
u8 byte_leaf() { return 255; }
i16 negative_leaf() { return -17; }
u16 short_leaf() { return 65535; }
i32 integer_leaf() { return 123456; }
u32 unsigned_leaf() { return 4294967295; }
i64 wide_leaf() { return 0x1122334455667788; }
u64 maximum_leaf() { return 18446744073709551615; }
bool true_leaf() { return true; }
bool false_leaf() { return false; }
unsafe void mark_cleanup(ptr i32 destination) { *destination = 91; }
unsafe i64 scoped_integer(ptr i32 marker, bool first) {
    scope mark_cleanup(marker);
    if first { return -0x1122334455667788; }
    return 0x1122334455667788;
}
unsafe f64 scoped_fraction(ptr i32 marker, i32 choice) {
    if choice == 0 { return 0.25; }
    scope mark_cleanup(marker);
    if choice == 1 { return -1.25; }
    return 3.5;
}
unsafe f32 scoped_single(ptr i32 marker) { scope mark_cleanup(marker); return cast(f32, -2.5); }
unsafe ThreeBytes scoped_small(ptr i32 marker) { scope mark_cleanup(marker); return ThreeBytes{first = 255, second = 17, third = 128}; }
unsafe void scoped_void(ptr i32 marker) { scope mark_cleanup(marker); return; }

i64 branching_integer(i32 choice) {
    if choice == 0 { return -0x1122334455667788; }
    if choice == 1 { return 0; }
    if choice == 2 { return 4294967295; }
    if choice == 3 { return -2147483648; }
    if choice == 4 { return 0x1122334455667788; }
    if choice == 5 { return 17; }
    if choice == 6 { return -19; }
    return 23;
}
f64 branching_double(i32 choice) {
    if choice == 0 { return -1.25; } if choice == 1 { return 0.25; } if choice == 2 { return 3.5; }
    if choice == 3 { return -0.5; } if choice == 4 { return 1.25; } if choice == 5 { return -3.5; }
    if choice == 6 { return 0.5; } return 2.5;
}
f32 branching_single(i32 choice) {
    if choice == 0 { return cast(f32, -2.5); } if choice == 1 { return cast(f32, 0.25); } return cast(f32, 3.5);
}
ThreeBytes branching_small(i32 choice) {
    if choice == 0 { return ThreeBytes{first = 255, second = 17, third = 128}; }
    if choice == 1 { return ThreeBytes{first = 0, second = 193, third = 227}; }
    return ThreeBytes{first = 11, second = 22, third = 33};
}
unsafe void branching_void(ptr i32 destination, i32 choice) {
    if choice == 0 { *destination = 11; return; } if choice == 1 { *destination = 22; return; }
    if choice == 2 { *destination = 33; return; } *destination = 44;
}

i64 abi_integer_registers(i64 first, i64 second, i64 third, i64 fourth, i64 fifth) {
    return first + second * 3 + third * 5 + fourth * 7 + fifth * 11;
}

f64 abi_float_registers(f64 first, f64 second, f64 third, f64 fourth, f64 fifth) {
    return first + second * 3.0 + third * 5.0 + fourth * 7.0 + fifth * 11.0;
}

u64 abi_wide_registers(u64 first, u64 second, u64 third, u64 fourth) {
    if first != 0 || second != 4294967295 || third != 18446744073709551615 || fourth != 9223372036854775808 { return 1; }
    return 0;
}

ThreeBytes abi_hidden_registers(u8 first, u8 second, u8 third, u8 fourth) {
    return ThreeBytes{first = first + fourth, second = second, third = third};
}

struct ScalarFieldProbe { i8 signed_byte; u8 unsigned_byte; i16 signed_half; u16 unsigned_half; i32 signed_word; u32 unsigned_word; f32 single_value; f64 double_value; u64 wide_value; }

bool zero_right(i64 value) { return value == 0; }
bool zero_left(i64 value) { return 0 == value; }
bool nonzero_right(i64 value) { return value != 0; }
bool nonzero_left(i64 value) { return 0 != value; }
i32 zero_right_branch(i64 value) { if value == 0 { return 73; } return 91; }
i32 zero_left_branch(i64 value) { if 0 == value { return 73; } return 91; }
i32 nonzero_right_branch(i64 value) { if value != 0 { return 91; } return 73; }
i32 nonzero_left_branch(i64 value) { if 0 != value { return 91; } return 73; }

unsafe bool zero_comparison_probe() {
    i64[5] values = {0, 1, -1, -9223372036854775808, 9223372036854775807}; bool[5] equality = {true, false, false, false, false}; bool[5] inequality = {false, true, true, true, true}; i32[5] branches = {73, 91, 91, 91, 91};
    usize index = 0;
    while index < 5 {
        if zero_right(values[index]) != equality[index] || zero_left(values[index]) != equality[index] || nonzero_right(values[index]) != inequality[index] || nonzero_left(values[index]) != inequality[index] { return false; }
        if zero_right_branch(values[index]) != branches[index] || zero_left_branch(values[index]) != branches[index] || nonzero_right_branch(values[index]) != branches[index] || nonzero_left_branch(values[index]) != branches[index] { return false; }
        index = index + 1;
    } return true;
}

bool scalar_field_probe(ref ScalarFieldProbe value) {
    return value.signed_byte == -128 && value.unsigned_byte == 255 && value.signed_half == -32768 && value.unsigned_half == 65535 &&
        value.signed_word == -2147483648 && value.unsigned_word == 4294967295 && value.single_value == cast(f32, -2.5) && value.double_value == 0.25 && value.wide_value == 18446744073709551615;
}

unsafe i32 sequence_layout_probe(text value, ref text alias) {
    if text.byte_length(value) != 12 { return 41; }
    if text.byte_length(alias) != 12 { return 42; }
    if text.byte_at_unchecked(value, 0) != 97 { return 43; }
    if text.byte_at_unchecked(alias, 0) != 97 { return 44; }
    if text.byte_at_unchecked(value, 1) != 0 { return 45; }
    ptr byte copied_bytes = memory.alloc(16); if copied_bytes == null { return 50; } scope memory.free(copied_bytes);
    usize byte_index = 0; while byte_index < 16 { *(copied_bytes + byte_index) = cast_unchecked(byte, cast(u8, 193)); byte_index = byte_index + 1; }
    text.copy_utf8_unchecked(copied_bytes + 2, alias);
    if text.from_utf8(copied_bytes + 2, 12) != value || cast(u8, *copied_bytes) != 193 || cast(u8, *(copied_bytes + 1)) != 193 || cast(u8, *(copied_bytes + 14)) != 193 || cast(u8, *(copied_bytes + 15)) != 193 { return 51; }
    text.copy_utf8_slice_unchecked(copied_bytes + 2, alias, 2, 3);
    if text.from_utf8(copied_bytes + 2, 3) != "世" || cast(u8, *(copied_bytes + 1)) != 193 || cast(u8, *(copied_bytes + 14)) != 193 { return 52; }
    alias = "replacement";
    if text.byte_length(alias) != 11 { return 46; }
    if text.byte_at_unchecked(alias, 10) != 116 { return 47; }
    if text.byte_length(value) != 12 { return 48; }
    if text.byte_at_unchecked(value, 0) != 97 { return 49; }
    return 0;
}

u32 comparison_bits(bool equal, bool unequal, bool less, bool at_most, bool greater, bool at_least) {
    return cast(u32, equal) | (cast(u32, unequal) << 1) | (cast(u32, less) << 2) | (cast(u32, at_most) << 3) | (cast(u32, greater) << 4) | (cast(u32, at_least) << 5);
}

u32 signed_dynamic_comparison(i64 value, i64 other) {
    return comparison_bits(value == other, value != other, value < other, value <= other, value > other, value >= other);
}

u32 signed_immediate_values(i64 value, usize selection) {
    if selection == 0 {
        return comparison_bits(value == -9223372036854775808, value != -9223372036854775808, value < -9223372036854775808, value <= -9223372036854775808, value > -9223372036854775808, value >= -9223372036854775808);
    }
    if selection == 1 {
        return comparison_bits(value == -2147483649, value != -2147483649, value < -2147483649, value <= -2147483649, value > -2147483649, value >= -2147483649);
    }
    if selection == 2 {
        return comparison_bits(value == -2147483648, value != -2147483648, value < -2147483648, value <= -2147483648, value > -2147483648, value >= -2147483648);
    }
    if selection == 3 {
        return comparison_bits(value == -129, value != -129, value < -129, value <= -129, value > -129, value >= -129);
    }
    if selection == 4 {
        return comparison_bits(value == -128, value != -128, value < -128, value <= -128, value > -128, value >= -128);
    }
    if selection == 5 {
        return comparison_bits(value == -1, value != -1, value < -1, value <= -1, value > -1, value >= -1);
    }
    if selection == 6 {
        return comparison_bits(value == 0, value != 0, value < 0, value <= 0, value > 0, value >= 0);
    }
    if selection == 7 {
        return comparison_bits(value == 1, value != 1, value < 1, value <= 1, value > 1, value >= 1);
    }
    if selection == 8 {
        return comparison_bits(value == 127, value != 127, value < 127, value <= 127, value > 127, value >= 127);
    }
    if selection == 9 {
        return comparison_bits(value == 128, value != 128, value < 128, value <= 128, value > 128, value >= 128);
    }
    if selection == 10 {
        return comparison_bits(value == 255, value != 255, value < 255, value <= 255, value > 255, value >= 255);
    }
    if selection == 11 {
        return comparison_bits(value == 2147483647, value != 2147483647, value < 2147483647, value <= 2147483647, value > 2147483647, value >= 2147483647);
    }
    if selection == 12 {
        return comparison_bits(value == 2147483648, value != 2147483648, value < 2147483648, value <= 2147483648, value > 2147483648, value >= 2147483648);
    }
    if selection == 13 {
        return comparison_bits(value == 4294967295, value != 4294967295, value < 4294967295, value <= 4294967295, value > 4294967295, value >= 4294967295);
    }
    if selection == 14 {
        return comparison_bits(value == 9223372036854775807, value != 9223372036854775807, value < 9223372036854775807, value <= 9223372036854775807, value > 9223372036854775807, value >= 9223372036854775807);
    }
    return 64;
}

u32 signed_immediate_branches(i64 value, usize selection) {
    if selection == 0 {
        u32 bits = 0;
        if value == -9223372036854775808 { bits = bits | 1; }
        if value != -9223372036854775808 { bits = bits | 2; }
        if value < -9223372036854775808 { bits = bits | 4; }
        if value <= -9223372036854775808 { bits = bits | 8; }
        if value > -9223372036854775808 { bits = bits | 16; }
        if value >= -9223372036854775808 { bits = bits | 32; }
        return bits;
    }
    if selection == 1 {
        u32 bits = 0;
        if value == -2147483649 { bits = bits | 1; }
        if value != -2147483649 { bits = bits | 2; }
        if value < -2147483649 { bits = bits | 4; }
        if value <= -2147483649 { bits = bits | 8; }
        if value > -2147483649 { bits = bits | 16; }
        if value >= -2147483649 { bits = bits | 32; }
        return bits;
    }
    if selection == 2 {
        u32 bits = 0;
        if value == -2147483648 { bits = bits | 1; }
        if value != -2147483648 { bits = bits | 2; }
        if value < -2147483648 { bits = bits | 4; }
        if value <= -2147483648 { bits = bits | 8; }
        if value > -2147483648 { bits = bits | 16; }
        if value >= -2147483648 { bits = bits | 32; }
        return bits;
    }
    if selection == 3 {
        u32 bits = 0;
        if value == -129 { bits = bits | 1; }
        if value != -129 { bits = bits | 2; }
        if value < -129 { bits = bits | 4; }
        if value <= -129 { bits = bits | 8; }
        if value > -129 { bits = bits | 16; }
        if value >= -129 { bits = bits | 32; }
        return bits;
    }
    if selection == 4 {
        u32 bits = 0;
        if value == -128 { bits = bits | 1; }
        if value != -128 { bits = bits | 2; }
        if value < -128 { bits = bits | 4; }
        if value <= -128 { bits = bits | 8; }
        if value > -128 { bits = bits | 16; }
        if value >= -128 { bits = bits | 32; }
        return bits;
    }
    if selection == 5 {
        u32 bits = 0;
        if value == -1 { bits = bits | 1; }
        if value != -1 { bits = bits | 2; }
        if value < -1 { bits = bits | 4; }
        if value <= -1 { bits = bits | 8; }
        if value > -1 { bits = bits | 16; }
        if value >= -1 { bits = bits | 32; }
        return bits;
    }
    if selection == 6 {
        u32 bits = 0;
        if value == 0 { bits = bits | 1; }
        if value != 0 { bits = bits | 2; }
        if value < 0 { bits = bits | 4; }
        if value <= 0 { bits = bits | 8; }
        if value > 0 { bits = bits | 16; }
        if value >= 0 { bits = bits | 32; }
        return bits;
    }
    if selection == 7 {
        u32 bits = 0;
        if value == 1 { bits = bits | 1; }
        if value != 1 { bits = bits | 2; }
        if value < 1 { bits = bits | 4; }
        if value <= 1 { bits = bits | 8; }
        if value > 1 { bits = bits | 16; }
        if value >= 1 { bits = bits | 32; }
        return bits;
    }
    if selection == 8 {
        u32 bits = 0;
        if value == 127 { bits = bits | 1; }
        if value != 127 { bits = bits | 2; }
        if value < 127 { bits = bits | 4; }
        if value <= 127 { bits = bits | 8; }
        if value > 127 { bits = bits | 16; }
        if value >= 127 { bits = bits | 32; }
        return bits;
    }
    if selection == 9 {
        u32 bits = 0;
        if value == 128 { bits = bits | 1; }
        if value != 128 { bits = bits | 2; }
        if value < 128 { bits = bits | 4; }
        if value <= 128 { bits = bits | 8; }
        if value > 128 { bits = bits | 16; }
        if value >= 128 { bits = bits | 32; }
        return bits;
    }
    if selection == 10 {
        u32 bits = 0;
        if value == 255 { bits = bits | 1; }
        if value != 255 { bits = bits | 2; }
        if value < 255 { bits = bits | 4; }
        if value <= 255 { bits = bits | 8; }
        if value > 255 { bits = bits | 16; }
        if value >= 255 { bits = bits | 32; }
        return bits;
    }
    if selection == 11 {
        u32 bits = 0;
        if value == 2147483647 { bits = bits | 1; }
        if value != 2147483647 { bits = bits | 2; }
        if value < 2147483647 { bits = bits | 4; }
        if value <= 2147483647 { bits = bits | 8; }
        if value > 2147483647 { bits = bits | 16; }
        if value >= 2147483647 { bits = bits | 32; }
        return bits;
    }
    if selection == 12 {
        u32 bits = 0;
        if value == 2147483648 { bits = bits | 1; }
        if value != 2147483648 { bits = bits | 2; }
        if value < 2147483648 { bits = bits | 4; }
        if value <= 2147483648 { bits = bits | 8; }
        if value > 2147483648 { bits = bits | 16; }
        if value >= 2147483648 { bits = bits | 32; }
        return bits;
    }
    if selection == 13 {
        u32 bits = 0;
        if value == 4294967295 { bits = bits | 1; }
        if value != 4294967295 { bits = bits | 2; }
        if value < 4294967295 { bits = bits | 4; }
        if value <= 4294967295 { bits = bits | 8; }
        if value > 4294967295 { bits = bits | 16; }
        if value >= 4294967295 { bits = bits | 32; }
        return bits;
    }
    if selection == 14 {
        u32 bits = 0;
        if value == 9223372036854775807 { bits = bits | 1; }
        if value != 9223372036854775807 { bits = bits | 2; }
        if value < 9223372036854775807 { bits = bits | 4; }
        if value <= 9223372036854775807 { bits = bits | 8; }
        if value > 9223372036854775807 { bits = bits | 16; }
        if value >= 9223372036854775807 { bits = bits | 32; }
        return bits;
    }
    return 64;
}

u32 unsigned_dynamic_comparison(u64 value, u64 other) {
    return comparison_bits(value == other, value != other, value < other, value <= other, value > other, value >= other);
}

u32 unsigned_immediate_values(u64 value, usize selection) {
    if selection == 0 {
        return comparison_bits(value == 0, value != 0, value < 0, value <= 0, value > 0, value >= 0);
    }
    if selection == 1 {
        return comparison_bits(value == 1, value != 1, value < 1, value <= 1, value > 1, value >= 1);
    }
    if selection == 2 {
        return comparison_bits(value == 127, value != 127, value < 127, value <= 127, value > 127, value >= 127);
    }
    if selection == 3 {
        return comparison_bits(value == 128, value != 128, value < 128, value <= 128, value > 128, value >= 128);
    }
    if selection == 4 {
        return comparison_bits(value == 255, value != 255, value < 255, value <= 255, value > 255, value >= 255);
    }
    if selection == 5 {
        return comparison_bits(value == 2147483647, value != 2147483647, value < 2147483647, value <= 2147483647, value > 2147483647, value >= 2147483647);
    }
    if selection == 6 {
        return comparison_bits(value == 2147483648, value != 2147483648, value < 2147483648, value <= 2147483648, value > 2147483648, value >= 2147483648);
    }
    if selection == 7 {
        return comparison_bits(value == 4294967295, value != 4294967295, value < 4294967295, value <= 4294967295, value > 4294967295, value >= 4294967295);
    }
    if selection == 8 {
        return comparison_bits(value == 9223372036854775808, value != 9223372036854775808, value < 9223372036854775808, value <= 9223372036854775808, value > 9223372036854775808, value >= 9223372036854775808);
    }
    if selection == 9 {
        return comparison_bits(value == 18446744073709551487, value != 18446744073709551487, value < 18446744073709551487, value <= 18446744073709551487, value > 18446744073709551487, value >= 18446744073709551487);
    }
    if selection == 10 {
        return comparison_bits(value == 18446744073709551488, value != 18446744073709551488, value < 18446744073709551488, value <= 18446744073709551488, value > 18446744073709551488, value >= 18446744073709551488);
    }
    if selection == 11 {
        return comparison_bits(value == 18446744073709551615, value != 18446744073709551615, value < 18446744073709551615, value <= 18446744073709551615, value > 18446744073709551615, value >= 18446744073709551615);
    }
    return 64;
}

u32 unsigned_immediate_branches(u64 value, usize selection) {
    if selection == 0 {
        u32 bits = 0;
        if value == 0 { bits = bits | 1; }
        if value != 0 { bits = bits | 2; }
        if value < 0 { bits = bits | 4; }
        if value <= 0 { bits = bits | 8; }
        if value > 0 { bits = bits | 16; }
        if value >= 0 { bits = bits | 32; }
        return bits;
    }
    if selection == 1 {
        u32 bits = 0;
        if value == 1 { bits = bits | 1; }
        if value != 1 { bits = bits | 2; }
        if value < 1 { bits = bits | 4; }
        if value <= 1 { bits = bits | 8; }
        if value > 1 { bits = bits | 16; }
        if value >= 1 { bits = bits | 32; }
        return bits;
    }
    if selection == 2 {
        u32 bits = 0;
        if value == 127 { bits = bits | 1; }
        if value != 127 { bits = bits | 2; }
        if value < 127 { bits = bits | 4; }
        if value <= 127 { bits = bits | 8; }
        if value > 127 { bits = bits | 16; }
        if value >= 127 { bits = bits | 32; }
        return bits;
    }
    if selection == 3 {
        u32 bits = 0;
        if value == 128 { bits = bits | 1; }
        if value != 128 { bits = bits | 2; }
        if value < 128 { bits = bits | 4; }
        if value <= 128 { bits = bits | 8; }
        if value > 128 { bits = bits | 16; }
        if value >= 128 { bits = bits | 32; }
        return bits;
    }
    if selection == 4 {
        u32 bits = 0;
        if value == 255 { bits = bits | 1; }
        if value != 255 { bits = bits | 2; }
        if value < 255 { bits = bits | 4; }
        if value <= 255 { bits = bits | 8; }
        if value > 255 { bits = bits | 16; }
        if value >= 255 { bits = bits | 32; }
        return bits;
    }
    if selection == 5 {
        u32 bits = 0;
        if value == 2147483647 { bits = bits | 1; }
        if value != 2147483647 { bits = bits | 2; }
        if value < 2147483647 { bits = bits | 4; }
        if value <= 2147483647 { bits = bits | 8; }
        if value > 2147483647 { bits = bits | 16; }
        if value >= 2147483647 { bits = bits | 32; }
        return bits;
    }
    if selection == 6 {
        u32 bits = 0;
        if value == 2147483648 { bits = bits | 1; }
        if value != 2147483648 { bits = bits | 2; }
        if value < 2147483648 { bits = bits | 4; }
        if value <= 2147483648 { bits = bits | 8; }
        if value > 2147483648 { bits = bits | 16; }
        if value >= 2147483648 { bits = bits | 32; }
        return bits;
    }
    if selection == 7 {
        u32 bits = 0;
        if value == 4294967295 { bits = bits | 1; }
        if value != 4294967295 { bits = bits | 2; }
        if value < 4294967295 { bits = bits | 4; }
        if value <= 4294967295 { bits = bits | 8; }
        if value > 4294967295 { bits = bits | 16; }
        if value >= 4294967295 { bits = bits | 32; }
        return bits;
    }
    if selection == 8 {
        u32 bits = 0;
        if value == 9223372036854775808 { bits = bits | 1; }
        if value != 9223372036854775808 { bits = bits | 2; }
        if value < 9223372036854775808 { bits = bits | 4; }
        if value <= 9223372036854775808 { bits = bits | 8; }
        if value > 9223372036854775808 { bits = bits | 16; }
        if value >= 9223372036854775808 { bits = bits | 32; }
        return bits;
    }
    if selection == 9 {
        u32 bits = 0;
        if value == 18446744073709551487 { bits = bits | 1; }
        if value != 18446744073709551487 { bits = bits | 2; }
        if value < 18446744073709551487 { bits = bits | 4; }
        if value <= 18446744073709551487 { bits = bits | 8; }
        if value > 18446744073709551487 { bits = bits | 16; }
        if value >= 18446744073709551487 { bits = bits | 32; }
        return bits;
    }
    if selection == 10 {
        u32 bits = 0;
        if value == 18446744073709551488 { bits = bits | 1; }
        if value != 18446744073709551488 { bits = bits | 2; }
        if value < 18446744073709551488 { bits = bits | 4; }
        if value <= 18446744073709551488 { bits = bits | 8; }
        if value > 18446744073709551488 { bits = bits | 16; }
        if value >= 18446744073709551488 { bits = bits | 32; }
        return bits;
    }
    if selection == 11 {
        u32 bits = 0;
        if value == 18446744073709551615 { bits = bits | 1; }
        if value != 18446744073709551615 { bits = bits | 2; }
        if value < 18446744073709551615 { bits = bits | 4; }
        if value <= 18446744073709551615 { bits = bits | 8; }
        if value > 18446744073709551615 { bits = bits | 16; }
        if value >= 18446744073709551615 { bits = bits | 32; }
        return bits;
    }
    return 64;
}

unsafe bool immediate_comparison_contracts() {
    i64[15] signed_values = {-9223372036854775808, -2147483649, -2147483648, -129, -128, -1, 0, 1, 127, 128, 255, 2147483647, 2147483648, 4294967295, 9223372036854775807};
    usize signed_index = 0;
    while signed_index < 15 {
        usize selection = 0;
        while selection < 15 {
            i64 value = signed_values[signed_index];
            u32 expected = signed_dynamic_comparison(value, signed_values[selection]);
            if signed_immediate_values(value, selection) != expected || signed_immediate_branches(value, selection) != expected { return false; }
            selection = selection + 1;
        }
        signed_index = signed_index + 1;
    }
    u64[12] unsigned_values = {0, 1, 127, 128, 255, 2147483647, 2147483648, 4294967295, 9223372036854775808, 18446744073709551487, 18446744073709551488, 18446744073709551615};
    usize unsigned_index = 0;
    while unsigned_index < 12 {
        usize selection = 0;
        while selection < 12 {
            u64 value = unsigned_values[unsigned_index];
            u32 expected = unsigned_dynamic_comparison(value, unsigned_values[selection]);
            if unsigned_immediate_values(value, selection) != expected || unsigned_immediate_branches(value, selection) != expected { return false; }
            selection = selection + 1;
        }
        unsigned_index = unsigned_index + 1;
    }
    return true;
}

i32 main() {
    unsafe { if !immediate_comparison_contracts() { return 61; } }
    unsafe { if !constructor_initialization_probe() { return 34; } }
    unsafe { if !zero_comparison_probe() { return 54; } }
    ScalarFieldProbe scalar_fields = ScalarFieldProbe{signed_byte = -128, unsigned_byte = 255, signed_half = -32768, unsigned_half = 65535, signed_word = -2147483648, unsigned_word = 4294967295, single_value = cast(f32, -2.5), double_value = 0.25, wide_value = 18446744073709551615};
    if !scalar_field_probe(scalar_fields) { return 53; }
    if abi_integer_registers(0, 0, 0, 0, 0) != 0 || abi_integer_registers(1, 2, 3, 4, 5) != 105 { return 35; }
    if abi_integer_registers(-2147483648, 0, 0, 0, 0) != -2147483648 { return 36; }
    if abi_float_registers(0.0, 1.25, -2.0, 3.5, 0.25) != 21.0 { return 37; }
    if abi_wide_registers(0, 4294967295, 18446744073709551615, 9223372036854775808) != 0 { return 38; }
    ThreeBytes abi_hidden = abi_hidden_registers(0, 193, 227, 11);
    if abi_hidden.first != 11 || abi_hidden.second != 193 || abi_hidden.third != 227 { return 39; }
    optional bool direct_true = true; optional bool direct_false = false;
    if !direct_true.present || !direct_true.value || !direct_false.present || direct_false.value { return 31; }
    OptionalNeighbor optional_neighbor = OptionalNeighbor{value = none, neighbor = 99};
    optional_neighbor.value = true;
    if !optional_neighbor.value.present || !optional_neighbor.value.value || optional_neighbor.neighbor != 99 { return 32; }
    optional_neighbor.value = false;
    if !optional_neighbor.value.present || optional_neighbor.value.value || optional_neighbor.neighbor != 99 { return 33; }
    text first = plain_leaf();
    text raw = unicode_leaf();
    text alias_probe = raw;
    unsafe { i32 sequence_result = sequence_layout_probe(raw, alias_probe); if sequence_result != 0 { return sequence_result; } }
    if alias_probe != "replacement" || raw != "a\0世界🙂" { return 40; }
    if first != "constant-view" || empty_leaf() != "" || forwarded_leaf() != first { return 1; }
    if raw != "a\0世界🙂" || text.byte_length(raw) != 12 { return 2; }
    u8 zero; status read = text.byte_at(raw, 1, out zero);
    if !read.ok { return 3; }
    if zero != 0 { return 4; }
    if escaped_leaf() != "quote:\" slash:\\ tab:\t newline:\n" || ignored_parameter(27) != "parameter" { return 5; }
    if small_leaf() != 7 || byte_leaf() != 255 || negative_leaf() != -17 || short_leaf() != 65535 { return 6; }
    if integer_leaf() != 123456 || unsigned_leaf() != 4294967295 || wide_leaf() != 0x1122334455667788 { return 7; }
    if maximum_leaf() != 18446744073709551615 || !true_leaf() || false_leaf() { return 8; }
    if conditional_literal(0) != "" || conditional_literal(1) != "one\0世界🙂" || conditional_literal(2) != escaped_leaf() || conditional_literal(3) != "fallback" { return 10; }
    if conditional_scoped(0) != "zero" || conditional_scoped(1) != "scoped-fallback" { return 11; }
    if ignored_many(1, 2, 3, 4, 5, 6) != "stack-parameters" || ignored_float(1.25) != wide_leaf() { return 12; }
    if multiple_scopes() != "two-scopes" { return 13; }
    if size_of(ThreeBytes) != 3 || size_of(SevenBytes) != 7 { return 14; }
    ThreeBytes triple = forward_three(ThreeBytes{first = 255, second = 17, third = 128});
    if triple.first != 255 || triple.second != 17 || triple.third != 128 { return 15; }
    unsafe {
        i64[8] integer_expected = {-0x1122334455667788, 0, 4294967295, -2147483648, 0x1122334455667788, 17, -19, 23};
        f64[8] double_expected = {-1.25, 0.25, 3.5, -0.5, 1.25, -3.5, 0.5, 2.5};
        i32 branch = 0;
        while branch < 8 {
            if branching_integer(branch) != integer_expected[cast(usize, branch)] || branching_double(branch) != double_expected[cast(usize, branch)] { return 27; }
            branch = branch + 1;
        }
        if branching_single(0) != cast(f32, -2.5) || branching_single(1) != cast(f32, 0.25) || branching_single(2) != cast(f32, 3.5) { return 28; }
        ThreeBytes branch_first = branching_small(0); ThreeBytes branch_second = branching_small(1); ThreeBytes branch_last = branching_small(2);
        if branch_first.first != 255 || branch_first.second != 17 || branch_first.third != 128 || branch_second.first != 0 || branch_second.second != 193 || branch_second.third != 227 || branch_last.first != 11 || branch_last.second != 22 || branch_last.third != 33 { return 29; }
        i32 destination = 0; branch = 0;
        while branch < 4 { branching_void(&destination, branch); if destination != (branch + 1) * 11 { return 30; } branch = branch + 1; }
        i32 marker = 0;
        if scoped_integer(&marker, true) != -0x1122334455667788 || marker != 91 { return 19; }
        marker = 0;
        if scoped_integer(&marker, false) != 0x1122334455667788 || marker != 91 { return 20; }
        marker = 0;
        if scoped_fraction(&marker, 0) != 0.25 || marker != 0 { return 21; }
        if scoped_fraction(&marker, 1) != -1.25 || marker != 91 { return 22; }
        marker = 0;
        if scoped_fraction(&marker, 2) != 3.5 || marker != 91 { return 23; }
        marker = 0;
        if scoped_single(&marker) != cast(f32, -2.5) || marker != 91 { return 24; }
        marker = 0; ThreeBytes small = scoped_small(&marker);
        if small.first != 255 || small.second != 17 || small.third != 128 || marker != 91 { return 25; }
        marker = 0; scoped_void(&marker); if marker != 91 { return 26; }
        ptr byte storage_bytes = memory.alloc(9); if storage_bytes == null { return 16; }
        scope memory.free(storage_bytes);
        *storage_bytes = cast_unchecked(byte, cast(u8, 193)); *(storage_bytes + 8) = cast_unchecked(byte, cast(u8, 227));
        ref SevenBytes unaligned = *reinterpret(ptr SevenBytes, storage_bytes + 1);
        unaligned.first = 0; unaligned.second = 255; unaligned.third = 128; unaligned.fourth = 17;
        unaligned.fifth = 23; unaligned.sixth = 64; unaligned.seventh = 193;
        SevenBytes copied = forward_seven(unaligned);
        if copied.first != 0 || copied.second != 255 || copied.third != 128 || copied.fourth != 17 || copied.fifth != 23 || copied.sixth != 64 || copied.seventh != 193 { return 17; }
        if cast(u8, *storage_bytes) != 193 || cast(u8, *(storage_bytes + 8)) != 227 { return 18; }
    }
    if scoped_leaf() != "scope" || first != "constant-view" || raw != "a\0世界🙂" { return 9; }
    io.println("literal-leaf-native-abi-ok");
    return 0;
}
