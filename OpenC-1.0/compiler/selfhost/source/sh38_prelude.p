import system.text;

bool sh38_prelude_name(text name) {
    return name == "print" || name == "println" || name == "input" ||
        name == "read" || name == "open" || name == "write" || name == "append" ||
        name == "fail" || name == "argument" || name == "argument_count" ||
        name == "directory" || name == "environment" || name == "download";
}

unsafe bool sh38_prelude_referenced(text source, ptr byte token_data, ref PackedBuffer tokens) {
    usize token = 0;
    while token + 1 < tokens.length {
        if read_record_field(token_data, token, 0) == 1 {
            usize start = read_record_field(token_data, token, 1);
            usize length = read_record_field(token_data, token, 2);
            usize following = read_record_field(token_data, token + 1, 1);
            bool qualified = token != 0 && span_equals_ascii(source,
                read_record_field(token_data, token - 1, 1),
                read_record_field(token_data, token - 1, 2), ".");
            if !qualified && sh38_prelude_name(project_slice(source, start, length)) &&
                byte_at_or_zero(source, following) == 40 { return true; }
            if span_equals_ascii(source, start, length, "script") &&
                byte_at_or_zero(source, following) == 46 { return true; }
        }
        token = token + 1;
    }
    return false;
}
