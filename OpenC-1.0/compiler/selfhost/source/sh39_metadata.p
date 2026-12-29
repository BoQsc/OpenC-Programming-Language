import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39MetadataUnit {
    DBuffer source;
    DBuffer source_sha256;
    ptr byte token_data;
    PackedBuffer tokens;
    ptr byte syntax_data;
    PackedBuffer syntax;
    usize exports;
    usize private_external;
    usize members;
    bool ok;
}

bool sh39_relative_path(text value) {
    usize length = text.byte_length(value);
    if length == 0 { return false; }
    usize start = 0;
    usize cursor = 0;
    while cursor <= length {
        u8 octet = byte_at_or_zero(value, cursor);
        if cursor == length || octet == 47 {
            usize count = cursor - start;
            if count == 0 || span_equals_ascii(value, start, count, ".") ||
                span_equals_ascii(value, start, count, "..") { return false; }
            start = cursor + 1;
        } else if octet < 32 || octet == 92 || octet == 58 ||
            octet == 34 || octet == 42 || octet == 63 || octet == 124 ||
            octet == 60 || octet == 62 { return false; }
        cursor = cursor + 1;
    }
    return true;
}

unsafe void sh39_json_text(ref DBuffer output, text value) {
    d_put_byte(output, 34);
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, cursor);
        if octet == 34 { d_put(output, "\\\""); }
        else if octet == 92 { d_put(output, "\\\\"); }
        else if octet == 10 { d_put(output, "\\n"); }
        else if octet == 13 { d_put(output, "\\r"); }
        else if octet == 9 { d_put(output, "\\t"); }
        else if octet == 8 { d_put(output, "\\b"); }
        else if octet == 12 { d_put(output, "\\f"); }
        else if octet < 32 {
            d_put(output, "\\u00");
            d_put(output, project_hex_digit(cast(usize, octet) / 16));
            d_put(output, project_hex_digit(cast(usize, octet) % 16));
        } else { d_put_byte(output, octet); }
        cursor = cursor + 1;
    }
    d_put_byte(output, 34);
}

unsafe void sh39_normalize(text raw, ref DBuffer output) {
    usize cursor = 0;
    usize length = text.byte_length(raw);
    if length >= 3 && byte_at_or_zero(raw, 0) == 239 &&
        byte_at_or_zero(raw, 1) == 187 && byte_at_or_zero(raw, 2) == 191 {
        cursor = 3;
    }
    while cursor < length {
        u8 octet = byte_at_or_zero(raw, cursor);
        if octet == 0 { output.ok = false; return; }
        if octet == 13 && byte_at_or_zero(raw, cursor + 1) == 10 {
            cursor = cursor + 1;
            octet = 10;
        }
        d_put_byte(output, octet);
        cursor = cursor + 1;
    }
}

unsafe void sh39_sha_text(text value, ref DBuffer output) {
    usize length = text.byte_length(value);
    ptr byte bytes = memory.alloc(length + 1);
    scope memory.free(bytes);
    text.copy_utf8_unchecked(bytes, value);
    winmd_sha256_hex(bytes, length, output);
}

bool sh39_declaration_kind(usize kind) {
    return kind == 2 || kind == 3 || kind == 4 || kind == 5 || kind == 7;
}

text sh39_kind_name(usize kind) {
    if kind == 2 { return "function"; }
    if kind == 3 { return "struct"; }
    if kind == 4 { return "resource"; }
    if kind == 5 { return "enum"; }
    if kind == 7 { return "const"; }
    if kind == 9 { return "field"; }
    if kind == 10 { return "parameter"; }
    return "variant";
}

unsafe bool sh39_unit_prefix(ref Sh39MetadataUnit unit, usize node, text word) {
    usize start = read_record_field(unit.syntax_data, node, 1);
    usize end = read_record_field(unit.syntax_data, node, 3);
    usize token = 0;
    while token < unit.tokens.length {
        usize position = read_record_field(unit.token_data, token, 1);
        if position >= end { return false; }
        if position >= start && span_equals_ascii(d_buffer_text(unit.source), position,
            read_record_field(unit.token_data, token, 2), word) { return true; }
        token = token + 1;
    }
    return false;
}

unsafe bool sh39_unit_exported(ref Sh39MetadataUnit unit, usize node) {
    return sh39_declaration_kind(read_record_field(unit.syntax_data, node, 0)) &&
        sh39_unit_prefix(unit, node, "export");
}

unsafe text sh39_node_name(ref Sh39MetadataUnit unit, usize node) {
    return text.from_utf8(unit.source.data + read_record_field(unit.syntax_data, node, 3),
        read_record_field(unit.syntax_data, node, 4));
}

unsafe bool sh39_node_inside(ref Sh39MetadataUnit unit, usize parent, usize child) {
    usize start = read_record_field(unit.syntax_data, parent, 1);
    usize length = read_record_field(unit.syntax_data, parent, 2);
    usize position = read_record_field(unit.syntax_data, child, 1);
    usize count = read_record_field(unit.syntax_data, child, 2);
    return parent != child && position >= start && position - start <= length &&
        count <= length - (position - start);
}

unsafe usize sh39_unit_children(ref Sh39MetadataUnit unit, usize parent) {
    usize kind = read_record_field(unit.syntax_data, parent, 0);
    usize child_kind = 9;
    if kind == 5 { child_kind = 6; }
    if kind == 2 { child_kind = 10; }
    usize count = 0;
    usize child = 0;
    while child < unit.syntax.length {
        if read_record_field(unit.syntax_data, child, 0) == child_kind &&
            sh39_node_inside(unit, parent, child) { count = count + 1; }
        child = child + 1;
    }
    return count;
}

unsafe void sh39_unit_signature(ref Sh39MetadataUnit unit, usize node, ref DBuffer output) {
    usize start = read_record_field(unit.syntax_data, node, 1);
    usize end = start + read_record_field(unit.syntax_data, node, 2);
    if read_record_field(unit.syntax_data, node, 0) == 2 {
        usize child = 0;
        while child < unit.syntax.length {
            if read_record_field(unit.syntax_data, child, 0) == 11 &&
                sh39_node_inside(unit, node, child) {
                usize position = read_record_field(unit.syntax_data, child, 1);
                if position < end { end = position; }
            }
            child = child + 1;
        }
        while end > start && is_space(byte_at_or_zero(d_buffer_text(unit.source), end - 1)) {
            end = end - 1;
        }
        if end > start && byte_at_or_zero(d_buffer_text(unit.source), end - 1) == 59 { end = end - 1; }
        while end > start && is_space(byte_at_or_zero(d_buffer_text(unit.source), end - 1)) {
            end = end - 1;
        }
        d_put_raw(output, unit.source.data + start, end - start);
        d_put_byte(output, 59);
    } else { d_put_raw(output, unit.source.data + start, end - start); }
}

unsafe Sh39MetadataUnit sh39_unit_create(text raw) {
    usize length = text.byte_length(raw);
    Sh39MetadataUnit unit = Sh39MetadataUnit{
        source = d_buffer_create(1), source_sha256 = d_buffer_create(64),
        token_data = null, tokens = PackedBuffer{length = 0, capacity = 0},
        syntax_data = null, syntax = PackedBuffer{length = 0, capacity = 0},
        exports = 0, private_external = 0, members = 0, ok = false
    };
    if length > 4194304 { return unit; }
    d_buffer_destroy(unit.source); unit.source = d_buffer_create(length + 1);
    sh39_sha_text(raw, unit.source_sha256);
    sh39_normalize(raw, unit.source);
    if !unit.source.ok { return unit; }
    if !sh28_utf8_valid(d_buffer_text(unit.source)) { return unit; }
    PackedBuffer diagnostics = PackedBuffer{length = 0, capacity = 2};
    ptr byte diagnostic_data = memory.alloc(diagnostics.capacity * record_stride());
    LexerState leading = LexerState{cursor = 0};
    skip_ignored(d_buffer_text(unit.source), unit.source.length, diagnostic_data, diagnostics, leading);
    bool prefix_ok = diagnostics.length == 0;
    memory.free(diagnostic_data);
    if !prefix_ok { return unit; }
    unit.tokens.capacity = unit.source.length - leading.cursor + 2;
    unit.token_data = memory.alloc(unit.tokens.capacity * record_stride());
    diagnostics.length = 0; diagnostics.capacity = unit.tokens.capacity;
    lex_source(d_buffer_text(unit.source), unit.token_data, unit.tokens, unit.token_data, diagnostics);
    bool lexical_ok = diagnostics.length == 0;
    if !lexical_ok || unit.tokens.length > 131072 { return unit; }
    usize compact_capacity = unit.tokens.length + 1;
    if compact_capacity < unit.tokens.capacity {
        ptr byte compact = memory.alloc(compact_capacity * record_stride()); usize offset = 0;
        while offset < unit.tokens.length * record_stride() {
            memory.store_usize(compact + offset, memory.load_usize(unit.token_data + offset)); offset = offset + size_of(usize);
        }
        memory.free(unit.token_data); unit.token_data = compact; unit.tokens.capacity = compact_capacity;
    }
    diagnostics.capacity = unit.tokens.length * 4 + 8;
    diagnostic_data = memory.alloc(diagnostics.capacity * record_stride());
    unit.syntax.capacity = unit.tokens.length * 6 + 8;
    unit.syntax_data = memory.alloc(unit.syntax.capacity * record_stride());
    parse_source_syntax(d_buffer_text(unit.source), unit.token_data, unit.tokens,
        unit.syntax_data, unit.syntax, diagnostic_data, diagnostics);
    bool syntax_ok = diagnostics.length == 0;
    if !syntax_ok {
        DBuffer message = d_buffer_create(256);
        d_put(message, "reference: frontend diagnostic ");
        d_put(message, diagnostic_rule(read_record_field(diagnostic_data, 0, 0)));
        d_put(message, " at normalized byte ");
        d_put_usize(message, read_record_field(diagnostic_data, 0, 1));
        d_put(message, "\n"); io.error(d_buffer_text(message)); d_buffer_destroy(message);
    }
    memory.free(diagnostic_data);
    if !syntax_ok { return unit; }
    usize lexical_exports = 0;
    usize token = 0;
    while token < unit.tokens.length {
        if span_equals_ascii(d_buffer_text(unit.source), read_record_field(unit.token_data, token, 1),
            read_record_field(unit.token_data, token, 2), "export") { lexical_exports = lexical_exports + 1; }
        token = token + 1;
    }
    usize node = 0;
    while node < unit.syntax.length {
        usize kind = read_record_field(unit.syntax_data, node, 0);
        if kind == 8 { return unit; }
        if sh39_unit_exported(unit, node) {
            unit.exports = unit.exports + 1;
            if kind == 3 || kind == 4 || kind == 5 { unit.members = unit.members + sh39_unit_children(unit, node); }
        } else if kind == 2 && sh39_unit_prefix(unit, node, "external") {
            unit.private_external = unit.private_external + 1;
        }
        node = node + 1;
    }
    unit.ok = unit.exports == lexical_exports;
    return unit;
}

unsafe void sh39_unit_destroy(ref Sh39MetadataUnit unit) {
    if unit.token_data != null { memory.free(unit.token_data); }
    if unit.syntax_data != null { memory.free(unit.syntax_data); }
    d_buffer_destroy(unit.source);
    d_buffer_destroy(unit.source_sha256);
    unit.ok = false;
}

unsafe usize sh39_variant_length(ref Sh39MetadataUnit unit, usize parent, usize child) {
    usize start = read_record_field(unit.syntax_data, child, 1);
    usize end = read_record_field(unit.syntax_data, parent, 1) + read_record_field(unit.syntax_data, parent, 2);
    usize token = 0; usize depth = 0;
    while token < unit.tokens.length {
        usize position = read_record_field(unit.token_data, token, 1);
        usize length = read_record_field(unit.token_data, token, 2);
        if position >= start && position < end {
            text spelling = text.from_utf8(unit.source.data + position, length);
            if depth == 0 && (spelling == "," || spelling == "}") { end = position; break; }
            if spelling == "(" || spelling == "[" || spelling == "{" { depth = depth + 1; }
            if spelling == ")" || spelling == "]" || spelling == "}" {
                if depth == 0 { break; }
                depth = depth - 1;
            }
        }
        token = token + 1;
    }
    while end > start && is_space(byte_at_or_zero(d_buffer_text(unit.source), end - 1)) { end = end - 1; }
    return end - start;
}

unsafe void sh39_put_children(ref Sh39MetadataUnit unit, usize parent, ref DBuffer output) {
    usize kind = read_record_field(unit.syntax_data, parent, 0);
    usize child_kind = 9;
    if kind == 5 { child_kind = 6; }
    if kind == 2 { child_kind = 10; }
    usize child = 0;
    usize emitted = 0;
    d_put(output, "[");
    while child < unit.syntax.length {
        if read_record_field(unit.syntax_data, child, 0) == child_kind && sh39_node_inside(unit, parent, child) {
            if emitted != 0 { d_put(output, ", "); }
            usize start = read_record_field(unit.syntax_data, child, 1);
            usize count = read_record_field(unit.syntax_data, child, 2);
            if child_kind == 6 { count = sh39_variant_length(unit, parent, child); }
            usize name_start = read_record_field(unit.syntax_data, child, 3);
            d_put(output, "{\"name\": "); sh39_json_text(output, sh39_node_name(unit, child));
            d_put(output, ", \"kind\": "); sh39_json_text(output, sh39_kind_name(child_kind));
            d_put(output, ", \"signature\": ");
            sh39_json_text(output, text.from_utf8(unit.source.data + start, count));
            DBuffer digest = d_buffer_create(64);
            winmd_sha256_hex(unit.source.data + start, count, digest);
            d_put(output, ", \"signature_sha256\": "); sh39_json_text(output, d_buffer_text(digest));
            d_buffer_destroy(digest);
            if child_kind == 9 || child_kind == 10 {
                usize type_end = name_start;
                while type_end > start && is_space(byte_at_or_zero(d_buffer_text(unit.source), type_end - 1)) { type_end = type_end - 1; }
                d_put(output, ", \"type_spelling\": ");
                sh39_json_text(output, text.from_utf8(unit.source.data + start, type_end - start));
            }
            SourcePosition position = position_at(d_buffer_text(unit.source), start);
            d_put(output, ", \"source_line\": "); d_put_usize(output, position.line);
            d_put(output, ", \"byte_offset\": "); d_put_usize(output, start);
            d_put(output, "}");
            emitted = emitted + 1;
        }
        child = child + 1;
    }
    d_put(output, "]");
}

unsafe void sh39_put_declaration(ref Sh39MetadataUnit unit, usize node, text module, ref DBuffer output) {
    DBuffer signature = d_buffer_create(unit.source.length + 1);
    sh39_unit_signature(unit, node, signature);
    DBuffer digest = d_buffer_create(64);
    sh39_sha_text(d_buffer_text(signature), digest);
    DBuffer identifier = d_buffer_create(text.byte_length(module) + 256);
    d_put(identifier, module); d_put(identifier, "."); d_put(identifier, sh39_node_name(unit, node));
    d_put(identifier, "-"); d_put_raw(identifier, digest.data, 12);
    d_put(output, "{\"declaration_id\": "); sh39_json_text(output, d_buffer_text(identifier));
    d_put(output, ", \"name\": "); sh39_json_text(output, sh39_node_name(unit, node));
    usize kind = read_record_field(unit.syntax_data, node, 0);
    d_put(output, ", \"kind\": "); sh39_json_text(output, sh39_kind_name(kind));
    d_put(output, ", \"external\": ");
    if sh39_unit_prefix(unit, node, "external") { d_put(output, "true"); } else { d_put(output, "false"); }
    usize start = read_record_field(unit.syntax_data, node, 1);
    SourcePosition position = position_at(d_buffer_text(unit.source), start);
    d_put(output, ", \"source_line\": "); d_put_usize(output, position.line);
    d_put(output, ", \"byte_offset\": "); d_put_usize(output, start);
    d_put(output, ", \"signature\": "); sh39_json_text(output, d_buffer_text(signature));
    d_put(output, ", \"signature_sha256\": "); sh39_json_text(output, d_buffer_text(digest));
    if kind == 2 {
        d_put(output, ", \"unsafe\": ");
        if sh39_unit_prefix(unit, node, "unsafe") { d_put(output, "true"); } else { d_put(output, "false"); }
        d_put(output, ", \"returns_owned\": ");
        if sh39_unit_prefix(unit, node, "own") { d_put(output, "true"); } else { d_put(output, "false"); }
        d_put(output, ", \"parameters\": "); sh39_put_children(unit, node, output);
        usize name_start = read_record_field(unit.syntax_data, node, 3);
        usize child = 0;
        d_put(output, ", \"return_type\": ");
        bool found = false;
        while child < unit.syntax.length {
            usize child_start = read_record_field(unit.syntax_data, child, 1);
            usize child_kind = read_record_field(unit.syntax_data, child, 0);
            if child_start >= start && child_start < name_start && child_kind == 26 {
                sh39_json_text(output, text.from_utf8(unit.source.data + child_start, read_record_field(unit.syntax_data, child, 2)));
                found = true; break;
            }
            child = child + 1;
        }
        if !found { sh39_json_text(output, "void"); }
    } else if kind == 3 || kind == 4 || kind == 5 {
        d_put(output, ", \"members\": "); sh39_put_children(unit, node, output);
    }
    d_put(output, ", \"execution_verified\": false}");
    d_buffer_destroy(identifier); d_buffer_destroy(digest); d_buffer_destroy(signature);
}
