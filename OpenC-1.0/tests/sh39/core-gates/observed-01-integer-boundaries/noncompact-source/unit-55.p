import system.memory;

i64 sh39_assets_integer(f64 value) {
    bool negative = value < 0.0;
    if negative { value = -value; }
    usize result = 0; usize place = 16777216;
    while place != 0 {
        if value >= cast(f64, place) { value = value - cast(f64, place); result = result + place; }
        place = place / 2;
    }
    if negative { return -cast(i64, result); }
    return cast(i64, result);
}

f64 sh39_assets_sin(f64 value) {
    f64 pi = 3.1415926535897932384626433832795;
    while value > pi { value = value - 2.0 * pi; }
    while value < -pi { value = value + 2.0 * pi; }
    f64 term = value; f64 result = value;
    usize index = 1;
    while index < 18 {
        term = -term * value * value / cast(f64, (index * 2) * (index * 2 + 1));
        result = result + term; index = index + 1;
    }
    return result;
}

f64 sh39_assets_lanczos(f64 value) {
    if value < -3.0 || value >= 3.0 { return 0.0; }
    if value == 0.0 { return 1.0; }
    f64 argument = value * 3.1415926535897932384626433832795;
    return sh39_assets_sin(argument) / argument * sh39_assets_sin(argument / 3.0) / (argument / 3.0);
}

unsafe bool sh39_assets_coefficients(usize input, usize output, ptr byte bounds, ptr byte weights, usize stride) {
    f64 scale = cast(f64, input) / cast(f64, output);
    f64 filter_scale = scale;
    if filter_scale < 1.0 { filter_scale = 1.0; }
    f64 support = 3.0 * filter_scale;
    ptr byte temporary_storage = memory.alloc(stride * 8);
    ptr f64 temporary = reinterpret(ptr f64, temporary_storage);
    if temporary == null { return false; }
    scope memory.free(temporary_storage);
    usize column = 0;
    while column < output {
        f64 center = (cast(f64, column) + 0.5) * scale;
        i64 minimum = sh39_assets_integer(center - support + 0.5);
        i64 maximum = sh39_assets_integer(center + support + 0.5);
        if minimum < 0 { minimum = 0; }
        if maximum > cast(i64, input) { maximum = cast(i64, input); }
        usize count = cast(usize, maximum - minimum);
        if count > stride { return false; }
        write_usize(bounds, column * 16, cast(usize, minimum));
        write_usize(bounds, column * 16 + 8, count);
        f64 total = 0.0; usize index = 0;
        while index < count {
            f64 weight = sh39_assets_lanczos((cast(f64, index) + cast(f64, minimum) - center + 0.5) / filter_scale);
            *(temporary + index) = weight; total = total + weight; index = index + 1;
        }
        if total == 0.0 { return false; }
        index = 0;
        while index < count {
            f64 value = *(temporary + index) / total * 4194304.0;
            if value < 0.0 { value = value - 0.5; } else { value = value + 0.5; }
            i64 coefficient = sh39_assets_integer(value);
            write_usize(weights, (column * stride + index) * 8, cast_unchecked(usize, coefficient));
            index = index + 1;
        }
        column = column + 1;
    }
    return true;
}

unsafe bool sh39_assets_pass(ptr byte source, usize width, usize height, usize target, bool vertical, ptr byte destination) {
    usize input = width; usize rows = height;
    if vertical { input = height; rows = width; }
    usize stride = ((input * 3 + target - 1) / target) * 2 + 3;
    ptr byte bounds = memory.alloc(target * 16);
    ptr byte weights = memory.alloc(target * stride * 8);
    if bounds == null || weights == null { memory.free(bounds); memory.free(weights); return false; }
    scope memory.free(bounds); scope memory.free(weights);
    if !sh39_assets_coefficients(input, target, bounds, weights, stride) { return false; }
    usize row = 0;
    while row < rows {
        usize column = 0;
        while column < target {
            usize start = read_usize(bounds, column * 16);
            usize count = read_usize(bounds, column * 16 + 8);
            i64 blue = 2097152; i64 green = 2097152; i64 red = 2097152; i64 alpha = 2097152;
            usize index = 0;
            while index < count {
                usize offset = (row * width + start + index) * 4;
                if vertical { offset = ((start + index) * width + row) * 4; }
                i64 weight = cast_unchecked(i64, read_usize(weights, (column * stride + index) * 8));
                blue = blue + cast(i64, *(source + offset)) * weight;
                green = green + cast(i64, *(source + offset + 1)) * weight;
                red = red + cast(i64, *(source + offset + 2)) * weight;
                alpha = alpha + cast(i64, *(source + offset + 3)) * weight;
                index = index + 1;
            }
            usize target_offset = (row * target + column) * 4;
            if vertical { target_offset = (column * width + row) * 4; }
            *(destination + target_offset) = cast(byte, sh39_assets_clip(blue));
            *(destination + target_offset + 1) = cast(byte, sh39_assets_clip(green));
            *(destination + target_offset + 2) = cast(byte, sh39_assets_clip(red));
            *(destination + target_offset + 3) = cast(byte, sh39_assets_clip(alpha));
            column = column + 1;
        }
        row = row + 1;
    }
    return true;
}

usize sh39_assets_clip(i64 value) {
    if value < 0 { return 0; }
    if value >= 1073741824 { return 255; }
    return cast(usize, value >> 22);
}

usize sh39_assets_round_ratio(usize numerator, usize denominator) {
    usize result = numerator / denominator; usize remainder = numerator % denominator;
    if remainder * 2 > denominator || (remainder * 2 == denominator && result % 2 != 0) { result = result + 1; }
    return result;
}

unsafe bool sh39_assets_resize(ref DBuffer source, usize width, usize height, ref DBuffer canvas, ptr byte bounds) {
    if width == 0 || height == 0 || width > 4096 || height > 4096 || source.length != width * height * 4 ||
        canvas.data == null || canvas.capacity < 9216 { return false; }
    bool transparent = false; usize index = 0;
    while index < source.length {
        usize alpha = cast(usize, *(source.data + index + 3));
        if alpha == 0 { transparent = true; }
        usize channel = 0;
        while channel < 3 {
            usize value = cast(usize, *(source.data + index + channel)) * alpha + 128;
            *(source.data + index + channel) = cast(byte, (value + (value >> 8)) >> 8);
            channel = channel + 1;
        }
        index = index + 4;
    }
    if !transparent { return false; }
    usize scaled_width = 48; usize scaled_height = 48;
    if width > height { scaled_height = sh39_assets_round_ratio(height * 48, width); }
    if height > width { scaled_width = sh39_assets_round_ratio(width * 48, height); }
    if scaled_width == 0 || scaled_height == 0 { return false; }
    ptr byte intermediate = memory.alloc(scaled_width * height * 4);
    ptr byte scaled = memory.alloc(scaled_width * scaled_height * 4);
    if intermediate == null || scaled == null { memory.free(intermediate); memory.free(scaled); return false; }
    scope memory.free(intermediate); scope memory.free(scaled);
    if !sh39_assets_pass(source.data, width, height, scaled_width, false, intermediate) ||
        !sh39_assets_pass(intermediate, scaled_width, height, scaled_height, true, scaled) { return false; }
    index = 0;
    while index < 9216 { *(canvas.data + index) = cast(byte, 0); index = index + 1; }
    usize left = (48 - scaled_width) / 2; usize top = (48 - scaled_height) / 2;
    usize minimum_x = 48; usize minimum_y = 48; usize maximum_x = 0; usize maximum_y = 0;
    usize row = 0;
    while row < scaled_height {
        usize column = 0;
        while column < scaled_width {
            usize source_at = (row * scaled_width + column) * 4;
            usize target_at = ((row + top) * 48 + column + left) * 4;
            usize alpha = cast(usize, *(scaled + source_at + 3));
            *(canvas.data + target_at + 3) = cast(byte, alpha);
            usize channel = 0;
            while channel < 3 {
                usize value = cast(usize, *(scaled + source_at + channel));
                if alpha != 0 && alpha != 255 {
                    value = value * 255 / alpha;
                    if value > 255 { value = 255; }
                }
                *(canvas.data + target_at + channel) = cast(byte, value * alpha / 255);
                channel = channel + 1;
            }
            if alpha >= 16 {
                if column + left < minimum_x { minimum_x = column + left; }
                if row + top < minimum_y { minimum_y = row + top; }
                if column + left + 1 > maximum_x { maximum_x = column + left + 1; }
                if row + top + 1 > maximum_y { maximum_y = row + top + 1; }
            }
            column = column + 1;
        }
        row = row + 1;
    }
    if maximum_x == 0 || maximum_y == 0 { return false; }
    *(bounds + 0) = cast(byte, minimum_x); *(bounds + 1) = cast(byte, minimum_y);
    *(bounds + 2) = cast(byte, maximum_x); *(bounds + 3) = cast(byte, maximum_y);
    canvas.length = 9216; return true;
}
