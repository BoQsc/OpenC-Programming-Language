import system.file;
import system.io;
import system.memory;
import system.text;

struct Sh39ReferenceJson {
    DBuffer source;
    DBuffer strings;
    ptr byte data;
    ptr byte canonical_index;
    PackedBuffer nodes;
    bool ok;
}

unsafe usize sh39_jadd(ref Sh39ReferenceJson document, usize kind, usize start, usize parent) {
    if document.nodes.length >= document.nodes.capacity {
        usize limit = document.source.length + 2;
        if document.nodes.capacity >= limit { document.ok = false; return 0; }
        usize capacity = document.nodes.capacity * 2;
        if capacity > limit { capacity = limit; }
        ptr byte expanded = memory.alloc(capacity * record_stride()); usize offset = 0;
        while offset < document.nodes.length * record_stride() {
            memory.store_usize(expanded + offset, memory.load_usize(document.data + offset)); offset = offset + size_of(usize);
        }
        memory.free(document.data); document.data = expanded; document.nodes.capacity = capacity;
    }
    usize node = document.nodes.length;
    write_record_field(document.data, node, 0, kind);
    write_record_field(document.data, node, 1, start);
    write_record_field(document.data, node, 2, 0);
    write_record_field(document.data, node, 3, parent);
    write_record_field(document.data, node, 4, 0);
    document.nodes.length = node + 1;
    return node;
}

unsafe usize sh39_jparse(ref Sh39ReferenceJson document, ref JsonState state, usize parent, usize depth) {
    if depth > 64 { document.ok = false; return 0; }
    text source = d_buffer_text(document.source);
    project_json_skip_space(source, state);
    usize start = state.cursor;
    u8 first = byte_at_or_zero(source, start);
    usize kind = 4;
    if first == 123 { kind = 1; }
    if first == 91 { kind = 2; }
    if first == 34 { kind = 3; }
    usize node = sh39_jadd(document, kind, start, parent);
    if kind == 3 { project_json_string(source, state); }
    else if kind == 1 || kind == 2 {
        state.cursor = state.cursor + 1;
        u8 close = 93;
        if kind == 1 { close = 125; }
        project_json_skip_space(source, state);
        while !state.failed && document.ok && byte_at_or_zero(source, state.cursor) != close {
            usize owner = node + 1;
            if kind == 1 {
                project_json_skip_space(source, state);
                usize key = sh39_jadd(document, 5, state.cursor, owner);
                project_json_string(source, state);
                write_record_field(document.data, key, 2, state.cursor - read_record_field(document.data, key, 1));
                owner = key + 1;
                if !project_json_take(source, state, 58) { break; }
            }
            sh39_jparse(document, state, owner, depth + 1);
            project_json_skip_space(source, state);
            if byte_at_or_zero(source, state.cursor) == close { break; }
            if !project_json_take(source, state, 44) { break; }
            project_json_skip_space(source, state);
            if byte_at_or_zero(source, state.cursor) == close { state.failed = true; break; }
        }
        project_json_take(source, state, close);
    } else {
        while state.cursor < document.source.length {
            u8 value = byte_at_or_zero(source, state.cursor);
            if is_space(value) || value == 44 || value == 125 || value == 93 { break; }
            state.cursor = state.cursor + 1;
        }
        usize length = state.cursor - start;
        bool valid = span_equals_ascii(source, start, length, "true") ||
            span_equals_ascii(source, start, length, "false") || span_equals_ascii(source, start, length, "null");
        if !valid {
            usize cursor = start;
            if byte_at_or_zero(source, cursor) == 45 { cursor = cursor + 1; }
            usize digits = cursor;
            if byte_at_or_zero(source, cursor) == 48 { cursor = cursor + 1; }
            else { while is_digit(byte_at_or_zero(source, cursor)) { cursor = cursor + 1; } }
            valid = cursor > digits;
            if byte_at_or_zero(source, cursor) == 46 {
                cursor = cursor + 1; digits = cursor;
                while is_digit(byte_at_or_zero(source, cursor)) { cursor = cursor + 1; }
                valid = valid && cursor > digits;
            }
            if byte_at_or_zero(source, cursor) == 101 || byte_at_or_zero(source, cursor) == 69 {
                cursor = cursor + 1;
                if byte_at_or_zero(source, cursor) == 45 || byte_at_or_zero(source, cursor) == 43 { cursor = cursor + 1; }
                digits = cursor;
                while is_digit(byte_at_or_zero(source, cursor)) { cursor = cursor + 1; }
                valid = valid && cursor > digits;
            }
            valid = valid && cursor == state.cursor;
        }
        if !valid { state.failed = true; }
    }
    write_record_field(document.data, node, 2, state.cursor - start);
    if state.failed { document.ok = false; }
    return node;
}

unsafe Sh39ReferenceJson sh39_jcreate(text source) {
    usize length = text.byte_length(source);
    bool bounded = length <= 4194304; usize bytes = length;
    if !bounded { bytes = 0; }
    usize capacity = bytes + 2; if capacity > 256 { capacity = 256; }
    Sh39ReferenceJson document = Sh39ReferenceJson{source = d_buffer_create(bytes + 1),
        strings = d_buffer_create(bytes * 4 + 4096), data = memory.alloc(capacity * record_stride()), canonical_index = null,
        nodes = PackedBuffer{length = 0, capacity = capacity}, ok = bounded};
    if !bounded { return document; }
    d_put(document.source, source);
    JsonState state = JsonState{cursor = 0, failed = false};
    if document.ok { sh39_jparse(document, state, 0, 0); }
    project_json_skip_space(source, state);
    document.ok = document.ok && !state.failed && state.cursor == length;
    return document;
}

unsafe void sh39_jdestroy(ref Sh39ReferenceJson document) {
    d_buffer_destroy(document.source); d_buffer_destroy(document.strings);
    if document.canonical_index != null { memory.free(document.canonical_index); }
    memory.free(document.data); document.ok = false;
}

unsafe text sh39_jraw(ref Sh39ReferenceJson document, usize node) {
    if node >= document.nodes.length { return ""; }
    return text.from_utf8(document.source.data + read_record_field(document.data, node, 1), read_record_field(document.data, node, 2));
}

unsafe bool sh39_jkind(ref Sh39ReferenceJson document, usize node, usize kind) {
    return node < document.nodes.length && read_record_field(document.data, node, 0) == kind;
}

unsafe bool sh39_jdecode(text raw, ref DBuffer output) {
    output.length = 0;
    usize length = text.byte_length(raw);
    if length < 2 || byte_at_or_zero(raw, 0) != 34 || byte_at_or_zero(raw, length - 1) != 34 { return false; }
    usize cursor = 1; usize end = length - 1;
    while cursor < end {
        u8 value = byte_at_or_zero(raw, cursor);
        if value == 92 {
            cursor = cursor + 1; if cursor >= end { return false; }
            u8 escaped = byte_at_or_zero(raw, cursor);
            if escaped == 117 {
                if cursor + 4 >= end { return false; }
                usize scalar = 0; usize digit = 1;
                while digit <= 4 {
                    usize decoded = lsp_hex_value(byte_at_or_zero(raw, cursor + digit));
                    if decoded > 15 { return false; } scalar = scalar * 16 + decoded; digit = digit + 1;
                }
                cursor = cursor + 4;
                if scalar >= 55296 && scalar <= 56319 {
                    if cursor + 6 >= end || byte_at_or_zero(raw, cursor + 1) != 92 || byte_at_or_zero(raw, cursor + 2) != 117 { return false; }
                    usize low = 0; digit = 3;
                    while digit <= 6 {
                        usize decoded = lsp_hex_value(byte_at_or_zero(raw, cursor + digit)); if decoded > 15 { return false; }
                        low = low * 16 + decoded; digit = digit + 1;
                    }
                    if low < 56320 || low > 57343 { return false; }
                    scalar = 65536 + (scalar - 55296) * 1024 + low - 56320; cursor = cursor + 6;
                } else if scalar >= 56320 && scalar <= 57343 { return false; }
                if !lsp_put_utf8(output, scalar) { return false; }
            } else {
                if escaped == 34 || escaped == 47 || escaped == 92 { value = escaped; }
                else if escaped == 98 { value = 8; } else if escaped == 102 { value = 12; }
                else if escaped == 110 { value = 10; } else if escaped == 114 { value = 13; }
                else if escaped == 116 { value = 9; } else { return false; }
                d_put_byte(output, value);
            }
        } else { if value < 32 || value == 34 { return false; } d_put_byte(output, value); }
        cursor = cursor + 1;
    }
    return output.ok;
}

unsafe text sh39_jstr(ref Sh39ReferenceJson document, usize node) {
    if node >= document.nodes.length { document.ok = false; return ""; }
    usize kind = read_record_field(document.data, node, 0);
    if kind != 3 && kind != 5 { document.ok = false; return ""; }
    usize cached = read_record_field(document.data, node, 4);
    if cached != 0 {
        return text.from_utf8(document.strings.data + lsp_json_span_start(cached), lsp_json_span_length(cached));
    }
    usize start = document.strings.length;
    text raw = sh39_jraw(document, node);
    DBuffer decoded = DBuffer{data = document.strings.data + start, length = 0,
        capacity = document.strings.capacity - start, ok = true};
    if !sh39_jdecode(raw, decoded) {
        document.ok = false; return "";
    }
    usize count = decoded.length;
    document.strings.length = start + count;
    write_record_field(document.data, node, 4, lsp_json_span(start, count));
    return text.from_utf8(document.strings.data + start, count);
}

unsafe usize sh39_jfield(ref Sh39ReferenceJson document, usize object, text name) {
    if object >= document.nodes.length { return document.nodes.length; }
    usize finish = read_record_field(document.data, object, 1) + read_record_field(document.data, object, 2);
    usize node = object + 1;
    usize found = document.nodes.length;
    while node < document.nodes.length && read_record_field(document.data, node, 1) < finish {
        if read_record_field(document.data, node, 3) == object + 1 && read_record_field(document.data, node, 0) == 5 {
            if sh39_jstr(document, node) == name {
                if found != document.nodes.length { document.ok = false; return document.nodes.length; }
                found = node + 1;
            }
        }
        node = node + 1;
    }
    return found;
}

unsafe text sh39_jget(ref Sh39ReferenceJson document, usize object, text name) {
    return sh39_jstr(document, sh39_jfield(document, object, name));
}

unsafe usize sh39_jcount(ref Sh39ReferenceJson document, usize parent) {
    if parent >= document.nodes.length { return 0; }
    usize finish = read_record_field(document.data, parent, 1) + read_record_field(document.data, parent, 2);
    usize node = parent + 1; usize count = 0;
    while node < document.nodes.length && read_record_field(document.data, node, 1) < finish {
        if read_record_field(document.data, node, 3) == parent + 1 { count = count + 1; }
        node = node + 1;
    }
    return count;
}

unsafe usize sh39_jat(ref Sh39ReferenceJson document, usize parent, usize index) {
    if parent >= document.nodes.length { document.ok = false; return document.nodes.length; }
    usize finish = read_record_field(document.data, parent, 1) + read_record_field(document.data, parent, 2);
    usize node = parent + 1; usize count = 0;
    while node < document.nodes.length && read_record_field(document.data, node, 1) < finish {
        if read_record_field(document.data, node, 3) == parent + 1 {
            if count == index { return node; }
            count = count + 1;
        }
        node = node + 1;
    }
    document.ok = false; return document.nodes.length;
}

unsafe usize sh39_jnumber(ref Sh39ReferenceJson document, usize object, text name) {
    text raw = sh39_jraw(document, sh39_jfield(document, object, name));
    usize result = 0; usize cursor = 0;
    if raw == "" { document.ok = false; }
    while cursor < text.byte_length(raw) {
        u8 digit = byte_at_or_zero(raw, cursor);
        if !is_digit(digit) || result > (~cast(usize, 0) - 9) / 10 { document.ok = false; return 0; }
        result = result * 10 + cast(usize, digit - 48); cursor = cursor + 1;
    }
    return result;
}

unsafe void sh39_jindent(ref DBuffer output, usize depth) {
    usize cursor = 0;
    while cursor < depth * 2 { d_put_byte(output, 32); cursor = cursor + 1; }
}

i32 sh39_jcompare(text left, text right) {
    usize cursor = 0;
    usize left_length = text.byte_length(left); usize right_length = text.byte_length(right);
    while cursor < left_length && cursor < right_length {
        u8 left_byte = byte_at_or_zero(left, cursor); u8 right_byte = byte_at_or_zero(right, cursor);
        if left_byte < right_byte { return -1; }
        if left_byte > right_byte { return 1; }
        cursor = cursor + 1;
    }
    if left_length < right_length { return -1; }
    if left_length > right_length { return 1; }
    return 0;
}

unsafe void sh39_jemit(ref Sh39ReferenceJson document, usize node, ref DBuffer output, bool pretty, bool sorted, usize depth) {
    if node >= document.nodes.length || depth > 64 { output.ok = false; return; }
    usize kind = read_record_field(document.data, node, 0);
    if kind == 3 || kind == 5 { sh39_json_text(output, sh39_jstr(document, node)); return; }
    if kind == 4 { d_put(output, sh39_jraw(document, node)); return; }
    usize count = sh39_jcount(document, node);
    ptr byte order = memory.alloc((count + 1) * size_of(usize));
    scope memory.free(order);
    usize index = 0;
    while index < count {
        write_usize(order, index * size_of(usize), sh39_jat(document, node, index)); index = index + 1;
    }
    if kind == 1 && sorted {
        index = 1;
        while index < count {
            usize current = index;
            while current > 0 {
                usize left = read_usize(order, (current - 1) * size_of(usize));
                usize right = read_usize(order, current * size_of(usize));
                text left_name = sh39_jstr(document, left); text right_name = sh39_jstr(document, right);
                if sh39_jcompare(left_name, right_name) <= 0 { break; }
                write_usize(order, (current - 1) * size_of(usize), right); write_usize(order, current * size_of(usize), left);
                current = current - 1;
            }
            index = index + 1;
        }
    }
    if kind == 1 { d_put_byte(output, 123); } else { d_put_byte(output, 91); }
    index = 0;
    while index < count {
        if index != 0 { d_put_byte(output, 44); if !pretty { d_put_byte(output, 32); } }
        if pretty { d_put_byte(output, 10); sh39_jindent(output, depth + 1); }
        usize child = read_usize(order, index * size_of(usize));
        if kind == 1 { sh39_json_text(output, sh39_jstr(document, child)); d_put(output, ": "); child = child + 1; }
        sh39_jemit(document, child, output, pretty, sorted, depth + 1);
        index = index + 1;
    }
    if count != 0 && pretty { d_put_byte(output, 10); sh39_jindent(output, depth); }
    if kind == 1 { d_put_byte(output, 125); } else { d_put_byte(output, 93); }
}

unsafe Sh39ReferenceJson sh39_ref_additions(text root) {
    ptr byte data; usize length;
    status read = coff_read_bounded(sh39_reference_path(root, "docs/sh39/library_contracts.json"), 4194304, out data, out length);
    if !read.ok {
        Sh39ReferenceJson absent = sh39_jcreate("{}");
        if sh39_links_attributes(sh39_reference_path(root, "docs/sh39/library_contracts.json")) != 4294967295 {
            absent.ok = false; io.error("reference: reviewed library contracts unreadable or exceed 4 MiB\n"); return absent;
        }
        DBuffer version_bytes = sh39_gate_read(sh39_reference_path(root, "VERSION"), 4096);
        if version_bytes.ok {
            text version = d_buffer_text(version_bytes);
            if native_contains(version, "SH39") {
                absent.ok = false; io.error("reference: SH39 source requires the separately reviewed docs/sh39/library_contracts.json input\n");
            }
        }
        d_buffer_destroy(version_bytes);
        return absent;
    }
    DBuffer input = DBuffer{data = data, length = length, capacity = length, ok = true}; DBuffer normalized = d_buffer_create(length + 1);
    bool ok = length <= 4194304 && sh39_ref_normalize(input, normalized);
    Sh39ReferenceJson result = sh39_jcreate(d_buffer_text(normalized));
    result.ok = result.ok && ok && sh39_jget(result, 0, "schema") == "openc.sh39.library_contracts.v1" && sh39_jget(result, 0, "evidence_state") == "AUTHORED_NOT_QUALIFIED";
    d_buffer_destroy(normalized); memory.free(data); return result;
}

unsafe bool sh39_ref_owned_addition(ref Sh39ReferenceJson additions, text module, text source_sha, text signature) {
    usize entries = sh39_jfield(additions, 0, "entries"); usize index = 0; bool found = false;
    DBuffer hash = d_buffer_create(64); sh39_sha_text(signature, hash);
    while index < sh39_jcount(additions, entries) {
        usize entry = sh39_jat(additions, entries, index);
        if sh39_jget(additions, entry, "module") == module && sh39_jget(additions, entry, "source_sha256") == source_sha &&
            sh39_jget(additions, entry, "signature") == signature && sh39_jget(additions, entry, "signature_sha256") == d_buffer_text(hash) &&
            sh39_jraw(additions, sh39_jfield(additions, entry, "execution_verified")) == "false" {
            if found { additions.ok = false; } found = true;
        }
        index = index + 1;
    }
    d_buffer_destroy(hash); return found;
}

unsafe bool sh39_ref_addition_source(ref Sh39ReferenceJson additions, text path) {
    usize sources = sh39_jfield(additions, 0, "sources");
    return sh39_guide_allowed(additions, sources, path);
}
