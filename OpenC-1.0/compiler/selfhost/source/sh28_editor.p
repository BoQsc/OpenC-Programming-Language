import system.file;
import system.memory;
import system.text;

// 1 MiB source, 256 reversible edits, 4 MiB journal, three bounded live copies.
// Overflow starts a new undo epoch; the current document is never discarded.
struct Sh28Document {
    Sh28Bytes body; Sh28Bytes saved; Sh28Bytes path;
    ptr byte journal; ptr byte edits; usize used; usize count; usize undo;
    usize cursor; usize anchor; usize top; bool history_trimmed;
}
unsafe Sh28Document sh28_document() {
    return Sh28Document{body = sh28_bytes(1048576), saved = sh28_bytes(1048576),
        path = sh28_bytes(32768), journal = memory.alloc(4194304), edits = memory.alloc(16384),
        used = 0, count = 0, undo = 0, cursor = 0, anchor = 0, top = 0, history_trimmed = false};
}
unsafe void sh28_document_free(ref Sh28Document doc) {
    sh28_free(doc.body); sh28_free(doc.saved); sh28_free(doc.path);
    memory.free(doc.journal); memory.free(doc.edits);
}
unsafe bool sh28_dirty(ref Sh28Document doc) { return !text.equal(sh28_view(doc.body), sh28_view(doc.saved)); }
unsafe bool sh28_replace_raw(ref Sh28Document doc, usize at, usize removed, text inserted) {
    usize n = text.byte_length(inserted);
    if at > doc.body.length || removed > doc.body.length - at || n > doc.body.capacity - (doc.body.length - removed) { return false; }
    sh28_memmove(doc.body.data + at + n, doc.body.data + at + removed, doc.body.length - at - removed, n > removed);
    text.copy_utf8_unchecked(doc.body.data + at, inserted);
    doc.body.length = doc.body.length - removed + n;
    *(doc.body.data + doc.body.length) = cast(byte, 0);
    return true;
}
unsafe bool sh28_edit(ref Sh28Document doc, usize at, usize removed, text inserted) {
    usize n = text.byte_length(inserted);
    if at > doc.body.length || removed > doc.body.length - at || n > doc.body.capacity - (doc.body.length - removed) { return false; }
    if doc.undo < doc.count { doc.count = doc.undo; }
    if doc.count == 256 || removed + n > 4194304 - doc.used {
        doc.used = 0; doc.count = 0; doc.undo = 0; doc.history_trimmed = true;
    }
    ptr byte record = doc.edits + doc.count * 64;
    memory.store_usize(record, at); memory.store_usize(record + 8, removed);
    memory.store_usize(record + 16, n); memory.store_usize(record + 24, doc.used);
    memory.store_usize(record + 32, doc.cursor); memory.store_usize(record + 40, at + n);
    sh28_workbench_copy(doc.journal + doc.used, doc.body.data + at, removed);
    text.copy_utf8_unchecked(doc.journal + doc.used + removed, inserted);
    doc.used = doc.used + removed + n;
    bool changed = sh28_replace_raw(doc, at, removed, text.from_utf8(doc.journal + memory.load_usize(record + 24) + removed, n));
    doc.cursor = at + n; doc.anchor = doc.cursor; doc.count = doc.count + 1; doc.undo = doc.count;
    return changed;
}
unsafe bool sh28_undo(ref Sh28Document doc, bool redo) {
    if redo { if doc.undo == doc.count { return false; } }
    else { if doc.undo == 0 { return false; } doc.undo = doc.undo - 1; }
    ptr byte record = doc.edits + doc.undo * 64;
    usize at = memory.load_usize(record); usize removed = memory.load_usize(record + 8);
    usize added = memory.load_usize(record + 16); usize offset = memory.load_usize(record + 24);
    if redo {
        sh28_replace_raw(doc, at, removed, text.from_utf8(doc.journal + offset + removed, added));
        doc.cursor = memory.load_usize(record + 40); doc.undo = doc.undo + 1;
    } else {
        sh28_replace_raw(doc, at, added, text.from_utf8(doc.journal + offset, removed)); doc.cursor = memory.load_usize(record + 32);
    }
    doc.anchor = doc.cursor; return true;
}
unsafe bool sh28_insert(ref Sh28Document doc, text value) {
    usize first = doc.cursor; usize last = doc.anchor;
    if first > last { usize swap = first; first = last; last = swap; }
    return sh28_edit(doc, first, last - first, value);
}
unsafe void sh28_backspace(ref Sh28Document doc) {
    if doc.cursor != doc.anchor { sh28_insert(doc, ""); return; }
    usize before = sh28_prev(sh28_view(doc.body), doc.cursor);
    if before < doc.cursor { sh28_edit(doc, before, doc.cursor - before, ""); }
}
unsafe usize sh28_line_start(ref Sh28Document doc, usize at) {
    while at > 0 && *(doc.body.data + at - 1) != cast(byte, 10) { at = at - 1; } return at;
}
unsafe usize sh28_line_end(ref Sh28Document doc, usize at) {
    while at < doc.body.length && *(doc.body.data + at) != cast(byte, 10) { at = at + 1; } return at;
}
unsafe void sh28_move(ref Sh28Document doc, usize key, bool select) {
    text body = sh28_view(doc.body);
    if key == 37 { doc.cursor = sh28_prev(body, doc.cursor); }
    if key == 39 { doc.cursor = sh28_next(body, doc.cursor); }
    if key == 36 { doc.cursor = sh28_line_start(doc, doc.cursor); }
    if key == 35 { doc.cursor = sh28_line_end(doc, doc.cursor); }
    if key == 38 || key == 40 {
        usize start = sh28_line_start(doc, doc.cursor); usize column = 0;usize at=start;
        while at<doc.cursor {
            usize scalar=sh28_scalar(body,at);if scalar==9 {column=(column/4+1)*4;}else {column=column+sh28_width(scalar);}at=sh28_next(body,at);
        }
        usize next = start;
        if key == 38 && start > 0 { next = sh28_line_start(doc, start - 1); }
        if key == 40 { next = sh28_line_end(doc, doc.cursor); if next < doc.body.length { next = next + 1; } }
        usize end = sh28_line_end(doc, next); doc.cursor = next;
        usize visual=0;while doc.cursor<end {
            usize scalar_next=sh28_scalar(body,doc.cursor);usize step=sh28_width(scalar_next);if scalar_next==9 {step=4-visual%4;}
            if visual+step>column {break;}doc.cursor=sh28_next(body,doc.cursor);visual=visual+step;
        }
    }
    if !select { doc.anchor = doc.cursor; }
}
unsafe bool sh28_find(ref Sh28Document doc, text query) {
    usize n = text.byte_length(query); if n == 0 || n > doc.body.length { return false; }
    usize step = 0; usize at = sh28_next(sh28_view(doc.body), doc.cursor);
    while step <= doc.body.length {
        if at + n <= doc.body.length {
            usize i = 0; while i < n && *(doc.body.data + at + i) == cast(byte, sh28_byte(query, i)) { i = i + 1; }
            if i == n { doc.cursor = at; doc.anchor = at + n; return true; }
        }
        at = at + 1; if at > doc.body.length { at = 0; } step = step + 1;
    }
    return false;
}
unsafe void sh28_goto(ref Sh28Document doc, usize line, usize column) {
    usize at = 0; usize row = 1;
    while at < doc.body.length && row < line { if *(doc.body.data + at) == cast(byte, 10) { row = row + 1; } at = at + 1; }
    // Match the compiler's documented one-based UTF-8 byte column contract.
    usize end=sh28_line_end(doc,at);if column>0 {column=column-1;}
    if column>end-at {column=end-at;}at=at+column;
    while at>0 && at<doc.body.length && cast(u8,*(doc.body.data+at))>=128 && cast(u8,*(doc.body.data+at))<192 {at=at-1;}
    doc.cursor = at; doc.anchor = at;
}
unsafe bool sh28_document_load(ref Sh28Document doc, text path, text source) {
    if text.byte_length(source) > doc.body.capacity || !sh28_utf8_valid(source) { return false; }
    sh28_set(doc.body, source);
    if doc.body.length>=3 && *(doc.body.data)==cast(byte,239) && *(doc.body.data+1)==cast(byte,187) && *(doc.body.data+2)==cast(byte,191) {
        sh28_workbench_copy(doc.body.data,doc.body.data+3,doc.body.length-3);doc.body.length=doc.body.length-3;
    }
    usize read_at = 0; usize written = 0;
    while read_at < doc.body.length {
        byte octet = *(doc.body.data + read_at);
        if octet != cast(byte, 13) || read_at + 1 == doc.body.length || *(doc.body.data + read_at + 1) != cast(byte, 10) {
            *(doc.body.data + written) = octet; written = written + 1;
        }
        read_at = read_at + 1;
    }
    doc.body.length = written; *(doc.body.data + written) = cast(byte, 0);
    sh28_set(doc.saved, sh28_view(doc.body)); sh28_set(doc.path, path);
    doc.count = 0; doc.undo = 0; doc.used = 0; doc.cursor = 0; doc.anchor = 0; doc.top = 0;
    return true;
}
unsafe bool sh28_save(ref Sh28Document doc, text path) {
    status written = file.write_text(path, sh28_view(doc.body)); if !written.ok { return false; }
    sh28_set(doc.path, path); sh28_set(doc.saved, sh28_view(doc.body)); return true;
}
unsafe void sh28_new(ref Sh28Document doc) {
    sh28_clear(doc.body); sh28_clear(doc.saved); sh28_clear(doc.path);
    doc.count = 0; doc.undo = 0; doc.used = 0; doc.cursor = 0; doc.anchor = 0; doc.top = 0;
}
