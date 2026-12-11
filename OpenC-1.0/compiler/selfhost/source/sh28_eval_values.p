import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

// A value record stores raw low/high words, a shared frontend type ID and an
// optional address of another value record. Values never borrow cell source.
unsafe ptr byte sh28_value(ref Sh28Session session, usize index) {
    if index >= session.value_capacity { session.valid = false; return session.values; }
    return session.values + index * record_stride();
}
unsafe void sh28_zero(ptr byte value, usize type_id) {
    usize field = 0; while field < 5 { write_record_field(value, 0, field, 0); field = field + 1; }
    write_record_field(value, 0, 2, type_id);
}
unsafe void sh28_copy(ptr byte destination, ptr byte source) {
    usize field = 0; while field < 5 {
        write_record_field(destination, 0, field, read_record_field(source, 0, field)); field = field + 1;
    }
}
unsafe ptr byte sh28_deref(ptr byte value) {
    usize address = read_record_field(value, 0, 3);
    if address != 0 { return resolution_pointer_decode(address); }
    return value;
}
unsafe usize sh28_word(ptr byte value) { return read_record_field(sh28_deref(value), 0, 0); }
unsafe i64 sh28_signed(usize value) {
    i64 result = 0; ptr byte representation = reinterpret(ptr byte, &result);
    write_usize(representation, 0, value); return result;
}
unsafe usize sh28_bits(i64 value) { return read_usize(reinterpret(ptr byte, &value), 0); }
unsafe text sh28_text(ptr byte value) {
    value = sh28_deref(value);
    return text.from_utf8(resolution_pointer_decode(read_record_field(value, 0, 0)), read_record_field(value, 0, 1));
}
unsafe void sh28_set_text(ref Sh28Session session, ptr byte value, text string) {
    usize length = text.byte_length(string);
    ptr byte data = sh28_allocate(session, length);
    if data == null { return; }
    text.copy_utf8_unchecked(data, string);
    write_record_field(value, 0, 0, resolution_pointer_encode(data));
    write_record_field(value, 0, 1, length);
}
unsafe void sh28_format(ref Sh28Session session, ptr byte value, ref DBuffer output) {
    value = sh28_deref(value);
    usize type_id = native_representation_type(session.context, read_record_field(value, 0, 2));
    usize kind = read_record_field(session.context.type_data, type_id, 0);
    usize word = sh28_word(value);
    if kind == 7 { d_put(output, sh28_text(value)); }
    else if kind == 5 { if word != 0 { d_put(output, "true"); } else { d_put(output, "false"); } }
    else if kind == 2 { sh28_put_signed(output, sh28_signed(word)); }
    else if kind == 1 { d_put(output, "void"); }
    else if kind == 4 {
        sh28_format_float(output, sh28_float_value(session.context, value));
    } else { d_put_usize(output, word); }
}
unsafe bool sh28_integer_fits(ref IrContext context, usize type_id, usize bits) {
    type_id = native_representation_type(context, type_id);
    usize kind = read_record_field(context.type_data, type_id, 0);
    usize width = read_record_field(context.type_data, type_id, 3);
    if width == 0 { width = 64; }
    if kind == 2 {
        i64 value = sh28_signed(bits);
        if width == 64 { return true; }
        i64 maximum = cast(i64, (cast(u64, 1) << (width - 1)) - cast(u64, 1));
        return value >= -maximum - 1 && value <= maximum;
    }
    if (kind == 3 || kind == 6) && width < 64 {
        return cast(u64, bits) <= (cast(u64, 1) << width) - cast(u64, 1);
    }
    return true;
}
unsafe bool sh28_numeric(ref Sh28Session session, ref IrContext context,
    usize instruction, ptr byte destination, ptr byte left, ptr byte right) {
    usize type_id = native_representation_type(context, read_record_field(left, 0, 2));
    usize kind = read_record_field(context.type_data, type_id, 0);
    usize a = sh28_word(left); usize b = sh28_word(right); usize result = 0;
    if kind == 13 { a = read_record_field(left, 0, 0); }
    if read_record_field(context.type_data, read_record_field(right, 0, 2), 0) == 13 { b = read_record_field(right, 0, 0); }
    DBuffer operation = d_buffer_create(32); ptr byte operation_cleanup_owner = reinterpret(ptr byte, &operation); scope d_buffer_destroy_owner(operation_cleanup_owner);
    d_put_instruction_text(context, operation, instruction); text op = d_buffer_text(operation);
    bool compare = read_record_field(context.instruction_data, instruction, 2) == ir_op_compare();
    if compare && kind == 9 && (op == "==" || op == "!=") {
        bool equal = sh28_values_equal(context, left, right, 0);
        if (op == "==" && equal) || (op == "!=" && !equal) { write_record_field(destination, 0, 0, 1); }
        return true;
    }
    if kind == 13 && !compare {
        if op != "+" && op != "-" { return false; }
        usize right_kind = read_record_field(context.type_data, read_record_field(right, 0, 2), 0);
        if right_kind == 13 || right_kind == 12 { return false; }
        NativeLayout element = native_layout(context, read_record_field(context.type_data, type_id, 1), 0);
        if !element.valid || element.size == 0 { return false; }
        usize scale = element.size;
        if read_record_field(left, 0, 3) != 0 { scale = record_stride(); }
        bool subtract = op == "-"; usize magnitude = b;
        if right_kind == 2 && sh28_signed(b) < 0 { magnitude = (~b) + 1; subtract = !subtract; }
        if magnitude > ~cast(usize, 0) / scale { return false; }
        usize delta = magnitude * scale;
        if subtract { if a < delta { return false; } result = a - delta; }
        else { if a > ~cast(usize, 0) - delta { return false; } result = a + delta; }
        write_record_field(destination, 0, 0, result);
        if read_record_field(left, 0, 3) != 0 { write_record_field(destination, 0, 3, result); }
        return true;
    }
    if kind == 7 {
        if op != "==" && op != "!=" { return false; }
        bool equal = text.equal(sh28_text(left), sh28_text(right));
        if (op == "==" && equal) || (op == "!=" && !equal) { result = 1; }
    } else if kind == 4 {
        usize width = read_record_field(context.type_data, native_representation_type(context, read_record_field(destination, 0, 2)), 3);
        f64 x = sh28_float_value(context, left); f64 y = sh28_float_value(context, right);
        f64 z = 0.0;
        if compare {
            bool answer = false;
            if op == "==" { answer = x == y; } else if op == "!=" { answer = x != y; }
            else if op == "<" { answer = x < y; } else if op == ">" { answer = x > y; }
            else if op == "<=" { answer = x <= y; } else if op == ">=" { answer = x >= y; }
            else { return false; }
            if answer { result = 1; }
        } else {
            if op == "+" { z = x + y; } else if op == "-" { z = x - y; }
            else if op == "*" { z = x * y; } else if op == "/" { z = x / y; } else { return false; }
            if width == 32 { result = cast(usize, native_f32_bits(cast(f32, z))); }
            else { result = cast(usize, native_f64_bits(z)); }
        }
    } else if compare {
        bool answer = false;
        if op == "==" { answer = a == b; } else if op == "!=" { answer = a != b; }
        else if kind == 2 {
            i64 x = sh28_signed(a); i64 y = sh28_signed(b);
            if op == "<" { answer = x < y; } else if op == ">" { answer = x > y; }
            else if op == "<=" { answer = x <= y; } else if op == ">=" { answer = x >= y; } else { return false; }
        } else {
            if op == "<" { answer = a < b; } else if op == ">" { answer = a > b; }
            else if op == "<=" { answer = a <= b; } else if op == ">=" { answer = a >= b; } else { return false; }
        }
        if answer { result = 1; }
    } else if op == "&" { result = a & b; } else if op == "|" { result = a | b; }
    else if op == "^" { result = a ^ b; }
    else if kind == 2 {
        i64 x = sh28_signed(a); i64 y = sh28_signed(b); i64 z = 0;
        i64 signed_maximum = cast(i64, 9223372036854775807); i64 minimum = -signed_maximum - cast(i64, 1);
        if op == "+" {
            if (y > 0 && x > signed_maximum - y) || (y < 0 && x < minimum - y) { return false; } z = x + y;
        } else if op == "-" {
            if (y < 0 && x > signed_maximum + y) || (y > 0 && x < minimum + y) { return false; } z = x - y;
        } else if op == "*" {
            if x != 0 && y != 0 {
                if (x == minimum && y == -1) || (y == minimum && x == -1) { return false; }
                if x > 0 { if (y > 0 && x > signed_maximum / y) || (y < 0 && y < minimum / x) { return false; } }
                else { if (y > 0 && x < minimum / y) || (y < 0 && x < signed_maximum / y) { return false; } }
            } z = x * y;
        } else if op == "/" || op == "%" {
            if y == 0 || (x == minimum && y == -1) { return false; }
            if op == "/" { z = x / y; } else { z = x % y; }
        } else if op == ">>" || op == "<<" {
            usize width = read_record_field(context.type_data, type_id, 3); if width == 0 { width = 64; }
            if y < 0 || b >= width { return false; }
            if op == ">>" { z = x >> cast(i64, b); } else {
                z = x; usize shifted = 0;
                while shifted < b {
                    if z > signed_maximum / 2 || z < minimum / 2 { return false; }
                    z = z * 2; shifted = shifted + 1;
                }
            }
        } else { return false; }
        result = sh28_bits(z);
    } else {
        usize maximum = ~cast(usize, 0);
        if op == "+" { if a > maximum - b { return false; } result = a + b; }
        else if op == "-" { if a < b { return false; } result = a - b; }
        else if op == "*" { if b != 0 && a > maximum / b { return false; } result = a * b; }
        else if op == "/" || op == "%" { if b == 0 { return false; } if op == "/" { result = a / b; } else { result = a % b; } }
        else if op == "<<" || op == ">>" {
            usize width = read_record_field(context.type_data, type_id, 3); if width == 0 { width = 64; }
            if b >= width { return false; }
            if op == "<<" { if a > maximum >> b { return false; } result = a << b; } else { result = a >> b; }
        } else { return false; }
    }
    if !compare && !sh28_integer_fits(context, read_record_field(destination, 0, 2), result) { return false; }
    write_record_field(destination, 0, 0, result); return true;
}

unsafe void sh28_put_signed(ref DBuffer output, i64 number) {
    if number < 0 {
        d_put(output, "-");
        usize magnitude = cast(usize, -(number + 1)) + 1;
        d_put_usize(output, magnitude);
    } else { d_put_usize(output, cast(usize, number)); }
}

unsafe f64 sh28_float_value(ref IrContext context, ptr byte value) {
    usize bits = sh28_word(value);
    usize width = read_record_field(context.type_data, native_representation_type(context, read_record_field(value, 0, 2)), 3);
    if width == 32 {
        f32 small_result = cast(f32, 0.0); *reinterpret(ptr u32, &small_result) = cast(u32, bits); return cast(f64, small_result);
    }
    f64 result = 0.0; write_usize(reinterpret(ptr byte, &result), 0, bits); return result;
}
unsafe bool sh28_cast_value(ref Sh28Session session, ref IrContext context, usize instruction,
    ptr byte destination, ptr byte source) {
    usize from = native_representation_type(context, read_record_field(source, 0, 2)); usize to = native_representation_type(context, read_record_field(destination, 0, 2));
    usize from_kind = read_record_field(context.type_data, from, 0);
    usize to_kind = read_record_field(context.type_data, to, 0);
    usize value = sh28_word(source); usize width = read_record_field(context.type_data, to, 3);
    bool unchecked = d_instruction_text_is(context, instruction, "cast_unchecked");
    if read_record_field(context.instruction_data, instruction, 2) == ir_op_reinterpret() {
        if from_kind == 13 {
            value = read_record_field(source, 0, 0);
            if to_kind == 13 { write_record_field(destination, 0, 3, read_record_field(source, 0, 3)); }
        }
        write_record_field(destination, 0, 0, value); write_record_field(destination, 0, 1, read_record_field(source, 0, 1)); return true;
    }
    if to_kind == 4 {
        f64 floating = 0.0;
        if from_kind == 4 { floating = sh28_float_value(context, source); }
        else if from_kind == 2 { floating = cast(f64, sh28_signed(value)); }
        else { floating = cast(f64, cast(u64, value)); }
        if width == 32 { value = cast(usize, native_f32_bits(cast(f32, floating))); }
        else { value = cast(usize, native_f64_bits(floating)); }
    } else if from_kind == 4 {
        f64 floating = sh28_float_value(context, source);
        if floating != floating { return false; }
        usize raw = cast(usize, native_f64_bits(floating));
        usize exponent_bits = (raw >> 52) & 2047;
        usize fraction = raw & 4503599627370495;
        bool negative = (raw >> 63) != 0;
        if exponent_bits == 0 && fraction == 0 { value = 0; }
        else {
            if exponent_bits < 1023 || exponent_bits >= 1087 { return false; }
            usize exponent = exponent_bits - 1023;
            usize magnitude = fraction | 4503599627370496;
            if exponent >= 52 { magnitude = magnitude << (exponent - 52); }
            else {
                usize shift = 52 - exponent;
                if (magnitude & ((cast(usize, 1) << shift) - 1)) != 0 { return false; }
                magnitude = magnitude >> shift;
            }
            if negative {
                if to_kind != 2 || magnitude > (cast(usize, 1) << 63) { return false; }
                value = (~magnitude) + 1;
            } else {
                if to_kind == 2 && magnitude > cast(usize, 9223372036854775807) { return false; }
                value = magnitude;
            }
        }
        if !unchecked && !sh28_integer_fits(context, to, value) { return false; }
    } else {
        if !unchecked {
            if from_kind == 2 && (to_kind == 3 || to_kind == 6) && sh28_signed(value) < 0 { return false; }
            if (from_kind == 3 || from_kind == 6) && to_kind == 2 && value > cast(usize, 9223372036854775807) { return false; }
            if !sh28_integer_fits(context, to, value) { return false; }
        }
        if width != 0 && width < 64 {
            usize mask = (cast(usize, 1) << width) - 1; value = value & mask;
            if to_kind == 2 && value >= (cast(usize, 1) << (width - 1)) { value = value | ~mask; }
        }
    }
    write_record_field(destination, 0, 0, value); return true;
}
unsafe void sh28_format_float(ref DBuffer output, f64 value) {
    if value != value { d_put(output, "nan"); return; }
    if value > 1.7976931348623157e308 { d_put(output, "inf"); return; }
    if value < -1.7976931348623157e308 { d_put(output, "-inf"); return; }
    if value < 0.0 { d_put(output, "-"); value = -value; }
    if value == 0.0 {
        u64 bits = reinterpret(u64, value);
        if bits >> 63 != 0 { d_put(output, "-0.0"); } else { d_put(output, "0.0"); }
        return;
    }
    i64 exponent = 0;
    while value >= 10.0 { value = value / 10.0; exponent = exponent + 1; }
    while value < 1.0 { value = value * 10.0; exponent = exponent - 1; }
    usize digit = 0;
    // Display at most seventeen significant decimal digits. Differential
    // execution checks compare exact bits separately from display formatting.
    while digit < 17 {
        usize whole = 0;
        while value >= 1.0 && whole < 9 { value = value - 1.0; whole = whole + 1; }
        d_put_byte(output, cast(u8, whole + 48));
        value = value * 10.0;
        digit = digit + 1;
        if value == 0.0 { if digit == 1 { d_put(output, ".0"); } break; }
        if digit == 1 { d_put(output, "."); }
    }
    if exponent != 0 { d_put(output, "e"); sh28_put_signed(output, exponent); }
}

unsafe bool sh28_eval_saturating(ref Sh28Session session, ref IrContext context, usize instruction, ptr byte destination) {
    if d_operand_count(context, instruction) != 2 { return false; }
    usize type_id = read_record_field(destination, 0, 2);
    usize kind = read_record_field(context.type_data, type_id, 0);
    usize width = read_record_field(context.type_data, type_id, 3); if width == 0 { width = 64; }
    if kind != 2 && kind != 3 && kind != 6 { return false; }
    usize a = sh28_word(sh28_value(session, d_operand_value(context, instruction, 0)));
    usize b = sh28_word(sh28_value(session, d_operand_value(context, instruction, 1)));
    bool add = native_call_name_is(context, instruction, "saturating_add");
    bool sub = native_call_name_is(context, instruction, "saturating_sub");
    usize result = 0;
    if kind == 2 {
        i64 maximum = 9223372036854775807;
        if width < 64 { maximum = cast(i64, (cast(usize, 1) << (width - 1)) - 1); }
        i64 minimum = -maximum - 1; i64 x = sh28_signed(a); i64 y = sh28_signed(b); i64 z = 0;
        if add {
            if y > 0 && x > maximum - y { z = maximum; }
            else if y < 0 && x < minimum - y { z = minimum; }
            else { z = x + y; }
            result = sh28_bits(z);
        } else if sub {
            if y < 0 && x > maximum + y { z = maximum; }
            else if y > 0 && x < minimum + y { z = minimum; }
            else { z = x - y; }
            result = sh28_bits(z);
        } else {
            usize x_magnitude = a; usize y_magnitude = b;
            if x < 0 { x_magnitude = (~a) + 1; } if y < 0 { y_magnitude = (~b) + 1; }
            bool negative = (x < 0) != (y < 0);
            usize limit = cast(usize, maximum); if negative { limit = limit + 1; }
            if y_magnitude != 0 && x_magnitude > limit / y_magnitude { if negative { result = sh28_bits(minimum); } else { result = sh28_bits(maximum); } }
            else {
                result = x_magnitude * y_magnitude;
                if negative && result != 0 { result = (~result) + 1; }
            }
        }
    } else {
        usize maximum_unsigned = ~cast(usize, 0);
        if width < 64 { maximum_unsigned = (cast(usize, 1) << width) - 1; }
        if add { if a > maximum_unsigned - b { result = maximum_unsigned; } else { result = a + b; } }
        else if sub { if a >= b { result = a - b; } }
        else { if b != 0 && a > maximum_unsigned / b { result = maximum_unsigned; } else { result = a * b; } }
    }
    write_record_field(destination, 0, 0, result); return true;
}

unsafe bool sh28_values_equal(ref IrContext context, ptr byte left, ptr byte right, usize depth) {
    if depth > 64 { return false; }
    left = sh28_deref(left); right = sh28_deref(right);
    usize type_id = native_representation_type(context, read_record_field(left, 0, 2));
    usize kind = read_record_field(context.type_data, type_id, 0);
    if kind == 7 { return text.equal(sh28_text(left), sh28_text(right)); }
    if kind == 4 { return sh28_float_value(context, left) == sh28_float_value(context, right); }
    if kind == 9 {
        usize owner = c_named_type_symbol(context, type_id);
        if owner < context.symbols.length && read_record_field(context.symbol_data, owner, 0) == resolution_symbol_enum() { return sh28_word(left) == sh28_word(right); }
    }
    if kind == 9 || kind == 10 {
        usize count = read_record_field(left, 0, 1);
        if count != read_record_field(right, 0, 1) { return false; }
        ptr byte a = resolution_pointer_decode(sh28_word(left)); ptr byte b = resolution_pointer_decode(sh28_word(right));
        usize index = 0;
        while index < count {
            ptr byte member = a + index * record_stride(); usize selected = index;
            if kind == 9 {
                selected = 0;
                while selected < count && read_record_field(b + selected * record_stride(), 0, 4) != read_record_field(member, 0, 4) { selected = selected + 1; }
                if selected == count { return false; }
            }
            if !sh28_values_equal(context, member, b + selected * record_stride(), depth + 1) { return false; }
            index = index + 1;
        } return true;
    }
    if kind == 14 {
        if (sh28_word(left) != 0) != (sh28_word(right) != 0) { return false; }
        if sh28_word(left) == 0 { return true; }
        return sh28_values_equal(context, resolution_pointer_decode(read_record_field(left, 0, 1)), resolution_pointer_decode(read_record_field(right, 0, 1)), depth + 1);
    }
    return sh28_word(left) == sh28_word(right);
}
