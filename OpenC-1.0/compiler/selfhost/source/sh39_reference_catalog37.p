import system.memory;
import system.text;

unsafe text sh39_catalog37_token(ref Sh39MetadataUnit unit, usize index) {
    if index >= unit.tokens.length { return ""; }
    return project_slice(d_buffer_text(unit.source), read_record_field(unit.token_data, index, 1), read_record_field(unit.token_data, index, 2));
}

unsafe bool sh39_catalog37_number(ref Sh39MetadataUnit unit, usize index, ref usize result) {
    text value = sh39_catalog37_token(unit, index); usize cursor = 0; result = 0;
    if value == "" { return false; }
    while cursor < text.byte_length(value) {
        u8 digit = byte_at_or_zero(value, cursor);
        if !is_digit(digit) || result > (~cast(usize, 0) - 9) / 10 { return false; }
        result = result * 10 + cast(usize, digit - 48); cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_catalog37_validate(text source, text expected_sha, ref DBuffer metadata) {
    DBuffer digest = d_buffer_create(64); sh39_sha_text(source, digest);
    bool ok = text.byte_length(source) <= 131072 && digest.ok && (expected_sha == "" || expected_sha == d_buffer_text(digest));
    Sh39MetadataUnit unit = sh39_unit_create(source); ok = ok && unit.ok;
    usize count_node = unit.syntax.length; usize api_node = unit.syntax.length; usize node = 0;
    while node < unit.syntax.length {
        if read_record_field(unit.syntax_data, node, 0) == 2 {
            text name = sh39_node_name(unit, node);
            if name == "sh38_system_count" { if count_node != unit.syntax.length { ok = false; } count_node = node; }
            if name == "sh38_system_api" { if api_node != unit.syntax.length { ok = false; } api_node = node; }
        }
        node = node + 1;
    }
    ok = ok && count_node < unit.syntax.length && api_node < unit.syntax.length;
    usize count = 0; usize count_returns = 0; usize token = 0;
    usize count_start = 0; usize count_end = 0; usize api_start = 0; usize api_end = 0;
    if ok {
        count_start = read_record_field(unit.syntax_data, count_node, 1); count_end = count_start + read_record_field(unit.syntax_data, count_node, 2);
        api_start = read_record_field(unit.syntax_data, api_node, 1); api_end = api_start + read_record_field(unit.syntax_data, api_node, 2);
    }
    while ok && token < unit.tokens.length {
        usize position = read_record_field(unit.token_data, token, 1);
        if position >= count_start && position < count_end && sh39_commands_token(unit, token, "return") {
            ok = sh39_catalog37_number(unit, token + 1, count) && sh39_commands_token(unit, token + 2, ";"); count_returns = count_returns + 1;
        }
        token = token + 1;
    }
    ok = ok && count_returns == 1 && count > 0 && count <= 46;
    Sh39ReferenceGateNames names = sh39_gate_names_create(); usize rows = 0; token = 0;
    DBuffer entries = d_buffer_create(65536);
    while ok && token < unit.tokens.length {
        usize position = read_record_field(unit.token_data, token, 1);
        if position >= api_start && position < api_end && sh39_commands_token(unit, token, "if") &&
            sh39_commands_token(unit, token + 1, "index") && sh39_commands_token(unit, token + 2, "==") {
            usize identifier = 0; usize arity = 0;
            ok = sh39_catalog37_number(unit, token + 3, identifier) && identifier == rows &&
                sh39_commands_token(unit, token + 4, "{") && sh39_commands_token(unit, token + 5, "return") &&
                sh39_commands_token(unit, token + 6, "Sh38SystemApi") && sh39_commands_token(unit, token + 7, "{") &&
                sh39_commands_token(unit, token + 8, "library") && sh39_commands_token(unit, token + 9, "=") &&
                sh39_commands_token(unit, token + 11, ",") && sh39_commands_token(unit, token + 12, "name") &&
                sh39_commands_token(unit, token + 13, "=") && sh39_commands_token(unit, token + 15, ",") &&
                sh39_commands_token(unit, token + 16, "arity") && sh39_commands_token(unit, token + 17, "=") &&
                sh39_catalog37_number(unit, token + 18, arity) && arity <= 8 && sh39_commands_token(unit, token + 19, "}") &&
                sh39_commands_token(unit, token + 20, ";") && sh39_commands_token(unit, token + 21, "}");
            DBuffer library = d_buffer_create(1024); DBuffer name = d_buffer_create(1024);
            ok = ok && sh39_jdecode(sh39_catalog37_token(unit, token + 10), library) && sh39_jdecode(sh39_catalog37_token(unit, token + 14), name) &&
                library.length > 0 && name.length > 0 && sh39_gate_name_find(names, d_buffer_text(name)) == names.records.length && sh39_gate_name_add(names, d_buffer_text(name));
            if rows != 0 { d_put(entries, ","); }
            d_put(entries, "{\"id\":"); d_put_usize(entries, identifier); d_put(entries, ",\"library\":"); sh39_json_text(entries, d_buffer_text(library));
            d_put(entries, ",\"name\":"); sh39_json_text(entries, d_buffer_text(name)); d_put(entries, ",\"arity\":"); d_put_usize(entries, arity); d_put(entries, "}");
            d_buffer_destroy(library); d_buffer_destroy(name); rows = rows + 1;
        }
        token = token + 1;
    }
    ok = ok && rows == count && unit.ok && entries.ok;
    if ok {
        d_put(metadata, "{\"source_sha256\":"); sh39_json_text(metadata, d_buffer_text(digest));
        d_put(metadata, ",\"count\":"); d_put_usize(metadata, count); d_put(metadata, ",\"cache_api_base\":144,\"cache_end\":"); d_put_usize(metadata, 144 + count * 8);
        d_put(metadata, ",\"runtime_data_bytes\":512,\"maximum_scalar_arity\":8,\"entries\":["); d_put(metadata, d_buffer_text(entries)); d_put(metadata, "]}");
    }
    d_buffer_destroy(entries); sh39_gate_names_destroy(names); sh39_unit_destroy(unit); d_buffer_destroy(digest); return ok && metadata.ok;
}

unsafe void sh39_catalog37_fixture(usize count, usize rows, usize variant, ref DBuffer source) {
    d_put(source, "struct Sh38SystemApi { text library; text name; usize arity; }\nusize sh38_system_count() { return "); d_put_usize(source, count);
    d_put(source, "; }\nSh38SystemApi sh38_system_api(usize index) {\n"); usize index = 0;
    while index < rows {
        d_put(source, "if index == "); usize identifier = index; if variant == 1 && index == 1 { identifier = 0; } d_put_usize(source, identifier);
        d_put(source, " { return Sh38SystemApi{library = \"kernel32.dll\", name = \"Api"); usize name = index; if variant == 2 { name = 0; } d_put_usize(source, name);
        d_put(source, "\", arity = ");
        if variant == 3 { d_put(source, "-1"); } else if variant == 4 { d_put(source, "9"); }
        else if variant == 5 { d_put(source, "16"); } else if variant == 6 { d_put(source, "255"); }
        else if index == 1 { d_put(source, "8"); } else { d_put(source, "0"); }
        d_put(source, "}; }\n"); index = index + 1;
    }
    d_put(source, "return Sh38SystemApi{library = \"\", name = \"\", arity = 0};\n}\n");
}
