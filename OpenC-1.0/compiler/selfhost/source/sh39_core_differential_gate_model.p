import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

// The retained gate's JSON values are kept in a bounded, explicitly owned arena.
// A row arena is released after its complete evidence has been checkpointed.
struct Sh39CDNode {
    usize kind;
    text value;
    text key;
    ptr Sh39CDNode child;
    ptr Sh39CDNode next;
}

struct Sh39CD {
    ptr byte allocations;
    usize allocated;
    ptr byte active_chunk;
    usize chunk_used;
    usize chunk_capacity;
    usize reserved;
    bool ok;
    text root;
    text output;
    text compiler;
    ptr Sh39CDNode catalog;
    ptr Sh39CDNode inputs;
    ptr Sh39CDNode raw_cache;
}

unsafe Sh39CD cd_context(text compiler, text root, text output) {
    return Sh39CD{allocations = null, allocated = 0, active_chunk = null, chunk_used = 0, chunk_capacity = 0, reserved = 0, ok = true, root = root,
        output = output, compiler = compiler, catalog = null, inputs = null, raw_cache = null};
}

unsafe ptr byte cd_alloc(ref Sh39CD c, usize size) {
    if !c.ok || size > 134217728 || c.allocated > 201326592 - size { c.ok = false; return null; }
    usize aligned = (size + 7) & ~cast(usize, 7); if aligned == 0 { aligned = 8; }
    if c.active_chunk != null && aligned <= c.chunk_capacity - c.chunk_used {
        ptr byte result = c.active_chunk + c.chunk_used; c.chunk_used = c.chunk_used + aligned; c.allocated = c.allocated + size; return result;
    }
    usize capacity = 65536; if aligned > capacity { capacity = aligned; }
    if capacity + 16 > 201326592 || c.reserved > 201326592 - capacity - 16 { c.ok = false; return null; }
    ptr byte chunk = memory.alloc(capacity + 16); if chunk == null { c.ok = false; return null; }
    memory.store_usize(chunk, sh28_address(c.allocations)); c.allocations = chunk; c.reserved = c.reserved + capacity + 16; c.allocated = c.allocated + size;
    if aligned <= 65536 { c.active_chunk = chunk + 16; c.chunk_used = aligned; c.chunk_capacity = capacity; }
    return chunk + 16;
}

unsafe void cd_destroy(ptr byte owner) {
    ref Sh39CD c = *reinterpret(ptr Sh39CD, owner);
    ptr byte p = c.allocations;
    while p != null { ptr byte next = sh28_pointer(memory.load_usize(p)); memory.free(p); p = next; }
    c.allocations = null; c.allocated = 0;
    c.active_chunk = null; c.chunk_used = 0; c.chunk_capacity = 0; c.reserved = 0;
}

unsafe bool cd_arena_contract() {
    usize before = compiler_live_allocation_bytes(); Sh39CD context = cd_context("", "", "");
    DBuffer addresses = d_buffer_create(32768); ptr byte initial = cd_alloc(context, 15); bool valid = initial != null;
    if valid { *initial = cast(byte, 91); *(initial + 14) = cast(byte, 37); }
    usize index = 0;
    while context.ok && index < 4096 {
        ptr byte value = cd_alloc(context, 41);
        if value == null { valid = false; break; }
        valid = valid && (sh28_address(value) & 7) == 0; *value = cast_unchecked(byte, index & 255); *(value + 40) = cast(byte, 173);
        memory.store_usize(addresses.data + index * 8, sh28_address(value)); index = index + 1;
    }
    ptr byte oversized = cd_alloc(context, 98305);
    if oversized != null { *oversized = cast(byte, 79); *(oversized + 98304) = cast(byte, 43); }
    valid = valid && context.ok && oversized != null && index == 4096 && *initial == cast(byte, 91) && *(initial + 14) == cast(byte, 37);
    index = 0;
    while valid && index < 4096 {
        ptr byte value = sh28_pointer(memory.load_usize(addresses.data + index * 8));
        valid = *value == cast_unchecked(byte, index & 255) && *(value + 40) == cast(byte, 173); index = index + 1;
    }
    valid = valid && context.reserved < 400000 && context.allocated == 266256;
    ptr byte rejected = cd_alloc(context, 134217729); valid = valid && rejected == null && !context.ok;
    cd_destroy(reinterpret(ptr byte, &context)); cd_destroy(reinterpret(ptr byte, &context)); d_buffer_destroy(addresses);
    return valid && context.allocations == null && context.active_chunk == null && context.reserved == 0 && compiler_live_allocation_bytes() == before;
}

unsafe text cd_slice(ref Sh39CD c, text source, usize start, usize length) {
    if start > text.byte_length(source) || length > text.byte_length(source) - start { c.ok = false; return ""; }
    ptr byte data = cd_alloc(c, length + 1); if data == null { return ""; }
    usize at = 0; while at < length { *(data + at) = cast_unchecked(byte, byte_at_or_zero(source, start + at)); at = at + 1; }
    *(data + length) = cast(byte, 0); return text.from_utf8(data, length);
}

unsafe text cd_join(ref Sh39CD c, text a, text b) {
    DBuffer output = d_buffer_create(text.byte_length(a) + text.byte_length(b) + 1);
    d_put(output, a); d_put(output, b); text result = cd_slice(c, d_buffer_text(output), 0, output.length);
    c.ok = c.ok && output.ok; d_buffer_destroy(output); return result;
}

usize cd_find(text source, text needle, usize start) {
    usize n = text.byte_length(needle); usize length = text.byte_length(source);
    if start > length || n > length { return ~cast(usize, 0); }
    usize at = start; while at <= length - n { if starts_with_ascii(source, at, needle) { return at; } at = at + 1; }
    return ~cast(usize, 0);
}

bool cd_space(u8 ch) { return ch == 32 || ch == 9 || ch == 10 || ch == 13 || ch == 11 || ch == 12; }
bool cd_word(u8 ch) { return ch == 95 || (ch >= 65 && ch <= 90) || (ch >= 97 && ch <= 122) || (ch >= 48 && ch <= 57) || ch >= 128; }

unsafe text cd_trim(ref Sh39CD c, text source) {
    usize first = 0; usize last = text.byte_length(source);
    while first < last && cd_space(byte_at_or_zero(source, first)) { first = first + 1; }
    while last > first && cd_space(byte_at_or_zero(source, last - 1)) { last = last - 1; }
    return cd_slice(c, source, first, last - first);
}

unsafe ptr Sh39CDNode cd_new(ref Sh39CD c, usize kind, text value) {
    ptr Sh39CDNode n = reinterpret(ptr Sh39CDNode, cd_alloc(c, size_of(Sh39CDNode)));
    if n == null { return null; }
    *n = Sh39CDNode{kind = kind, value = value, key = "", child = null, next = null}; return n;
}
unsafe ptr Sh39CDNode cd_obj(ref Sh39CD c) { return cd_new(c, 5, ""); }
unsafe ptr Sh39CDNode cd_arr(ref Sh39CD c) { return cd_new(c, 4, ""); }
unsafe ptr Sh39CDNode cd_str(ref Sh39CD c, text value) { return cd_new(c, 3, cd_slice(c, value, 0, text.byte_length(value))); }
unsafe ptr Sh39CDNode cd_num(ref Sh39CD c, usize value) {
    DBuffer digits = d_buffer_create(32); d_put_usize(digits, value);
    ptr Sh39CDNode n = cd_new(c, 2, cd_slice(c, d_buffer_text(digits), 0, digits.length)); d_buffer_destroy(digits); return n;
}
unsafe ptr Sh39CDNode cd_signed(ref Sh39CD c, i32 value) {
    DBuffer digits = d_buffer_create(32); sh39_workflow_put_i32(digits, value);
    ptr Sh39CDNode n = cd_new(c, 2, cd_slice(c, d_buffer_text(digits), 0, digits.length)); d_buffer_destroy(digits); return n;
}
unsafe ptr Sh39CDNode cd_bool(ref Sh39CD c, bool value) { if value { return cd_new(c, 1, "true"); } return cd_new(c, 1, "false"); }
unsafe ptr Sh39CDNode cd_get(ptr Sh39CDNode n, text key) {
    if n == null || (*n).kind != 5 { return null; } ptr Sh39CDNode p = (*n).child;
    while p != null { if (*p).key == key { return p; } p = (*p).next; } return null;
}
unsafe ptr Sh39CDNode cd_at(ptr Sh39CDNode n, usize index) {
    if n == null { return null; } ptr Sh39CDNode p = (*n).child;
    while p != null && index != 0 { p = (*p).next; index = index - 1; } return p;
}
unsafe usize cd_len(ptr Sh39CDNode n) {
    if n == null { return 0; } usize count = 0; ptr Sh39CDNode p = (*n).child;
    while p != null { count = count + 1; p = (*p).next; } return count;
}
unsafe text cd_text(ptr Sh39CDNode n) { if n == null { return ""; } return (*n).value; }
unsafe text cd_s(ptr Sh39CDNode n, text key) { return cd_text(cd_get(n, key)); }
unsafe usize cd_uint(ptr Sh39CDNode n) {
    text value = cd_text(n); usize result = 0; usize at = 0;
    if value == "" { return ~cast(usize, 0); }
    while at < text.byte_length(value) {
        u8 ch = byte_at_or_zero(value, at); if ch < 48 || ch > 57 || result > (~cast(usize, 0) - cast(usize, ch - 48)) / 10 { return ~cast(usize, 0); }
        result = result * 10 + cast(usize, ch - 48); at = at + 1;
    } return result;
}
unsafe bool cd_truth(ptr Sh39CDNode n) {
    if n == null || (*n).kind == 0 { return false; }
    if (*n).kind == 1 { return (*n).value == "true"; }
    if (*n).kind == 2 { return (*n).value != "0"; }
    if (*n).kind == 3 { return (*n).value != ""; } return (*n).child != null;
}
unsafe void cd_set(ref Sh39CD c, ptr Sh39CDNode n, text key, ptr Sh39CDNode value) {
    if n == null || (*n).kind != 5 { c.ok = false; return; }
    ptr Sh39CDNode member = cd_get(n, key);
    if member == null {
        member = cd_new(c, 0, ""); if member == null { return; }
        (*member).key = cd_slice(c, key, 0, text.byte_length(key));
        if (*n).child == null { (*n).child = member; }
        else { ptr Sh39CDNode last = (*n).child; while (*last).next != null { last = (*last).next; } (*last).next = member; }
    }
    if value == null { (*member).kind = 0; (*member).value = ""; (*member).child = null; }
    else { (*member).kind = (*value).kind; (*member).value = (*value).value; (*member).child = (*value).child; }
}
unsafe void cd_add(ref Sh39CD c, ptr Sh39CDNode n, ptr Sh39CDNode value) {
    if n == null || (*n).kind != 4 { c.ok = false; return; }
    ptr Sh39CDNode member = cd_new(c, 0, ""); if member == null { return; }
    if value != null { (*member).kind = (*value).kind; (*member).value = (*value).value; (*member).child = (*value).child; }
    if (*n).child == null { (*n).child = member; }
    else { ptr Sh39CDNode last = (*n).child; while (*last).next != null { last = (*last).next; } (*last).next = member; }
}
unsafe void cd_puts(ref Sh39CD c, ptr Sh39CDNode n, text key, text value) { cd_set(c, n, key, cd_str(c, value)); }
unsafe void cd_putn(ref Sh39CD c, ptr Sh39CDNode n, text key, usize value) { cd_set(c, n, key, cd_num(c, value)); }
unsafe void cd_putb(ref Sh39CD c, ptr Sh39CDNode n, text key, bool value) { cd_set(c, n, key, cd_bool(c, value)); }
unsafe void cd_push(ref Sh39CD c, ptr Sh39CDNode n, text value) { cd_add(c, n, cd_str(c, value)); }
unsafe ptr Sh39CDNode cd_copy(ref Sh39CD c, ptr Sh39CDNode source) {
    if source == null { return cd_new(c, 0, ""); }
    ptr Sh39CDNode n = cd_new(c, (*source).kind, cd_slice(c, (*source).value, 0, text.byte_length((*source).value)));
    if n == null { return null; }
    ptr Sh39CDNode child = (*source).child;
    while child != null {
        ptr Sh39CDNode copy = cd_copy(c, child);
        if (*n).kind == 5 { cd_set(c, n, (*child).key, copy); } else { cd_add(c, n, copy); }
        child = (*child).next;
    } return n;
}
unsafe bool cd_equal(ptr Sh39CDNode a, ptr Sh39CDNode b) {
    if a == null || b == null { return a == b; }
    if (*a).kind != (*b).kind || (*a).value != (*b).value { return false; }
    if (*a).kind == 5 {
        if cd_len(a) != cd_len(b) { return false; } ptr Sh39CDNode p = (*a).child;
        while p != null { if !cd_equal(p, cd_get(b, (*p).key)) { return false; } p = (*p).next; } return true;
    }
    ptr Sh39CDNode left = (*a).child; ptr Sh39CDNode right = (*b).child;
    while left != null && right != null { if !cd_equal(left, right) { return false; } left = (*left).next; right = (*right).next; }
    return left == null && right == null;
}
unsafe bool cd_contains(ptr Sh39CDNode array, ptr Sh39CDNode value) {
    if array == null { return false; } ptr Sh39CDNode p = (*array).child;
    while p != null { if cd_equal(p, value) { return true; } p = (*p).next; } return false;
}
unsafe bool cd_has(ptr Sh39CDNode array, text value) {
    if array == null { return false; } ptr Sh39CDNode p = (*array).child;
    while p != null { if (*p).value == value { return true; } p = (*p).next; } return false;
}
unsafe void cd_setadd(ref Sh39CD c, ptr Sh39CDNode array, text value) { if !cd_has(array, value) { cd_push(c, array, value); } }
unsafe ptr Sh39CDNode cd_unique(ref Sh39CD c, ptr Sh39CDNode array) {
    ptr Sh39CDNode result = cd_arr(c); if array == null { return result; } ptr Sh39CDNode p = (*array).child;
    while p != null { if !cd_contains(result, p) { cd_add(c, result, p); } p = (*p).next; } return result;
}
i32 cd_order(text a, text b) {
    usize at = 0; while at < text.byte_length(a) && at < text.byte_length(b) {
        if byte_at_or_zero(a, at) < byte_at_or_zero(b, at) { return -1; }
        if byte_at_or_zero(a, at) > byte_at_or_zero(b, at) { return 1; } at = at + 1;
    } if text.byte_length(a) < text.byte_length(b) { return -1; } if text.byte_length(a) > text.byte_length(b) { return 1; } return 0;
}
unsafe ptr Sh39CDNode cd_sorted(ref Sh39CD c, ptr Sh39CDNode array) {
    ptr Sh39CDNode output = cd_unique(c, array); if output == null { return output; }
    ptr Sh39CDNode a = (*output).child;
    while a != null { ptr Sh39CDNode b = (*a).next; while b != null { if cd_order((*a).value, (*b).value) > 0 { text swap = (*a).value; (*a).value = (*b).value; (*b).value = swap; } b = (*b).next; } a = (*a).next; } return output;
}
unsafe ptr Sh39CDNode cd_split(ref Sh39CD c, text source, u8 delimiter) {
    ptr Sh39CDNode output = cd_arr(c); usize at = 0; usize start = 0;
    while at <= text.byte_length(source) { if at == text.byte_length(source) || byte_at_or_zero(source, at) == delimiter { cd_push(c, output, cd_slice(c, source, start, at - start)); start = at + 1; } at = at + 1; } return output;
}
unsafe ptr Sh39CDNode cd_words(ref Sh39CD c, text source) {
    ptr Sh39CDNode output = cd_arr(c); usize at = 0;
    while at < text.byte_length(source) {
        while at < text.byte_length(source) && cd_space(byte_at_or_zero(source, at)) { at = at + 1; }
        usize start = at; while at < text.byte_length(source) && !cd_space(byte_at_or_zero(source, at)) { at = at + 1; }
        if at > start { cd_push(c, output, cd_slice(c, source, start, at - start)); }
    } return output;
}

unsafe ptr Sh39CDNode cd_parse_value(ref Sh39CD c, text source, ref JsonState state, usize depth) {
    if !c.ok || depth > 128 { c.ok = false; state.failed = true; return null; }
    project_json_skip_space(source, state); u8 token = byte_at_or_zero(source, state.cursor);
    if token == 123 || token == 91 {
        usize kind = 4; u8 close = 93; if token == 123 { kind = 5; close = 125; }
        ptr Sh39CDNode n = cd_new(c, kind, ""); state.cursor = state.cursor + 1; project_json_skip_space(source, state);
        while !state.failed && byte_at_or_zero(source, state.cursor) != close {
            text key = "";
            if kind == 5 {
                usize begin = state.cursor; TextSpan span = project_json_string(source, state);
                DBuffer decoded = d_buffer_create(span.length + 1);
                text literal = cd_slice(c, source, begin, state.cursor - begin);
                if !sh39_json_string(literal, decoded) || !project_json_take(source, state, 58) { state.failed = true; }
                key = cd_slice(c, d_buffer_text(decoded), 0, decoded.length); d_buffer_destroy(decoded);
                if cd_get(n, key) != null { state.failed = true; }
            }
            ptr Sh39CDNode value = cd_parse_value(c, source, state, depth + 1);
            if kind == 5 { cd_set(c, n, key, value); } else { cd_add(c, n, value); }
            project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == close { break; }
            if !project_json_take(source, state, 44) { break; }
            project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == close { state.failed = true; }
        }
        if !project_json_take(source, state, close) { state.failed = true; } return n;
    }
    usize start = state.cursor;
    if token == 34 {
        TextSpan span = project_json_string(source, state); DBuffer decoded = d_buffer_create(span.length + 1);
        if !sh39_json_string(cd_slice(c, source, start, state.cursor - start), decoded) { state.failed = true; }
        ptr Sh39CDNode n = cd_str(c, d_buffer_text(decoded)); d_buffer_destroy(decoded); return n;
    }
    if !sh39_json_value(source, state, depth) { state.failed = true; return null; }
    text raw = cd_slice(c, source, start, state.cursor - start);
    if raw == "null" { return cd_new(c, 0, ""); } if raw == "true" || raw == "false" { return cd_new(c, 1, raw); }
    return cd_new(c, 2, raw);
}
unsafe ptr Sh39CDNode cd_parse(ref Sh39CD c, text source) {
    JsonState state = JsonState{cursor = 0, failed = false}; ptr Sh39CDNode n = cd_parse_value(c, source, state, 0);
    project_json_skip_space(source, state); c.ok = c.ok && !state.failed && state.cursor == text.byte_length(source); return n;
}
unsafe void cd_emit(ptr Sh39CDNode n, ref DBuffer output) {
    if n == null || (*n).kind == 0 { d_put(output, "null"); return; }
    if (*n).kind == 1 || (*n).kind == 2 { d_put(output, (*n).value); return; }
    if (*n).kind == 3 { cli_json_text(output, (*n).value); return; }
    if (*n).kind == 4 { d_put(output, "["); } else { d_put(output, "{"); }
    ptr Sh39CDNode p = (*n).child; bool first = true;
    while p != null { if !first { d_put(output, ","); } first = false;
        if (*n).kind == 5 { cli_json_text(output, (*p).key); d_put(output, ":"); } cd_emit(p, output); p = (*p).next;
    }
    if (*n).kind == 4 { d_put(output, "]"); } else { d_put(output, "}"); }
}
unsafe text cd_json(ref Sh39CD c, ptr Sh39CDNode n) {
    DBuffer output = d_buffer_create(33554432); cd_emit(n, output); c.ok = c.ok && output.ok;
    text value = cd_slice(c, d_buffer_text(output), 0, output.length); d_buffer_destroy(output); return value;
}
unsafe text cd_path(ref Sh39CD c, text base, text relative) {
    text joined = sh39_workflow_join(base, relative); text absolute = sh39_workflow_absolute(joined);
    sh28_platform_release_text(joined);
    DBuffer normalized = d_buffer_create(text.byte_length(absolute) + 1); usize at = 0;
    while at < text.byte_length(absolute) { u8 ch = byte_at_or_zero(absolute, at); if ch == 92 { ch = 47; } d_put_byte(normalized, ch); at = at + 1; }
    text result = cd_slice(c, d_buffer_text(normalized), 0, normalized.length); d_buffer_destroy(normalized); sh28_platform_release_text(absolute); return result;
}
unsafe text cd_read(ref Sh39CD c, text filename) {
    DBuffer bytes = sh39_gate_read(filename, 33554432);
    if !bytes.ok { c.ok = false; d_buffer_destroy(bytes); return ""; }
    text result = cd_slice(c, d_buffer_text(bytes), 0, bytes.length); d_buffer_destroy(bytes); return result;
}
unsafe text cd_hash(ref Sh39CD c, text data) {
    DBuffer hash = d_buffer_create(65);
    winmd_sha256_hex(sh28_pointer(memory.load_usize(reinterpret(ptr byte, &data))), text.byte_length(data), hash); c.ok = c.ok && hash.ok;
    text result = cd_slice(c, d_buffer_text(hash), 0, hash.length); d_buffer_destroy(hash); return result;
}
unsafe ptr Sh39CDNode cd_artifact(ref Sh39CD c, text filename) {
    DBuffer data = sh39_gate_read(filename, 33554432); DBuffer hash = d_buffer_create(65); ptr Sh39CDNode item = cd_obj(c);
    if data.ok { winmd_sha256_hex(data.data, data.length, hash); }
    c.ok = c.ok && data.ok && hash.ok && hash.length == 64;
    cd_puts(c, item, "path", filename); cd_putn(c, item, "bytes", data.length); cd_puts(c, item, "sha256", d_buffer_text(hash));
    d_buffer_destroy(data); d_buffer_destroy(hash); return item;
}
