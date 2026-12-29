import system.memory;
import system.text;

bool sh39_benchmark_revision_count(usize pairs) { return pairs >= 3 && pairs <= 31; }
bool sh39_benchmark_revision_candidate_first(usize pair) { return pair % 2 == 1; }
bool sh39_benchmark_revision_gain(f64 median, usize wins, usize pairs) {
    return sh39_benchmark_revision_count(pairs) && median < 0.0 && wins > pairs / 2 && wins <= pairs;
}
bool sh39_benchmark_revision_accept(bool samples, bool identical, bool allow_difference, bool gain, bool require_gain) {
    return samples && (identical || allow_difference) && (gain || !require_gain);
}

unsafe bool sh39_benchmark_revision_round6(f64 value, ref i64 micros) {
    if value != value || value > 1200.0 || value < -1200.0 { return false; }
    u64 bits = reinterpret(u64, value); usize exponent = cast(usize, (bits >> 52) & 2047);
    usize mantissa = cast(usize, bits & 4503599627370495);
    if exponent == 0 { exponent = 1; } else { mantissa = mantissa | 4503599627370496; }
    usize first = (mantissa & 4294967295) * 15625;
    usize second = (mantissa >> 32) * 15625;
    usize carry = (first >> 32) + (second & 4294967295);
    usize low = (first & 4294967295) | ((carry & 4294967295) << 32);
    usize high = (second >> 32) + (carry >> 32);
    usize shift = 1069 - exponent; usize integral = 0; bool above = false; bool tie = false;
    if shift < 64 {
        integral = (high << (64 - shift)) | (low >> shift);
        usize remainder = low & ((cast(usize, 1) << shift) - 1); usize half = cast(usize, 1) << (shift - 1);
        above = remainder > half; tie = remainder == half;
    } else if shift == 64 {
        integral = high; usize half = cast(usize, 1) << 63; above = low > half; tie = low == half;
    } else if shift <= 68 {
        usize width = shift - 64; integral = high >> width;
        usize remainder = high & ((cast(usize, 1) << width) - 1); usize half = cast(usize, 1) << (width - 1);
        above = remainder > half || (remainder == half && low != 0); tie = remainder == half && low == 0;
    }
    if above || (tie && integral % 2 == 1) { integral = integral + 1; }
    micros = cast(i64, integral); if bits >> 63 != 0 { micros = -micros; } return true;
}

unsafe bool sh39_benchmark_revision_put(ptr byte target, usize capacity, ref usize written, text value) {
    usize count = text.byte_length(value);
    if target == null || written > capacity || count > capacity - written { return false; }
    text.copy_utf8_unchecked(target + written, value); written = written + count; return true;
}

unsafe bool sh39_benchmark_revision_integer(ptr byte target, usize capacity, ref usize written, usize value, usize width) {
    usize power = 1; usize digits = 1;
    while value / power >= 10 { power = power * 10; digits = digits + 1; }
    while width > digits {
        if !sh39_benchmark_revision_put(target, capacity, written, "0") { return false; } width = width - 1;
    }
    while power != 0 {
        if target == null || written >= capacity { return false; }
        *(target + written) = cast(byte, value / power + 48); written = written + 1;
        value = value % power; power = power / 10;
    }
    return true;
}

i64 sh39_benchmark_revision_apply(i64 value, usize function, usize operations, bool control) {
    usize operation = 0;
    while operation < operations {
        i64 amount = cast(i64, ((function + 1) * (operation + 3)) % 97 + 1);
        if control && operation % 3 == 0 { if value % 2 == 0 { value = value + amount; } else { value = value - amount; } }
        else if control && operation % 3 == 1 { value = value + 1 + amount * 2; }
        else if operation % 3 == 2 { value = value - amount / 2; }
        else { value = value + amount; }
        operation = operation + 1;
    }
    return value;
}

unsafe bool sh39_benchmark_revision_source(bool control, usize file_index, ptr byte target, usize capacity, ref usize written) {
    usize functions = 256; usize operations = 12; usize files = 8;
    if control { functions = 64; operations = 9; files = 4; }
    if file_index >= files { return false; }
    usize local = 0; bool passed = true;
    while passed && local < functions {
        usize function = file_index * functions + local;
        passed = sh39_benchmark_revision_put(target, capacity, written, "i64 sh27_work_") &&
            sh39_benchmark_revision_integer(target, capacity, written, function, 6) &&
            sh39_benchmark_revision_put(target, capacity, written, "(i64 value) {\n");
        usize operation = 0;
        while passed && operation < operations {
            usize amount = ((function + 1) * (operation + 3)) % 97 + 1;
            if control && operation % 3 == 0 {
                passed = sh39_benchmark_revision_put(target, capacity, written, "    if value % 2 == 0 {\n        value = value + ") &&
                    sh39_benchmark_revision_integer(target, capacity, written, amount, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, ";\n    } else {\n        value = value - ") &&
                    sh39_benchmark_revision_integer(target, capacity, written, amount, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, ";\n    }\n");
            } else if control && operation % 3 == 1 {
                passed = sh39_benchmark_revision_put(target, capacity, written, "    i64 cursor_") &&
                    sh39_benchmark_revision_integer(target, capacity, written, operation, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, " = 0;\n    while cursor_") &&
                    sh39_benchmark_revision_integer(target, capacity, written, operation, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, " < 2 {\n        value = value + cursor_") &&
                    sh39_benchmark_revision_integer(target, capacity, written, operation, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, " + ") &&
                    sh39_benchmark_revision_integer(target, capacity, written, amount, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, ";\n        cursor_") &&
                    sh39_benchmark_revision_integer(target, capacity, written, operation, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, " = cursor_") &&
                    sh39_benchmark_revision_integer(target, capacity, written, operation, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, " + 1;\n    }\n");
            } else {
                text prefix = "    value = value + "; if operation % 3 == 1 { prefix = "    value = value * 1 + "; }
                if operation % 3 == 2 { prefix = "    value = value - "; amount = amount / 2; }
                passed = sh39_benchmark_revision_put(target, capacity, written, prefix) &&
                    sh39_benchmark_revision_integer(target, capacity, written, amount, 0) &&
                    sh39_benchmark_revision_put(target, capacity, written, ";\n");
            }
            operation = operation + 1;
        }
        passed = passed && sh39_benchmark_revision_put(target, capacity, written, "    return value;\n}\n\n"); local = local + 1;
    }
    if passed && file_index == 0 {
        passed = sh39_benchmark_revision_put(target, capacity, written, "i32 main() {\n    i64 value = 0;\n");
        i64 expected = 0; usize function = 0;
        while passed && function < functions {
            passed = sh39_benchmark_revision_put(target, capacity, written, "    value = sh27_work_") &&
                sh39_benchmark_revision_integer(target, capacity, written, function, 6) &&
                sh39_benchmark_revision_put(target, capacity, written, "(value);\n");
            expected = sh39_benchmark_revision_apply(expected, function, operations, control); function = function + 1;
        }
        passed = passed && sh39_benchmark_revision_put(target, capacity, written, "    if value != ");
        if expected < 0 { passed = passed && sh39_benchmark_revision_put(target, capacity, written, "-"); expected = -expected; }
        passed = passed && sh39_benchmark_revision_integer(target, capacity, written, cast(usize, expected), 0) &&
            sh39_benchmark_revision_put(target, capacity, written, " { return 1; }\n    return 0;\n}\n");
    }
    return passed;
}

unsafe bool sh39_benchmark_revision_model_contract() {
    i64 micros = 0;
    if !sh39_benchmark_revision_round6(0.0000005, micros) || micros != 0 ||
        !sh39_benchmark_revision_round6(0.0000025, micros) || micros != 3 ||
        !sh39_benchmark_revision_round6(-0.0000025, micros) || micros != -3 ||
        !sh39_benchmark_revision_round6(0.0000035, micros) || micros != 3 ||
        !sh39_benchmark_revision_round6(1200.0, micros) || micros != 1200000000 ||
        sh39_benchmark_revision_round6(1201.0, micros) { return false; }
    if sh39_benchmark_revision_count(2) || !sh39_benchmark_revision_count(3) || !sh39_benchmark_revision_count(31) ||
        sh39_benchmark_revision_count(32) || !sh39_benchmark_revision_gain(-0.5, 6, 11) ||
        sh39_benchmark_revision_gain(-0.5, 5, 11) || sh39_benchmark_revision_gain(0.0, 11, 11) ||
        sh39_benchmark_revision_accept(false, true, true, true, true) ||
        sh39_benchmark_revision_accept(true, false, false, true, true) ||
        !sh39_benchmark_revision_accept(true, false, true, true, true) ||
        sh39_benchmark_revision_accept(true, true, true, false, true) { return false; }
    usize pair = 0; while pair < 31 {
        if sh39_benchmark_revision_candidate_first(pair) != (pair % 2 == 1) { return false; } pair = pair + 1;
    }
    return true;
}
