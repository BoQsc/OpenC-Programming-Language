import system.memory;
import system.text;

struct Sh39AuditMatcher {
    ptr byte nodes; ptr byte outputs; ptr byte scripts; ptr byte roots; ptr byte queue; ptr byte marks; ptr byte matched;
    usize capacity; usize count; usize output_count; usize script_count; usize epoch; usize hits; bool ok;
}

struct Sh39AuditPaths { ptr byte rows; usize count; bool ok; }

unsafe text sh39_audit_sorted_path(text paths, ref const Sh39AuditPaths sorted, usize index) {
    return sh39_audit_slice(paths, read_usize(sorted.rows, index * 16), read_usize(sorted.rows, index * 16 + 8));
}

unsafe void sh39_audit_sort_swap(ref Sh39AuditPaths sorted, usize first, usize second) {
    usize start = read_usize(sorted.rows, first * 16); usize length = read_usize(sorted.rows, first * 16 + 8);
    write_usize(sorted.rows, first * 16, read_usize(sorted.rows, second * 16)); write_usize(sorted.rows, first * 16 + 8, read_usize(sorted.rows, second * 16 + 8));
    write_usize(sorted.rows, second * 16, start); write_usize(sorted.rows, second * 16 + 8, length);
}

unsafe void sh39_audit_sort_sift(text paths, ref Sh39AuditPaths sorted, usize count, usize root) {
    usize parent = root;
    while parent < count / 2 {
        usize child = parent * 2 + 1;
        if child + 1 < count && sh39_audit_less(sh39_audit_sorted_path(paths, sorted, child), sh39_audit_sorted_path(paths, sorted, child + 1)) { child = child + 1; }
        if !sh39_audit_less(sh39_audit_sorted_path(paths, sorted, parent), sh39_audit_sorted_path(paths, sorted, child)) { return; }
        sh39_audit_sort_swap(sorted, parent, child); parent = child;
    }
}

unsafe Sh39AuditPaths sh39_audit_sort_paths(text paths) {
    usize cursor = 0; usize count = 0;
    while cursor < text.byte_length(paths) { text name = sh39_audit_line(paths, cursor); if name == "" || count >= 32768 { return Sh39AuditPaths{rows = null, count = 0, ok = false}; } count = count + 1; }
    ptr byte rows = memory.alloc((count + 1) * 16); Sh39AuditPaths sorted = Sh39AuditPaths{own rows = rows, count = count, ok = false};
    if sorted.rows == null { return sorted; } cursor = 0; usize index = 0;
    while cursor < text.byte_length(paths) { usize start = cursor; text name = sh39_audit_line(paths, cursor); write_usize(sorted.rows, index * 16, start); write_usize(sorted.rows, index * 16 + 8, text.byte_length(name)); index = index + 1; }
    index = count / 2; while index != 0 { index = index - 1; sh39_audit_sort_sift(paths, sorted, count, index); }
    usize remaining = count;
    while remaining > 1 { remaining = remaining - 1; sh39_audit_sort_swap(sorted, 0, remaining); sh39_audit_sort_sift(paths, sorted, remaining, 0); }
    index = 1; while index < count { if sh39_audit_sorted_path(paths, sorted, index - 1) == sh39_audit_sorted_path(paths, sorted, index) { return sorted; } index = index + 1; }
    sorted.ok = true; return sorted;
}

unsafe void sh39_audit_match_destroy(ptr byte owner) {
    ref Sh39AuditMatcher matcher = *reinterpret(ptr Sh39AuditMatcher, owner);
    memory.free(matcher.nodes); memory.free(matcher.outputs); memory.free(matcher.scripts); memory.free(matcher.roots);
    memory.free(matcher.queue); memory.free(matcher.marks); memory.free(matcher.matched); matcher.ok = false;
    matcher.nodes = null; matcher.outputs = null; matcher.scripts = null; matcher.roots = null; matcher.queue = null; matcher.marks = null; matcher.matched = null;
}

unsafe usize sh39_audit_match_edge(ref const Sh39AuditMatcher matcher, usize state, usize value) {
    if state == 0 { return read_usize(matcher.roots, value * 8); }
    usize child = read_usize(matcher.nodes, state * 48);
    while child != 0 { if read_usize(matcher.nodes, child * 48 + 40) == value { return child; } child = read_usize(matcher.nodes, child * 48 + 8); }
    return 0;
}

unsafe bool sh39_audit_match_insert(ref Sh39AuditMatcher matcher, text pattern, usize script, usize kind) {
    usize state = 0; usize cursor = 0;
    while cursor < text.byte_length(pattern) {
        usize value = byte_at_or_zero(pattern, cursor); usize child = sh39_audit_match_edge(matcher, state, value);
        if child == 0 {
            if matcher.count >= matcher.capacity { return false; } child = matcher.count; matcher.count = matcher.count + 1;
            usize offset = 0; while offset < 48 { write_usize(matcher.nodes, child * 48 + offset, 0); offset = offset + 8; }
            write_usize(matcher.nodes, child * 48 + 40, value);
            write_usize(matcher.nodes, child * 48 + 8, read_usize(matcher.nodes, state * 48)); write_usize(matcher.nodes, state * 48, child);
            if state == 0 { write_usize(matcher.roots, value * 8, child); }
        }
        state = child; cursor = cursor + 1;
    }
    if matcher.output_count >= matcher.script_count * 2 { return false; } usize entry = matcher.output_count; matcher.output_count = matcher.output_count + 1;
    write_usize(matcher.outputs, entry * 24, script); write_usize(matcher.outputs, entry * 24 + 8, kind);
    write_usize(matcher.outputs, entry * 24 + 16, read_usize(matcher.nodes, state * 48 + 24)); write_usize(matcher.nodes, state * 48 + 24, entry + 1); return true;
}

unsafe Sh39AuditMatcher sh39_audit_match_create(text scripts) {
    usize cursor = 0; usize capacity = 1; usize count = 0;
    while cursor < text.byte_length(scripts) { text path = sh39_audit_line(scripts, cursor); text base = sh39_audit_basename(path); if base == "" || text.byte_length(base) > 4096 || count >= 4096 || capacity > 1048576 - text.byte_length(base) { return Sh39AuditMatcher{nodes = null, outputs = null, scripts = null, roots = null, queue = null, marks = null, matched = null, capacity = 0, count = 0, output_count = 0, script_count = 0, epoch = 0, hits = 0, ok = false}; } capacity = capacity + text.byte_length(base); count = count + 1; }
    ptr byte nodes = memory.alloc(capacity * 48); ptr byte outputs = memory.alloc((count * 2 + 1) * 24); ptr byte rows = memory.alloc((count + 1) * 16);
    ptr byte roots = memory.alloc(2048); ptr byte queue = memory.alloc(capacity * 8); ptr byte marks = memory.alloc((count + 1) * 16); ptr byte matched = memory.alloc((count + 1) * 8);
    bool allocated = nodes != null && outputs != null && rows != null && roots != null && queue != null && marks != null && matched != null && count != 0;
    Sh39AuditMatcher matcher = Sh39AuditMatcher{own nodes = nodes, own outputs = outputs, own scripts = rows, own roots = roots, own queue = queue,
        own marks = marks, own matched = matched, capacity = capacity, count = 1, output_count = 0, script_count = count, epoch = 0, hits = 0,
        ok = allocated};
    if !matcher.ok { return matcher; } cursor = 0; while cursor < 48 { write_usize(matcher.nodes, cursor, 0); cursor = cursor + 8; }
    cursor = 0; while cursor < 256 { write_usize(matcher.roots, cursor * 8, 0); cursor = cursor + 1; }
    cursor = 0; while cursor < count { write_usize(matcher.marks, cursor * 16, 0); write_usize(matcher.marks, cursor * 16 + 8, 0); cursor = cursor + 1; }
    cursor = 0; usize script = 0;
    while matcher.ok && cursor < text.byte_length(scripts) {
        usize start = cursor; text path = sh39_audit_line(scripts, cursor); text base = sh39_audit_basename(path);
        write_usize(matcher.scripts, script * 16, start); write_usize(matcher.scripts, script * 16 + 8, text.byte_length(path));
        matcher.ok = sh39_audit_match_insert(matcher, base, script, 1);
        if matcher.ok && sh39_audit_suffix(base, ".py") { matcher.ok = sh39_audit_match_insert(matcher, sh39_audit_slice(base, 0, text.byte_length(base) - 3), script, 2); }
        script = script + 1;
    }
    if !matcher.ok { return matcher; }
    usize queued = 0; cursor = 0;
    while cursor < 256 { usize child = read_usize(matcher.roots, cursor * 8); if child != 0 { write_usize(matcher.queue, queued * 8, child); queued = queued + 1; } cursor = cursor + 1; }
    usize consumed = 0;
    while consumed < queued {
        usize state = read_usize(matcher.queue, consumed * 8); consumed = consumed + 1; usize child = read_usize(matcher.nodes, state * 48);
        while child != 0 {
            usize value = read_usize(matcher.nodes, child * 48 + 40); usize failure = read_usize(matcher.nodes, state * 48 + 16); usize target = sh39_audit_match_edge(matcher, failure, value);
            while failure != 0 && target == 0 { failure = read_usize(matcher.nodes, failure * 48 + 16); target = sh39_audit_match_edge(matcher, failure, value); }
            write_usize(matcher.nodes, child * 48 + 16, target); usize suffix = target;
            if read_usize(matcher.nodes, suffix * 48 + 24) == 0 { suffix = read_usize(matcher.nodes, suffix * 48 + 32); } write_usize(matcher.nodes, child * 48 + 32, suffix);
            if queued >= capacity { matcher.ok = false; return matcher; } write_usize(matcher.queue, queued * 8, child); queued = queued + 1; child = read_usize(matcher.nodes, child * 48 + 8);
        }
    }
    matcher.ok = queued + 1 == matcher.count; return matcher;
}

unsafe void sh39_audit_match_outputs(ref Sh39AuditMatcher matcher, usize state) {
        usize suffix = state;
        while true {
            usize output = read_usize(matcher.nodes, suffix * 48 + 24);
            while output != 0 {
                usize script = read_usize(matcher.outputs, (output - 1) * 24); usize kind = read_usize(matcher.outputs, (output - 1) * 24 + 8);
                if read_usize(matcher.marks, script * 16) != matcher.epoch {
                    write_usize(matcher.marks, script * 16, matcher.epoch); write_usize(matcher.marks, script * 16 + 8, 0);
                    write_usize(matcher.matched, matcher.hits * 8, script); matcher.hits = matcher.hits + 1;
                }
                write_usize(matcher.marks, script * 16 + 8, read_usize(matcher.marks, script * 16 + 8) | kind); output = read_usize(matcher.outputs, (output - 1) * 24 + 16);
            }
            if suffix == 0 { return; } suffix = read_usize(matcher.nodes, suffix * 48 + 32); if suffix == 0 { return; }
        }
}

unsafe bool sh39_audit_match_line(ref Sh39AuditMatcher matcher, text line) {
    if !matcher.ok || matcher.epoch == ~cast(usize, 0) { return false; } matcher.epoch = matcher.epoch + 1; matcher.hits = 0;
    sh39_audit_match_outputs(matcher, 0); usize state = 0; usize cursor = 0;
    while cursor < text.byte_length(line) {
        usize value = byte_at_or_zero(line, cursor); usize target = sh39_audit_match_edge(matcher, state, value);
        while state != 0 && target == 0 { state = read_usize(matcher.nodes, state * 48 + 16); target = sh39_audit_match_edge(matcher, state, value); } state = target;
        if state != 0 { sh39_audit_match_outputs(matcher, state); }
        cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_audit_match_referenced(ref const Sh39AuditMatcher matcher, text scripts, text line, usize script) {
    if script >= matcher.script_count || read_usize(matcher.marks, script * 16) != matcher.epoch { return false; }
    usize flags = read_usize(matcher.marks, script * 16 + 8); if (flags & 1) != 0 { return true; }
    text path = sh39_audit_slice(scripts, read_usize(matcher.scripts, script * 16), read_usize(matcher.scripts, script * 16 + 8)); text base = sh39_audit_basename(path);
    return (flags & 2) != 0 && sh39_audit_suffix(base, ".py") && sh39_audit_import_reference(line, sh39_audit_slice(base, 0, text.byte_length(base) - 3));
}
