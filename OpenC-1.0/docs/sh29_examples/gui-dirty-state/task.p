import system.io;
import system.memory;
import system.process;
import windows.foundation;

external(c, "CreateWindowExW") unsafe usize create_window(u32 extended, ptr const byte kind, ptr const byte title, u32 style, i32 left, i32 top, i32 width, i32 height, usize parent, usize identity, usize instance, ptr byte parameter);
external(c, "DestroyWindow") unsafe i32 destroy_window(usize window);
external(c, "IsWindow") unsafe i32 is_window(usize window);
external(c, "ShowWindow") unsafe i32 show_window(usize window, i32 command);
external(c, "SetWindowTextW") unsafe i32 set_text(usize window, ptr const byte value);
external(c, "GetWindowTextLengthW") unsafe i32 text_length(usize window);
external(c, "GetClientRect") unsafe i32 client_rectangle(usize window, ptr byte rectangle);
external(c, "SetWindowPos") unsafe i32 place_window(usize window, usize after, i32 left, i32 top, i32 width, i32 height, u32 flags);
external(c, "RedrawWindow") unsafe i32 redraw_window(usize window, ptr const byte rectangle, usize region, u32 flags);
external(c, "SendMessageW") unsafe isize send_message(usize window, u32 message, usize first, isize second);
external(c, "PostMessageW") unsafe i32 post_message(usize window, u32 message, usize first, isize second);
external(c, "GetMessageW") unsafe i32 get_message(ptr byte message, usize window, u32 first, u32 last);
external(c, "PeekMessageW") unsafe i32 peek_message(ptr byte message, usize window, u32 first, u32 last, u32 remove);
external(c, "TranslateMessage") unsafe i32 translate_message(ptr const byte message);
external(c, "DispatchMessageW") unsafe isize dispatch_message(ptr const byte message);
external(c, "RtlMoveMemory") unsafe void move_bytes(ptr byte destination, ptr const byte source, usize count);

unsafe usize word_at(ptr const byte data, usize offset, usize width) {
    usize value = 0;
    usize remaining = width;
    while remaining > 0 {
        remaining = remaining - 1;
        value = value * 256 + cast(usize, *(data + offset + remaining));
    }
    return value;
}

void close_window(usize window) {
    unsafe { if is_window(window) != 0 { destroy_window(window); } }
}

unsafe bool caption(usize window, text value) {
    Utf16 encoded;
    status converted = foundation.encode_utf16(value, out encoded);
    if !converted.ok { return false; }
    scope foundation.utf16_destroy(encoded);
    return set_text(window, encoded.data) != 0;
}

unsafe bool place_controls(usize window, usize editor, usize notice, usize notes, bool split) {
    Bytes rectangle;
    status allocated = memory.allocate(16, out rectangle);
    if !allocated.ok { return false; }
    scope memory.bytes_destroy(rectangle);
    if client_rectangle(window, rectangle.data) == 0 { return false; }
    i32 width = cast(i32, word_at(rectangle.data, 8, 4));
    i32 height = cast(i32, word_at(rectangle.data, 12, 4));
    if width < 160 || height < 120 { return false; }
    i32 editor_width = width - 32;
    if split { editor_width = (width - 48) / 2; }
    if place_window(editor, 0, 16, 16, editor_width, height - 68, 284) == 0 { return false; }
    if place_window(notice, 0, 16, height - 36, width - 32, 24, 284) == 0 { return false; }
    u32 visibility = 128;
    if split { visibility = 64; }
    if place_window(notes, 0, editor_width + 32, 16, editor_width, height - 68, cast(u32, 284) | visibility) == 0 { return false; }
    return redraw_window(window, null, 0, 389) != 0;
}

unsafe bool publish_text(usize editor, usize rows) {
    Utf16 row;
    status converted = foundation.encode_utf16("OpenC row\r\n", out row);
    if !converted.ok { return false; }
    scope foundation.utf16_destroy(row);
    usize payload = row.units * 2 * rows;
    Bytes buffer;
    status allocated = memory.allocate(payload + 2, out buffer);
    if !allocated.ok { return false; }
    scope memory.bytes_destroy(buffer);
    move_bytes(buffer.data, row.data, row.units * 2);
    usize filled = row.units * 2;
    while filled < payload {
        usize count = filled;
        if count > payload - filled { count = payload - filled; }
        move_bytes(buffer.data + filled, buffer.data, count);
        filled = filled + count;
    }
    *(buffer.data + payload) = cast(byte, 0);
    *(buffer.data + payload + 1) = cast(byte, 0);
    send_message(editor, 197, 1048576, 0);
    send_message(editor, 11, 0, 0);
    bool updated = set_text(editor, buffer.data) != 0;
    send_message(editor, 11, 1, 0);
    if !updated { return false; }
    send_message(editor, 185, 0, 0);
    return text_length(editor) == cast(i32, row.units * rows) && send_message(editor, 186, 0, 0) == cast(isize, rows + 1);
}

unsafe bool queue_events(usize window, usize first) {
    usize offset = 1;
    while offset <= 32 {
        if post_message(window, 32769, first + offset, 0) == 0 { return false; }
        offset = offset + 1;
    }
    return true;
}

unsafe i32 lifetime_step(ptr const byte kind, ptr const byte title, bool early) {
    usize temporary = create_window(0, kind, title, 0x00CA0000, 80, 80, 240, 120, 0, 0, 0, null);
    if temporary == 0 { return 5; }
    scope close_window(temporary);
    if early { return 71; }
    if destroy_window(temporary) == 0 || is_window(temporary) != 0 { return 6; }
    return 0;
}

i32 demonstrate(bool visible) {
    Utf16 static_class;
    status encoded_static = foundation.encode_utf16("STATIC", out static_class);
    if !encoded_static.ok { return 1; }
    scope foundation.utf16_destroy(static_class);
    Utf16 edit_class;
    status encoded_edit = foundation.encode_utf16("EDIT", out edit_class);
    if !encoded_edit.ok { return 2; }
    scope foundation.utf16_destroy(edit_class);
    Utf16 title;
    status encoded_title = foundation.encode_utf16(sample_title(), out title);
    if !encoded_title.ok { return 3; }
    scope foundation.utf16_destroy(title);
    Bytes message;
    status allocated_message = memory.allocate(64, out message);
    if !allocated_message.ok { return 4; }
    scope memory.bytes_destroy(message);
    unsafe {
        usize cycle = 0;
        while cycle < sample_cycles() {
            bool early = cycle % 2 == 0;
            i32 expected = 0;
            if early { expected = 71; }
            if lifetime_step(static_class.data, title.data, early) != expected { return 5; }
            cycle = cycle + 1;
        }
        usize window = create_window(0, static_class.data, title.data, 0x02CA0000, 80, 80, 780, 500, 0, 0, 0, null);
        if window == 0 { return 7; }
        scope close_window(window);
        usize editor = create_window(0x200, edit_class.data, title.data, 0x54211044, 16, 16, 720, 360, window, 200, 0, null);
        usize notice = create_window(0, static_class.data, title.data, 0x54000000, 16, 420, 720, 24, window, 201, 0, null);
        usize notes = create_window(0, static_class.data, title.data, 0x44000000, 400, 16, 320, 360, window, 202, 0, null);
        if editor == 0 || notice == 0 || notes == 0 { return 8; }
        if !caption(notice, "Ready | F5: acknowledge / queue events | F6: change layout") { return 9; }
        if !caption(notes, "Layout is calculated before placement. This sample does not claim flash-free transitions or Night mode.") { return 10; }
        bool split = sample_mode() == 4;
        if !place_controls(window, editor, notice, notes, split) { return 11; }
        if !publish_text(editor, sample_rows()) { return 12; }
        if !queue_events(window, 0) { return 13; }
        usize events = 0;
        usize posted = 32;
        usize batches = 0;
        bool dirty = false;
        if visible { show_window(window, 4); }
        while is_window(window) != 0 {
            if !visible && events == 32 { break; }
            if !visible && batches >= 128 { return 14; }
            i32 received = 0;
            if visible { received = get_message(message.data, 0, 0, 0); }
            else { received = peek_message(message.data, 0, 0, 0, 1); }
            if received < 0 { return 15; }
            if received == 0 { if !visible { return 16; } break; }
            usize batch = 0;
            bool batch_changed = false;
            bool more = true;
            while more && batch < 8 && is_window(window) != 0 {
                u32 kind = cast(u32, word_at(message.data, 8, 4));
                usize first = word_at(message.data, 16, 8);
                bool consumed = false;
                if kind == 32769 {
                    if first != events + 1 { return 17; }
                    events = events + 1;
                    batch_changed = true;
                    consumed = true;
                }
                if kind == 256 && first == 116 {
                    send_message(editor, 185, 0, 0);
                    if sample_mode() == 2 && events == posted {
                        if !queue_events(window, posted) { return 18; }
                        posted = posted + 32;
                    }
                    consumed = true;
                }
                if kind == 256 && first == 117 {
                    split = !split;
                    if !place_controls(window, editor, notice, notes, split) { return 19; }
                    consumed = true;
                }
                if !consumed {
                    translate_message(message.data);
                    dispatch_message(message.data);
                }
                batch = batch + 1;
                if batch < 8 && is_window(window) != 0 { more = peek_message(message.data, 0, 0, 0, 1) != 0; }
            }
            batches = batches + 1;
            if is_window(window) != 0 {
                bool changed = send_message(editor, 184, 0, 0) != 0;
                if sample_mode() == 3 && changed != dirty {
                    dirty = changed;
                    if dirty { if !caption(notice, "Modified | F5 acknowledges; no file is saved") { return 20; } }
                    else { if !caption(notice, "Clean | F5 acknowledges; no file is saved") { return 21; } }
                } else if sample_mode() == 2 && batch_changed {
                    if events % 32 == 0 {
                        if events % 64 == 0 {
                            if !caption(notice, "Ordered batch complete B | F5 queues another 32 events") { return 22; }
                        } else {
                            if !caption(notice, "Ordered batch complete A | F5 queues another 32 events") { return 22; }
                        }
                    }
                }
            }
        }
        if is_window(window) != 0 && destroy_window(window) == 0 { return 23; }
        if is_window(window) != 0 { return 24; }
    }
    return 0;
}

text sample_id() { return "gui-dirty-state"; }
text sample_title() { return "GUI foundation: track changes without copying the document"; }
usize sample_mode() { return 3; }
usize sample_rows() { return 1; }
usize sample_cycles() { return 0; }

bool visible = true;
bool valid_arguments = process.argument_count() == 0;
if process.argument_count() == 1 && process.argument(0) == "--hidden" {
    visible = false;
    valid_arguments = true;
}
i32 result = 64;
if valid_arguments { result = demonstrate(visible); }
io.print(sample_id());
io.print(" result=");
io.print(result);
io.println("");
