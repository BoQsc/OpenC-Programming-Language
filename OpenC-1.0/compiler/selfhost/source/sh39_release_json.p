import system.memory;
import system.text;

unsafe bool sh39_release_issue(bool valid, text message, ref DBuffer errors) {
    if !valid { d_put(errors, message); d_put_byte(errors, 10); } return valid;
}

unsafe bool sh39_release_hex(text value, usize length) {
    if text.byte_length(value) != length { return false; } usize cursor = 0;
    while cursor < length { u8 digit = byte_at_or_zero(value, cursor); if !((digit >= 48 && digit <= 57) || (digit >= 97 && digit <= 102)) { return false; } cursor = cursor + 1; }
    return true;
}

unsafe status sh39_release_uint(text value, out usize result) {
    usize length = text.byte_length(value); if length == 0 || length > 20 || (length > 1 && byte_at_or_zero(value, 0) == 48) { return status{code = 2}; }
    usize number = 0; usize cursor = 0;
    while cursor < length {
        u8 digit = byte_at_or_zero(value, cursor); if digit < 48 || digit > 57 { return status{code = 2}; }
        usize part = cast(usize, digit - 48); if number > (~cast(usize, 0) - part) / 10 { return status{code = 2}; }
        number = number * 10 + part; cursor = cursor + 1;
    } result = number; return status{code = 0};
}

unsafe usize sh39_release_array_count(text value) {
    if byte_at_or_zero(value, 0) != 91 || !sh39_json_valid(value) { return ~cast(usize, 0); }
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed { text item = sh39_library_next(value, state); if item == "" { break; } count = count + 1; if count > 32768 { return ~cast(usize, 0); } }
    if state.failed { return ~cast(usize, 0); } return count;
}

unsafe bool sh39_release_object(text document, text allowed, usize expected) {
    if !sh39_json_valid(document) { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(document, state, 123) { return false; }
    DBuffer seen = d_buffer_create(65536); ptr byte owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(owner); d_put_byte(seen, 10);
    usize count = 0; bool valid = true;
    while !state.failed {
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { break; }
        TextSpan span = project_json_string(document, state); text key = sh39_library_slice(document, span.start, span.length);
        DBuffer needle = d_buffer_create(span.length + 3); d_put_byte(needle, 10); d_put(needle, key); d_put_byte(needle, 10);
        valid = key != "" && !native_contains(key, "\\") && !native_contains(key, "\n") && needle.ok &&
            !native_contains(d_buffer_text(seen), d_buffer_text(needle)) && (allowed == "" || native_contains(allowed, d_buffer_text(needle))) && valid;
        d_put(seen, key); d_put_byte(seen, 10); d_buffer_destroy(needle); count = count + 1;
        if count > 4096 || !project_json_take(document, state, 58) || !sh39_json_value(document, state, 1) { valid = false; break; }
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { break; } if !project_json_take(document, state, 44) { break; }
    }
    return project_json_take(document, state, 125) && !state.failed && seen.ok && valid && (expected == 0 || count == expected);
}

unsafe i32 sh39_release_decimal_compare(text digits, i32 position, text reference, i32 reference_position) {
    if position < reference_position { return -1; } if position > reference_position { return 1; }
    usize index = 0; usize length = text.byte_length(digits); if text.byte_length(reference) > length { length = text.byte_length(reference); }
    while index < length {
        u8 left = 48; u8 right = 48; if index < text.byte_length(digits) { left = byte_at_or_zero(digits, index); } if index < text.byte_length(reference) { right = byte_at_or_zero(reference, index); }
        if left < right { return -1; } if left > right { return 1; } index = index + 1;
    } return 0;
}

unsafe bool sh39_release_ratio(text raw) {
    usize length = text.byte_length(raw); if length == 0 || length > 4096 || !sh39_json_valid(raw) || byte_at_or_zero(raw, 0) == 45 { return false; }
    DBuffer digits = d_buffer_create(length + 1); ptr byte owner = reinterpret(ptr byte, &digits); scope d_buffer_destroy_owner(owner);
    usize cursor = 0; i32 integral = 0; i32 leading = 0; bool fraction = false; bool nonzero = false;
    while cursor < length {
        u8 digit = byte_at_or_zero(raw, cursor); if digit == 101 || digit == 69 { break; } cursor = cursor + 1;
        if digit == 46 { if fraction { return false; } fraction = true; continue; }
        if digit < 48 || digit > 57 { return false; } if !fraction { integral = integral + 1; }
        if !nonzero && digit == 48 { leading = leading + 1; } else { nonzero = true; d_put_byte(digits, digit); }
    }
    if !nonzero { return false; } i32 exponent = 0; bool negative = false;
    if cursor < length {
        cursor = cursor + 1; if byte_at_or_zero(raw, cursor) == 45 { negative = true; cursor = cursor + 1; } else if byte_at_or_zero(raw, cursor) == 43 { cursor = cursor + 1; }
        while cursor < length { u8 digit = byte_at_or_zero(raw, cursor); if digit < 48 || digit > 57 { return false; } if exponent < 8192 { exponent = exponent * 10 + cast(i32, digit - 48); if exponent > 8192 { exponent = 8192; } } cursor = cursor + 1; }
    }
    if negative { exponent = -exponent; } i32 position = integral - leading + exponent;
    text lower = "24703282292062327208828439643411068618252990130716238221279284125033775363510437593264991818081799618989828234772285886546332835517796989819938739800539093906315035659515570226392290858392449105184435931802849936536152500319370457678249219365623669863658480757001585769269903706311928279558551332927834338409351978015531246597263579574622766465272827220056374006485499977096599470454020828166226237857393450736339007967761930577506740176324673600968951340535537458516661134223766678604162159680461914467291840300530057530849048765391711386591646239524912623653881879636239373280423891018672348497668235089863388587925628302755995657524455507255189313690836254779186948667994968324049705821028513185451396213837722826145437693412532098591327667236328125";
    text upper = "125000000000000011102230246251565404236316680908203125";
    return digits.ok && sh39_release_decimal_compare(d_buffer_text(digits), position, lower, -323) > 0 &&
        sh39_release_decimal_compare(d_buffer_text(digits), position, upper, 1) <= 0;
}
