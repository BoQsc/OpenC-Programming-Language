import system.memory;
import system.text;

struct Integer {
    ptr byte digits;
    usize used;
}

usize decimal_input_limit() { return 4096; }
usize significant_digit_limit() { return 800; }
usize integer_capacity() { return 512; }

u64 digit_at(ref const Integer value, usize index) {
    if index >= value.used { return 0; }
    unsafe { return cast(u64, *(value.digits + index * 4)) | (cast(u64, *(value.digits + index * 4 + 1)) << 8) | (cast(u64, *(value.digits + index * 4 + 2)) << 16) | (cast(u64, *(value.digits + index * 4 + 3)) << 24); }
}

void set_digit(ref Integer value, usize index, u64 digit) {
    unsafe {
        *(value.digits + index * 4) = cast(byte, digit & 255);
        *(value.digits + index * 4 + 1) = cast(byte, (digit >> 8) & 255);
        *(value.digits + index * 4 + 2) = cast(byte, (digit >> 16) & 255);
        *(value.digits + index * 4 + 3) = cast(byte, (digit >> 24) & 255);
    }
}

Integer integer(ref const memory.Bytes buffer, u64 initial) {
    Integer value = Integer{digits = buffer.data, used = 0};
    while initial != 0 { set_digit(value, value.used, initial % 1000000000); value.used = value.used + 1; initial = initial / 1000000000; }
    return value;
}

void normalize(ref Integer value) {
    while value.used > 0 { if digit_at(value, value.used - 1) != 0 { break; } value.used = value.used - 1; }
}

void copy_integer(ref Integer destination, ref const Integer source) {
    destination.used = source.used; usize index = 0;
    while index < source.used { set_digit(destination, index, digit_at(source, index)); index = index + 1; }
}

bool multiply(ref Integer value, u64 factor, u64 addition) {
    u64 carry = addition; usize index = 0;
    while index < value.used {
        u64 product = digit_at(value, index) * factor + carry;
        set_digit(value, index, product % 1000000000); carry = product / 1000000000; index = index + 1;
    }
    while carry != 0 {
        if value.used == integer_capacity() { return false; }
        set_digit(value, value.used, carry % 1000000000); value.used = value.used + 1; carry = carry / 1000000000;
    }
    return true;
}

bool shift_left(ref Integer value, usize bits) {
    if value.used == 0 { return true; }
    while bits >= 29 { if !multiply(value, 536870912, 0) { return false; } bits = bits - 29; }
    return multiply(value, cast(u64, 1) << cast(u32, bits), 0);
}

bool decimal_scale(ref Integer value, usize digits) {
    if value.used == 0 { return true; }
    usize words = digits / 9; usize remainder = digits % 9;
    if value.used + words + 1 > integer_capacity() { return false; }
    usize index = value.used;
    while index > 0 { index = index - 1; set_digit(value, index + words, digit_at(value, index)); }
    index = 0; while index < words { set_digit(value, index, 0); index = index + 1; }
    value.used = value.used + words;
    u64 factor = 1; while remainder > 0 { factor = factor * 10; remainder = remainder - 1; }
    return multiply(value, factor, 0);
}

void divide_two(ref Integer value) {
    usize index = value.used; u64 carry = 0;
    while index > 0 {
        index = index - 1; u64 part = digit_at(value, index);
        set_digit(value, index, part / 2 + carry); carry = (part % 2) * 500000000;
    }
    normalize(value);
}

i32 compare(ref const Integer left, ref const Integer right) {
    if left.used < right.used { return -1; } if left.used > right.used { return 1; }
    usize index = left.used;
    while index > 0 {
        index = index - 1; u64 first = digit_at(left, index); u64 second = digit_at(right, index);
        if first < second { return -1; } if first > second { return 1; }
    }
    return 0;
}

void subtract(ref Integer left, ref const Integer right) {
    u64 borrow = 0; usize index = 0;
    while index < left.used {
        u64 first = digit_at(left, index); u64 second = digit_at(right, index) + borrow;
        if first < second { set_digit(left, index, first + 1000000000 - second); borrow = 1; }
        else { set_digit(left, index, first - second); borrow = 0; }
        index = index + 1;
    }
    normalize(left);
}

void subtract_shifted(ref Integer left, ref const Integer right, usize words) {
    u64 borrow = 0; usize index = 0;
    while index < left.used {
        u64 first = digit_at(left, index); u64 second = borrow;
        if index >= words { second = second + digit_at(right, index - words); }
        if first < second { set_digit(left, index, first + 1000000000 - second); borrow = 1; }
        else { set_digit(left, index, first - second); borrow = 0; }
        index = index + 1;
    }
    normalize(left);
}

status quotient_two_digits(ref Integer numerator, ref Integer denominator, ref Integer temporary, out u64 result) {
    u64 factor = 1000000000 / (digit_at(denominator, denominator.used - 1) + 1);
    if !multiply(numerator, factor, 0) || !multiply(denominator, factor, 0) { return status{code = 2}; }
    u64 quotient = 0; usize position = 1;
    while true {
        u64 upper = digit_at(numerator, denominator.used + position);
        u64 lower = digit_at(numerator, denominator.used + position - 1);
        u64 estimate = (upper * 1000000000 + lower) / digit_at(denominator, denominator.used - 1);
        if estimate >= 1000000000 { estimate = 999999999; }
        if estimate != 0 {
            copy_integer(temporary, denominator);
            if !decimal_scale(temporary, position * 9) || !multiply(temporary, estimate, 0) { return status{code = 2}; }
            usize corrections = 0;
            while compare(temporary, numerator) > 0 {
                if corrections == 2 { return status{code = 2}; }
                subtract_shifted(temporary, denominator, position); estimate = estimate - 1; corrections = corrections + 1;
            }
            subtract(numerator, temporary);
        }
        quotient = quotient * 1000000000 + estimate;
        if position == 0 { break; } position = 0;
    }
    result = quotient; return status{code = 0};
}

i32 compare_scaled(ref const Integer numerator, ref const Integer denominator, i64 exponent, ref Integer temporary) {
    if exponent >= 0 { copy_integer(temporary, denominator); if !shift_left(temporary, cast(usize, exponent)) { return -1; } return compare(numerator, temporary); }
    copy_integer(temporary, numerator); if !shift_left(temporary, cast(usize, -exponent)) { return 1; } return compare(temporary, denominator);
}

u8 character_at(text value, usize index) {
    u8 character; status read = text.byte_at(value, index, out character);
    if !read.ok { return 0; } return character;
}

f64 float_bits(u64 bits) { unsafe { return reinterpret(f64, bits); } }

bool binary_multiply(ref Integer value, u64 factor) {
    u64 carry = 0; usize index = 0;
    while index < value.used {
        u64 product = digit_at(value, index) * factor + carry;
        set_digit(value, index, product & 4294967295); carry = product >> 32; index = index + 1;
    }
    if carry != 0 {
        if value.used == integer_capacity() { return false; }
        set_digit(value, value.used, carry); value.used = value.used + 1;
    }
    return true;
}

u64 binary_quotient(ref const Integer value, usize shift) {
    usize word = shift / 32; u32 remainder = cast(u32, shift % 32);
    u64 quotient = digit_at(value, word) >> remainder;
    quotient = quotient | (digit_at(value, word + 1) << (32 - remainder));
    if remainder != 0 { quotient = quotient | ((digit_at(value, word + 2) & ((cast(u64, 1) << remainder) - 1)) << (64 - remainder)); }
    return quotient;
}

u64 binary_rounded(ref const Integer value, usize shift, u64 quotient) {
    usize half_word = (shift - 1) / 32; u32 half_bit = cast(u32, (shift - 1) % 32);
    u64 word = digit_at(value, half_word);
    if ((word >> half_bit) & 1) == 0 { return quotient; }
    bool sticky = (word & ((cast(u64, 1) << half_bit) - 1)) != 0; usize index = 0;
    while index < half_word { if digit_at(value, index) != 0 { sticky = true; break; } index = index + 1; }
    if sticky || (quotient & 1) != 0 { return quotient + 1; } return quotient;
}

status fraction_coefficient(u64 fraction, i64 exponent, ref const memory.Bytes buffer, out u64 coefficient, out i64 decimal_exponent) {
    u64 high = fraction; i64 binary_order = exponent - 1;
    while high != 0 { high = high >> 1; binary_order = binary_order + 1; }
    i64 order = binary_order * 30103 / 100000; usize attempt = 0;
    while attempt < 3 {
        Integer value = Integer{digits = buffer.data, used = 1};
        set_digit(value, 0, fraction & 4294967295);
        if fraction >> 32 != 0 { set_digit(value, 1, fraction >> 32); value.used = 2; }
        i64 power = 16 - order; i64 remaining_power = power;
        while remaining_power >= 13 { if !binary_multiply(value, 1220703125) { return status{code = 2}; } remaining_power = remaining_power - 13; }
        u64 factor = 1; while remaining_power > 0 { factor = factor * 5; remaining_power = remaining_power - 1; }
        if !binary_multiply(value, factor) { return status{code = 2}; }
        usize shift = cast(usize, -exponent - power);
        u64 quotient = binary_quotient(value, shift);
        if quotient < 10000000000000000 { order = order - 1; }
        else if quotient >= 100000000000000000 { order = order + 1; }
        else {
            quotient = binary_rounded(value, shift, quotient);
            if quotient == 100000000000000000 { quotient = quotient / 10; order = order + 1; }
            coefficient = quotient; decimal_exponent = order; return status{code = 0};
        }
        attempt = attempt + 1;
    }
    return status{code = 2};
}

export status parse_f64(text value, out f64 result) {
    usize length = text.byte_length(value);
    if length > decimal_input_limit() { return status{code = 2}; }
    if length == 0 { return status{code = 1}; }
    usize cursor = 0; u64 sign = 0;
    u8 first = character_at(value, 0);
    if first == 45 || first == 43 { if first == 45 { sign = cast(u64, 1) << 63; } cursor = 1; }
    if cursor == length { return status{code = 1}; }
    if value == "inf" || value == "-inf" || value == "+inf" || value == "nan" || value == "-nan" || value == "+nan" || value == "Infinity" || value == "-Infinity" || value == "+Infinity" || value == "NaN" { return status{code = 3}; }
    usize coefficient_start = cursor; usize prefix_end = cursor; usize digits = 0; usize significant = 0; usize fractional = 0; bool point = false; bool nonzero = false; bool sticky = false;
    while cursor < length {
        u8 character = character_at(value, cursor);
        if character == 46 && !point { point = true; cursor = cursor + 1; continue; }
        if character < 48 || character > 57 { break; }
        digits = digits + 1; if point { fractional = fractional + 1; }
        if character != 48 && !nonzero { coefficient_start = cursor; nonzero = true; }
        if nonzero {
            significant = significant + 1;
            if significant <= significant_digit_limit() { prefix_end = cursor + 1; }
            else if character != 48 { sticky = true; }
        }
        cursor = cursor + 1;
    }
    if digits == 0 { return status{code = 1}; }
    i64 exponent = 0;
    if cursor < length {
        u8 marker = character_at(value, cursor); if marker != 101 && marker != 69 { return status{code = 1}; }
        cursor = cursor + 1; bool negative_exponent = false;
        if cursor < length {
            u8 character = character_at(value, cursor);
            if character == 45 || character == 43 { negative_exponent = character == 45; cursor = cursor + 1; }
        }
        usize exponent_start = cursor;
        while cursor < length {
            u8 character = character_at(value, cursor); if character < 48 || character > 57 { return status{code = 1}; }
            if exponent < 100000 { exponent = exponent * 10 + cast(i64, character - 48); }
            cursor = cursor + 1;
        }
        if cursor == exponent_start { return status{code = 1}; }
        if negative_exponent { exponent = -exponent; }
    }
    if !nonzero { result = float_bits(sign); return status{code = 0}; }
    exponent = exponent - cast(i64, fractional);
    i64 order = exponent + cast(i64, significant) - 1;
    if order > 308 { return status{code = 2}; }
    if order < -324 { result = float_bits(sign); return status{code = 0}; }
    if significant > significant_digit_limit() { exponent = exponent + cast(i64, significant - significant_digit_limit()); }
    memory.Bytes numerator_buffer; status numerator_created = memory.allocate(integer_capacity() * 4, out numerator_buffer); if !numerator_created.ok { return numerator_created; } scope memory.bytes_destroy(numerator_buffer);
    memory.Bytes denominator_buffer; status denominator_created = memory.allocate(integer_capacity() * 4, out denominator_buffer); if !denominator_created.ok { return denominator_created; } scope memory.bytes_destroy(denominator_buffer);
    memory.Bytes temporary_buffer; status temporary_created = memory.allocate(integer_capacity() * 4, out temporary_buffer); if !temporary_created.ok { return temporary_created; } scope memory.bytes_destroy(temporary_buffer);
    Integer numerator = integer(numerator_buffer, 0); Integer denominator = integer(denominator_buffer, 1); Integer temporary = integer(temporary_buffer, 0);
    cursor = prefix_end; u64 block = 0; u64 factor = 1; usize block_digits = 0;
    while cursor > coefficient_start {
        cursor = cursor - 1;
        u8 character = character_at(value, cursor);
        if character != 46 {
            block = block + cast(u64, character - 48) * factor; factor = factor * 10; block_digits = block_digits + 1;
            if block_digits == 9 { set_digit(numerator, numerator.used, block); numerator.used = numerator.used + 1; block = 0; factor = 1; block_digits = 0; }
        }
    }
    if block_digits != 0 { set_digit(numerator, numerator.used, block); numerator.used = numerator.used + 1; }
    normalize(numerator);
    if exponent >= 0 { if !decimal_scale(numerator, cast(usize, exponent)) { return status{code = 2}; } }
    else { if !decimal_scale(denominator, cast(usize, -exponent)) { return status{code = 2}; } }
    i64 binary_exponent = order * 3322 / 1000;
    if binary_exponent < 0 {
        copy_integer(temporary, numerator); if !shift_left(temporary, cast(usize, -binary_exponent)) { return status{code = 2}; }
        while compare(temporary, denominator) < 0 { if !multiply(temporary, 2, 0) { return status{code = 2}; } binary_exponent = binary_exponent - 1; }
        while true {
            divide_two(temporary);
            if compare(temporary, denominator) >= 0 { binary_exponent = binary_exponent + 1; }
            else { if !multiply(temporary, 2, 0) { return status{code = 2}; } break; }
        }
        i64 adjustment = 52; if binary_exponent < -1022 { adjustment = 1074 + binary_exponent; }
        if adjustment >= 0 { if !shift_left(temporary, cast(usize, adjustment)) { return status{code = 2}; } }
        else { while adjustment < 0 { divide_two(temporary); adjustment = adjustment + 1; } }
        copy_integer(numerator, temporary);
    } else {
        while compare_scaled(numerator, denominator, binary_exponent, temporary) < 0 { binary_exponent = binary_exponent - 1; }
        while compare_scaled(numerator, denominator, binary_exponent + 1, temporary) >= 0 { binary_exponent = binary_exponent + 1; }
        i64 shift = 52 - binary_exponent;
        if shift >= 0 { if !shift_left(numerator, cast(usize, shift)) { return status{code = 2}; } }
        else { if !shift_left(denominator, cast(usize, -shift)) { return status{code = 2}; } }
    }
    u64 quotient = 0;
    if compare(numerator, denominator) >= 0 {
        u64 divided; status division = quotient_two_digits(numerator, denominator, temporary, out divided);
        if !division.ok { return division; } quotient = divided;
    }
    if !shift_left(numerator, 1) { return status{code = 2}; }
    i32 rounding = compare(numerator, denominator);
    if rounding > 0 || (rounding == 0 && (sticky || (quotient & 1) != 0)) { quotient = quotient + 1; }
    u64 bits = quotient;
    if binary_exponent >= -1022 {
        if quotient == 9007199254740992 { quotient = quotient / 2; binary_exponent = binary_exponent + 1; }
        if binary_exponent > 1023 { return status{code = 2}; }
        bits = (cast(u64, binary_exponent + 1023) << 52) | (quotient - 4503599627370496);
    }
    result = float_bits(sign | bits); return status{code = 0};
}

export status format_f64(f64 value, out text result) {
    u64 bits; unsafe { bits = reinterpret(u64, value); }
    u64 fraction = bits & 4503599627370495; u64 encoded_exponent = (bits >> 52) & 2047;
    if encoded_exponent == 2047 { return status{code = 3}; }
    bool negative = (bits >> 63) != 0;
    if encoded_exponent == 0 && fraction == 0 { if negative { result = "-0.0"; } else { result = "0.0"; } return status{code = 0}; }
    i64 exponent = -1074;
    if encoded_exponent != 0 { fraction = fraction | 4503599627370496; exponent = cast(i64, encoded_exponent) - 1075; }
    while exponent < 0 && (fraction & 1) == 0 { fraction = fraction >> 1; exponent = exponent + 1; }
    memory.Bytes integer_buffer; status created = memory.allocate(integer_capacity() * 4, out integer_buffer); if !created.ok { return created; } scope memory.bytes_destroy(integer_buffer);
    Integer integer_value = integer(integer_buffer, fraction);
    u64 coefficient = 0; i64 scientific_exponent = 0; usize index = 0;
    if exponent < -64 {
        u64 rounded; i64 order; status converted_fraction = fraction_coefficient(fraction, exponent, integer_buffer, out rounded, out order);
        if !converted_fraction.ok { return converted_fraction; } coefficient = rounded; scientific_exponent = order;
    } else {
        usize scale = 0;
        if exponent >= 0 { if !shift_left(integer_value, cast(usize, exponent)) { return status{code = 2}; } }
        else {
            scale = cast(usize, -exponent); usize power = scale;
            while power >= 12 { if !multiply(integer_value, 244140625, 0) { return status{code = 2}; } power = power - 12; }
            u64 factor = 1; while power > 0 { factor = factor * 5; power = power - 1; }
            if !multiply(integer_value, factor, 0) { return status{code = 2}; }
        }
        memory.Bytes decimal; status allocated = memory.allocate(1024, out decimal); if !allocated.ok { return allocated; } scope memory.bytes_destroy(decimal);
        usize count = 0; usize limb = 0;
        while limb < integer_value.used {
            u64 block = digit_at(integer_value, limb); usize digit = 0;
            while digit < 9 { unsafe { *(decimal.data + count) = cast(byte, block % 10); } block = block / 10; count = count + 1; digit = digit + 1; }
            limb = limb + 1;
        }
        unsafe { while count > 1 { if *(decimal.data + count - 1) != cast(byte, 0) { break; } count = count - 1; } }
        scientific_exponent = cast(i64, count) - cast(i64, scale) - 1;
        usize take = count; if take > 17 { take = 17; }
        unsafe { while index < take { coefficient = coefficient * 10 + cast(u64, *(decimal.data + count - index - 1)); index = index + 1; } }
        if count > 17 {
            u64 next; unsafe { next = cast(u64, *(decimal.data + count - 18)); }
            bool rest = false; index = 0;
            unsafe { while index < count - 18 { if *(decimal.data + index) != cast(byte, 0) { rest = true; } index = index + 1; } }
            if next > 5 || (next == 5 && (rest || (coefficient & 1) != 0)) { coefficient = coefficient + 1; }
            if coefficient == 100000000000000000 { coefficient = coefficient / 10; scientific_exponent = scientific_exponent + 1; }
        }
    }
    text coefficient_text; status converted = text.format_u64(coefficient, out coefficient_text); if !converted.ok { return converted; }
    usize length = text.byte_length(coefficient_text);
    while length > 1 { if character_at(coefficient_text, length - 1) != 48 { break; } length = length - 1; }
    memory.Bytes output; status output_created = memory.allocate(32, out output); if !output_created.ok { return output_created; } scope memory.bytes_destroy(output);
    usize written = 0;
    unsafe {
        if negative { *(output.data + written) = cast(byte, 45); written = written + 1; }
        *(output.data + written) = cast(byte, character_at(coefficient_text, 0)); written = written + 1;
        *(output.data + written) = cast(byte, 46); written = written + 1;
        if length == 1 { *(output.data + written) = cast(byte, 48); written = written + 1; }
        index = 1; while index < length { *(output.data + written) = cast(byte, character_at(coefficient_text, index)); written = written + 1; index = index + 1; }
        *(output.data + written) = cast(byte, 101); written = written + 1;
    }
    text exponent_text; status exponent_formatted = text.format_i64(scientific_exponent, out exponent_text); if !exponent_formatted.ok { return exponent_formatted; }
    index = 0;
    unsafe { while index < text.byte_length(exponent_text) { *(output.data + written) = cast(byte, character_at(exponent_text, index)); written = written + 1; index = index + 1; } }
    output.length = written; return text.decode_utf8(output, out result);
}
