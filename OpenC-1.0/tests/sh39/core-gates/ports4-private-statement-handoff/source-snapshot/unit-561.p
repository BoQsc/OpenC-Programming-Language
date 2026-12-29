import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh28Tui {
    usize input; usize output; usize input_mode; usize output_mode;
    usize input_cp; usize output_cp; usize columns; usize rows;
    usize prompt; usize high_surrogate; Sh28Bytes line; Sh28Bytes screen;
    Sh28Bytes key_sequence; usize escape_time;
}
unsafe void sh28_tui_position(ref Sh28Bytes output, usize row, usize col) {
    sh28_put(output, "\u{1b}["); sh28_number(output, row); sh28_put(output, ";"); sh28_number(output, col); sh28_put(output, "H");
}
unsafe void sh28_tui_clip(ref Sh28Bytes output, text value, usize columns) {
    usize at = 0; usize col = 0;
    while at < text.byte_length(value) {
        usize cp = sh28_scalar(value, at); usize width = sh28_width(cp);
        if col + width > columns { break; }
        if cp >= 32 { sh28_utf8(output, cp); col = col + width; }
        at = sh28_next(value, at);
    }
}
unsafe void sh28_tui_color(ref Sh28Bytes output, usize attr) {
    usize fg = attr & 16777215; usize bg = (attr >> 24) & 16777215; usize style = attr >> 48;
    if (style & 4) != 0 { usize swap = fg; fg = bg; bg = swap; }
    sh28_put(output, "\u{1b}[0;38;2;"); sh28_number(output, fg / 65536); sh28_put(output, ";"); sh28_number(output, fg / 256 % 256); sh28_put(output, ";"); sh28_number(output, fg % 256);
    sh28_put(output, ";48;2;"); sh28_number(output, bg / 65536); sh28_put(output, ";"); sh28_number(output, bg / 256 % 256); sh28_put(output, ";"); sh28_number(output, bg % 256);
    if (style & 1) != 0 { sh28_put(output, ";1"); } if (style & 2) != 0 { sh28_put(output, ";4"); } sh28_put(output, "m");
}
unsafe void sh28_tui_render(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Tui t) {
    if w.reference_mode { sh29_tui_render(h, w, t); return; }
    Sh28Bytes output = Sh28Bytes{data=t.screen.data,length=t.screen.length,capacity=t.screen.capacity,ok=t.screen.ok}; sh28_clear(output);
    sh28_put(output, "\u{1b}[?25l\u{1b}[H\u{1b}[0m\u{1b}[2J\u{1b}[7m");
    sh28_tui_clip(output, " OpenC | F1 Help F2 Focus F3 Find F4 Diag F5 Run F6 Eval F7 Build F8 Stop ", t.columns - 1); sh28_put(output, "\u{1b}[0m");
    sh28_tui_position(output, 2, 1); sh28_put(output, "File: "); sh28_tui_clip(output, sh28_view(w.document.path), t.columns - 9); if sh28_dirty(w.document) { sh28_put(output, " *"); }
    usize terminal_rows = t.rows / 3; if terminal_rows < 3 { terminal_rows = 3; } if terminal_rows > 20 { terminal_rows = 20; }
    usize editor_rows = 1; if t.rows > terminal_rows + 5 { editor_rows = t.rows - terminal_rows - 5; }
    usize cursor_row = 0; usize cursor_col = 0; usize row = 0; usize at = 0;
    while at < w.document.cursor && at < w.document.body.length {
        if *(w.document.body.data + at) == cast(byte, 10) { cursor_row = cursor_row + 1; cursor_col = 0; at = at + 1; }
        else { usize next = sh28_next(sh28_view(w.document.body), at); if *(w.document.body.data + at) == cast(byte, 9) { cursor_col = (cursor_col / 4 + 1) * 4; } else { cursor_col = cursor_col + sh28_width(sh28_scalar(sh28_view(w.document.body), at)); } at = next; }
    }
    if cursor_row < w.document.top { w.document.top = cursor_row; }
    if cursor_row >= w.document.top + editor_rows { w.document.top = cursor_row - editor_rows + 1; }
    at = 0; row = 0;
    text body = sh28_view(w.document.body);
    while at < w.document.body.length && row < w.document.top { if sh28_byte(body, at) == 10 { row = row + 1; } at = at + 1; }
    row = 0; usize horizontal = 0; if cursor_col >= t.columns && t.columns > 2 { horizontal = cursor_col - t.columns + 2; }
    while row < editor_rows {
        sh28_tui_position(output, row + 3, 1); usize col = 0;
        while at < w.document.body.length && sh28_byte(body, at) != 10 {
            usize next = sh28_next(body, at); u8 b = sh28_byte(body, at);
            usize width = sh28_width(sh28_scalar(body, at)); if b == 9 { width = 4 - col % 4; }
            if col >= horizontal && col - horizontal + width < t.columns {
                usize first = w.document.cursor; usize last = w.document.anchor; if first > last { usize swap = first; first = last; last = swap; }
                if at >= first && at < last { sh28_put(output, "\u{1b}[7m"); }
                if b == 9 { usize spaces = width; while spaces > 0 { sh28_put(output, " "); spaces = spaces - 1; } } else if b >= 32 { text.copy_utf8_slice_unchecked(output.data + output.length, body, at, next - at); output.length = output.length + next - at; }
                if at >= first && at < last { sh28_put(output, "\u{1b}[0m"); }
            }
            col = col + width; at = next;
        }
        if at < w.document.body.length { at = at + 1; } row = row + 1;
    }
    usize divider = editor_rows + 3; sh28_tui_position(output, divider, 1); sh28_put(output, "\u{1b}[7m Program terminal "); if w.focus == 1 { sh28_put(output, "[input]"); } sh28_put(output, " \u{1b}[0m");
    usize y = 0; usize last_attr = ~cast(usize, 0);
    while y < terminal_rows && y < w.terminal.rows {
        sh28_tui_position(output, divider + y + 1, 1); usize x = 0;
        while x < w.terminal.columns && x + 1 < t.columns {
            ptr byte cell = sh28_visible_cell(w.terminal, x, y); usize cp = memory.load_usize(cell); usize attr = memory.load_usize(cell + 8);
            if attr != last_attr { sh28_tui_color(output, attr); last_attr = attr; }
            if cp != 0 { sh28_utf8(output, cp & 2097151); if cp >> 21 != 0 { sh28_utf8(output, cp >> 21); } } x = x + 1;
        } y = y + 1;
    }
    sh28_put(output, "\u{1b}[0m"); sh28_tui_position(output, t.rows - 1, 1); sh28_tui_clip(output, sh28_view(w.notice), t.columns - 1);
    sh28_tui_position(output, t.rows, 1);
    if t.prompt != 0 {
        if t.prompt == 1 { sh28_put(output, "Open: "); } if t.prompt == 2 { sh28_put(output, "Save: "); } if t.prompt == 3 { sh28_put(output, "Find: "); }
        if t.prompt == 4 { sh28_put(output, "REPL> "); } if t.prompt == 5 { sh28_put(output, "Command> "); } if t.prompt == 6 { sh28_put(output, "Project: "); }
        usize start = 0; if t.line.length > t.columns - 12 { start = t.line.length - (t.columns - 12); while start < t.line.length && cast(u8, *(t.line.data + start)) >= 128 && cast(u8, *(t.line.data + start)) < 192 { start = start + 1; } }
        sh28_tui_clip(output, text.from_utf8(t.line.data + start, t.line.length - start), t.columns - 10); sh28_put(output, "\u{1b}[?25h");
    } else if w.focus == 0 {
        usize column = cursor_col - horizontal + 1; if column >= t.columns { column = t.columns - 1; }
        sh28_tui_position(output, cursor_row - w.document.top + 3, column); sh28_put(output, "\u{1b}[?25h");
    } else if w.terminal.cursor_visible && w.terminal.viewport == 0 {
        sh28_tui_position(output, divider + w.terminal.y + 1, w.terminal.x + 1); sh28_put(output, "\u{1b}[?25h");
    }
    if output.ok { sh28_host_write(h, t.output, sh28_view(output)); }
    t.screen.length=output.length;t.screen.ok=output.ok;
}
unsafe void sh28_tui_prompt(ref Sh28Tui t, usize kind) { t.prompt = kind; sh28_clear(t.line); }
unsafe void sh28_tui_accept(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Tui t) {
    text value = sh28_view(t.line);
    if t.prompt == 1 { sh28_workbench_open(h, w, value); }
    if t.prompt == 2 { sh28_workbench_save(w, value); }
    if t.prompt == 3 { sh28_set(w.query, value); if !sh28_find(w.document, value) { sh28_status(w, "No match"); } }
    if t.prompt == 4 || t.prompt == 5 { sh28_workbench_command(h, w, value); }
    if t.prompt == 6 {
        Sh28Bytes command = sh28_bytes(32790); sh28_put(command, ":newproject "); sh28_put(command, value); sh28_workbench_command(h, w, sh28_view(command)); sh28_free(command);
    }
    if t.prompt == 7 { sh29_terminal(w, value, true); }
    if t.prompt == 8 { sh29_terminal(w, value, false); }
    t.prompt = 0;
}
unsafe void sh28_tui_key(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Tui t, usize key, usize cp, bool control, bool shift) {
    w.revision = w.revision + 1;
    if key == 27 { if t.prompt == 0 { w.reference_mode = false; } t.prompt = 0; return; }
    if t.prompt != 0 {
        if key == 13 { sh28_tui_accept(h, w, t); }
        else if key == 8 { t.line.length = sh28_prev(sh28_view(t.line), t.line.length); }
        else if cp >= 32 { sh28_utf8(t.line, cp); } return;
    }
    if w.reference_mode {
        if control && key == 70 { sh28_tui_prompt(t, 7); return; }
        if control && key == 79 { sh28_tui_prompt(t, 8); return; }
        if control && key == 80 { sh28_tui_prompt(t, 5); return; }
        if key == 112 { sh29_terminal(w, "", false); return; }
        if key == 38 || key == 33 { usize lines = 1; if key == 33 { lines = t.rows - 4; } if w.reference_line > lines { w.reference_line = w.reference_line - lines; } else { w.reference_line = 0; } return; }
        if key == 40 || key == 34 { usize lines = 1; if key == 34 { lines = t.rows - 4; } usize last = sh29_line_count(sh28_view(w.reference_body)); usize maximum = 0; if last > t.rows - 4 { maximum = last - (t.rows - 4); } if w.reference_line + lines < maximum { w.reference_line = w.reference_line + lines; } else { w.reference_line = maximum; } return; }
        if key == 37 { if w.reference_column >= 8 { w.reference_column = w.reference_column - 8; } else { w.reference_column = 0; } return; }
        if key == 39 { if w.reference_column < 262144 { w.reference_column = w.reference_column + 8; } return; }
        if key == 36 { w.reference_line = 0; w.reference_column = 0; return; }
        if key == 35 { usize last = sh29_line_count(sh28_view(w.reference_body)); w.reference_line = 0; if last > t.rows - 4 { w.reference_line = last - (t.rows - 4); } return; }
        if key == 13 { text line = sh29_line(sh28_view(w.reference_body), w.reference_line); text id = sh29_link_on_line(line); if text.byte_length(id) > 0 { sh29_terminal(w, id, false); } return; }
        if !control || key != 81 { return; }
    }
    if key == 112 { sh29_terminal(w, "", false); return; }
    if key == 113 { w.focus = (w.focus + 1) % 2; return; }
    if key == 114 { sh28_tui_prompt(t, 3); return; }
    if key == 115 { sh28_diagnostic_next(h,w); return; }
    if key == 116 || key == 118 { sh28_workbench_build(h, w, key == 116); return; }
    if key == 117 { sh28_workbench_evaluate(h, w, sh28_view(w.document.body)); return; }
    if key == 119 { sh28_workbench_cancel(h, w); return; }
    if w.focus == 1 && shift && (key == 33 || key == 34) { sh28_terminal_page(w.terminal, key == 33); return; }
    if control && key == 81 {
        if sh28_dirty(w.document) { sh28_status(w, "Unsaved changes: Ctrl+S saves; Ctrl+Shift+Q discards"); if shift { w.quit = true; } }
        else { w.quit = true; } return;
    }
    if control && key == 79 { if sh28_dirty(w.document) { sh28_status(w, "Save or Ctrl+Shift+N discard before opening"); } else { sh28_tui_prompt(t, 1); } return; }
    if control && key == 83 { sh28_tui_prompt(t, 2); sh28_set(t.line, sh28_view(w.document.path)); return; }
    if control && key == 78 {
        if shift || !sh28_dirty(w.document) { sh28_new(w.document); sh28_status(w, "New document"); } else { sh28_status(w, "Unsaved changes: Ctrl+Shift+N discards"); } return;
    }
    if control && key == 82 { sh28_tui_prompt(t, 4); return; }
    if control && key == 80 { sh28_tui_prompt(t, 5); return; }
    if control && key == 70 { sh28_tui_prompt(t, 3); return; }
    if w.focus == 1 {
        Sh28Bytes input = sh28_bytes(16);
        if cp != 0 { sh28_utf8(input, cp); }
        else {
            if key == 37 { sh28_put(input, "\u{1b}[D"); } if key == 38 { sh28_put(input, "\u{1b}[A"); }
            if key == 39 { sh28_put(input, "\u{1b}[C"); } if key == 40 { sh28_put(input, "\u{1b}[B"); }
            if key == 36 { sh28_put(input, "\u{1b}[H"); } if key == 35 { sh28_put(input, "\u{1b}[F"); }
            if key == 46 { sh28_put(input, "\u{1b}[3~"); }
        }
        if !sh28_child_input(w.program, sh28_view(input)) { sh28_status(w, "Program input unavailable or queue full"); } sh28_free(input); return;
    }
    if control && key == 90 { sh28_undo(w.document, false); return; }
    if control && key == 89 { sh28_undo(w.document, true); return; }
    if control && key == 65 { w.document.anchor = 0; w.document.cursor = w.document.body.length; return; }
    if key == 8 { sh28_backspace(w.document); return; }
    if key == 46 { if w.document.cursor != w.document.anchor { sh28_insert(w.document, ""); } else { usize next = sh28_next(sh28_view(w.document.body), w.document.cursor); sh28_edit(w.document, w.document.cursor, next - w.document.cursor, ""); } return; }
    if key >= 35 && key <= 40 { sh28_move(w.document, key, shift); return; }
    if key == 13 { sh28_insert(w.document, "\n"); return; }
    if key == 9 { sh28_insert(w.document, "    "); return; }
    if cp >= 32 && !control { Sh28Bytes input = sh28_bytes(8); sh28_utf8(input, cp); sh28_insert(w.document, sh28_view(input)); sh28_free(input); }
}
unsafe void sh28_tui_input(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Tui t, usize key, usize cp, bool control, bool shift) {
    if cp == 27 {
        sh28_clear(t.key_sequence); sh28_octet(t.key_sequence, 27); t.escape_time = sh28_os(h, 27, 0, 0, 0, 0, 0, 0); return;
    }
    if t.key_sequence.length == 0 { sh28_tui_key(h, w, t, key, cp, control, shift); return; }
    if cp == 0 { return; }
    if t.key_sequence.length == 1 {
        if cp == 91 || cp == 79 { sh28_octet(t.key_sequence, cast(u8, cp)); return; }
        sh28_clear(t.key_sequence); sh28_tui_key(h, w, t, key, cp, control, shift); return;
    }
    if (cp >= 48 && cp <= 57) || cp == 59 {
        sh28_octet(t.key_sequence, cast(u8, cp)); if !t.key_sequence.ok { sh28_clear(t.key_sequence); } return;
    }
    usize first = 0; usize modifier = 0; usize i = 2; bool second = false;
    while i < t.key_sequence.length {
        u8 b = cast(u8, *(t.key_sequence.data + i)); if b == 59 { second = true; }
        else if second { modifier = modifier * 10 + cast(usize, b - 48); } else { first = first * 10 + cast(usize, b - 48); } i = i + 1;
    }
    usize decoded = 0;
    if cp == 65 { decoded = 38; } if cp == 66 { decoded = 40; } if cp == 67 { decoded = 39; } if cp == 68 { decoded = 37; }
    if cp == 72 { decoded = 36; } if cp == 70 { decoded = 35; }
    if cp >= 80 && cp <= 83 { decoded = 112 + cp - 80; }
    if cp == 126 {
        if first == 1 || first == 7 { decoded = 36; } if first == 4 || first == 8 { decoded = 35; }
        if first == 2 { decoded = 45; } if first == 3 { decoded = 46; }
        if first == 5 { decoded = 33; } if first == 6 { decoded = 34; }
        if first == 11 { decoded = 112; } if first == 12 { decoded = 113; } if first == 13 { decoded = 114; } if first == 14 { decoded = 115; }
        if first == 15 { decoded = 116; } if first >= 17 && first <= 19 { decoded = 117 + first - 17; }
    }
    sh28_clear(t.key_sequence);
    if modifier > 0 { control = ((modifier - 1) & 4) != 0; shift = ((modifier - 1) & 1) != 0; }
    if decoded != 0 { sh28_tui_key(h, w, t, decoded, 0, control, shift); }
}
unsafe i32 sh28_tui_command() {
    text source="";if process.argument_count()>1 {source=process.argument(1);}return sh28_tui_start_command(source);
}
unsafe i32 sh28_tui_start_command(text source) {
    Sh28Host h = sh28_host();
    Sh28Tui t = Sh28Tui{input = sh28_os(h, 1, 4294967286, 0, 0, 0, 0, 0), output = sh28_os(h, 1, 4294967285, 0, 0, 0, 0, 0),
        input_mode = 0, output_mode = 0, input_cp = 0, output_cp = 0, columns = 80, rows = 24, prompt = 0, high_surrogate = 0,
        line = sh28_bytes(65536), screen = sh28_bytes(1048576), key_sequence = sh28_bytes(64), escape_time = 0};
    if sh28_os(h, 2, t.input, sh28_address(h.scratch), 0, 0, 0, 0) == 0 {
        sh28_free(t.line); sh28_free(t.screen); sh28_free(t.key_sequence); sh28_host_free(h);
        io.error("openc tui requires terminal input/output; use repl for redirected streams\n"); return 2;
    }
    t.input_mode = sh28_read32(h.scratch, 0);
    if sh28_os(h, 2, t.output, sh28_address(h.scratch), 0, 0, 0, 0) == 0 { sh28_free(t.line); sh28_free(t.screen); sh28_free(t.key_sequence); sh28_host_free(h); io.error("openc tui requires terminal output\n"); return 2; }
    t.output_mode = sh28_read32(h.scratch, 0);
    t.input_cp = sh28_os(h, 55, 0, 0, 0, 0, 0, 0); t.output_cp = sh28_os(h, 56, 0, 0, 0, 0, 0, 0);
    sh28_os(h, 28, 65001, 0, 0, 0, 0, 0); sh28_os(h, 29, 65001, 0, 0, 0, 0, 0);
    sh28_os(h, 3, t.input, 648, 0, 0, 0, 0); sh28_os(h, 3, t.output, t.output_mode | 4, 0, 0, 0, 0);
    sh28_host_write(h, t.output, "\u{1b}[?1049h\u{1b}[?25l");
    Sh28Workbench w = sh28_workbench(); sh28_status(w, "Ctrl+P commands; Ctrl+R REPL; F1 help");
    if text.byte_length(source)>0 { sh28_workbench_open(h, w, source); }
    usize revision = 0; ptr byte event = memory.alloc(32);
    while !w.quit {
        if sh28_os(h, 7, t.output, sh28_address(h.scratch), 0, 0, 0, 0) != 0 {
            usize cols = sh28_read16(h.scratch, 14) - sh28_read16(h.scratch, 10) + 1;
            usize rows = sh28_read16(h.scratch, 16) - sh28_read16(h.scratch, 12) + 1;
            if cols < 20 { cols = 20; } if cols > 240 { cols = 240; } if rows < 10 { rows = 10; } if rows > 100 { rows = 100; }
            if cols != t.columns || rows != t.rows {
                t.columns = cols; t.rows = rows; usize term_rows = rows / 3; if term_rows > 20 { term_rows = 20; }
                sh28_terminal_resize(w.terminal, cols - 1, term_rows); sh28_child_resize(h, w.program, cols - 1, term_rows); w.revision = w.revision + 1;
            }
        }
        sh28_workbench_tick(h, w);
        // A delayed render/tick must not expire a complete VT sequence whose
        // remaining console events are already queued. Only a genuinely idle
        // input queue can turn a partial sequence into a standalone Escape.
        sh28_workbench_zero(h.scratch, 8);
        bool input_pending = sh28_os(h, 8, t.input, sh28_address(h.scratch), 0, 0, 0, 0) != 0 && sh28_read32(h.scratch, 0) > 0;
        if !input_pending && t.key_sequence.length > 0 && sh28_os(h, 27, 0, 0, 0, 0, 0, 0) - t.escape_time > 30 {
            sh28_clear(t.key_sequence); sh28_tui_key(h, w, t, 27, 27, false, false);
        }
        if revision != w.revision { sh28_tui_render(h, w, t); revision = w.revision; }
        sh28_workbench_zero(h.scratch, 8);
        if sh28_os(h, 8, t.input, sh28_address(h.scratch), 0, 0, 0, 0) != 0 && sh28_read32(h.scratch, 0) > 0 {
            sh28_workbench_zero(event, 32);
            sh28_os(h, 58, t.input, sh28_address(event), 1, sh28_address(h.scratch), 0, 0);
            // ConPTY synthesizes some composed/combining characters only on
            // the Alt key-up event. Other key-up characters are duplicates.
            if sh28_read16(event, 0) == 1 && (sh28_read32(event, 4) != 0 ||
                (sh28_read16(event, 10) == 18 && sh28_read16(event, 14) >= 32)) {
                usize cp = sh28_read16(event, 14); usize key = sh28_read16(event, 10); usize control = sh28_read32(event, 16);
                if cp >= 55296 && cp <= 56319 { t.high_surrogate = cp; }
                else {
                    if cp >= 56320 && cp <= 57343 && t.high_surrogate != 0 { cp = 65536 + (t.high_surrogate - 55296) * 1024 + cp - 56320; }
                    // VT input can report control bytes with VK=0 and no
                    // modifier flags (notably through a parent ConPTY).
                    if cp >= 1 && cp <= 26 && cp != 8 && cp != 9 && cp != 13 {
                        key = cp + 64; control = control | 12;
                    }
                    if cp == 8 { key = 8; } if cp == 9 { key = 9; } if cp == 13 { key = 13; }
                    t.high_surrogate = 0; usize repeat = sh28_read16(event, 8); if repeat > 256 { repeat = 256; }
                    if repeat == 0 { repeat = 1; }
                    while repeat > 0 { sh28_tui_input(h, w, t, key, cp, (control & 12) != 0, (control & 16) != 0); repeat = repeat - 1; }
                }
            }
        } else { sh28_os(h, 9, 8, 0, 0, 0, 0, 0); }
    }
    memory.free(event); sh28_workbench_free(h, w);
    sh28_host_write(h, t.output, "\u{1b}[0m\u{1b}[?25h\u{1b}[?1049l");
    sh28_os(h, 3, t.input, t.input_mode, 0, 0, 0, 0); sh28_os(h, 3, t.output, t.output_mode, 0, 0, 0, 0);
    sh28_os(h, 28, t.input_cp, 0, 0, 0, 0, 0); sh28_os(h, 29, t.output_cp, 0, 0, 0, 0, 0);
    sh28_free(t.line); sh28_free(t.screen); sh28_free(t.key_sequence); sh28_host_free(h); return 0;
}
