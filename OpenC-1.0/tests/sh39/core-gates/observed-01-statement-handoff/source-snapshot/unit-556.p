import system.memory;
import system.text;

// VT state is incremental and bounded, including ignored OSC/DCS strings.
// Cells contain base+one combining scalar and packed 24-bit fg/bg/style.
// Limits: 240 columns, 100 rows, 512 scrollback rows, 16 CSI parameters.
struct Sh28Terminal {
    ptr byte cells; ptr byte main_cells; ptr byte alt_cells; ptr byte history;
    ptr byte params; usize columns; usize rows; usize x; usize y;
    usize saved_x; usize saved_y; usize main_x; usize main_y;
    usize top; usize bottom; usize history_head; usize history_count;
    usize viewport; bool line_drawing; Sh28Bytes replies;
    usize origin; usize main_origin;
    usize fg; usize bg; usize style; usize state; usize parameter;
    usize utf; usize utf_left; usize utf_min; bool private_mode;
    bool alternate; bool cursor_visible; bool wrap; bool pending_wrap; usize generation;
}
usize sh28_default_fg() { return 14081771; }
usize sh28_default_bg() { return 1054506; }
unsafe Sh28Terminal sh28_terminal(usize columns, usize rows) {
    Sh28Terminal t = Sh28Terminal{cells = null, main_cells = memory.alloc(384000),
        alt_cells = memory.alloc(384000), history = memory.alloc(1966080), params = memory.alloc(128),
        columns = 80, rows = 24, x = 0, y = 0, saved_x = 0, saved_y = 0, main_x = 0, main_y = 0,
        top = 0, bottom = 23, history_head = 0, history_count = 0, viewport = 0, line_drawing = false, replies = sh28_bytes(4096), origin = 0, main_origin = 0,
        fg = sh28_default_fg(), bg = sh28_default_bg(), style = 0, state = 0, parameter = 0,
        utf = 0, utf_left = 0, utf_min = 0, private_mode = false, alternate = false,
        cursor_visible = true, wrap = true, pending_wrap = false, generation = 1};
    t.cells = t.main_cells;
    usize slot = 0; while slot < 24000 {
        memory.store_usize(t.main_cells + slot * 16, 32); memory.store_usize(t.main_cells + slot * 16 + 8, sh28_attr(t));
        memory.store_usize(t.alt_cells + slot * 16, 32); memory.store_usize(t.alt_cells + slot * 16 + 8, sh28_attr(t)); slot = slot + 1;
    }
    sh28_terminal_resize(t, columns, rows); return t;
}
unsafe void sh28_terminal_free(ref Sh28Terminal t) {
    memory.free(t.main_cells); memory.free(t.alt_cells); memory.free(t.history); memory.free(t.params);
    sh28_free(t.replies);
}
unsafe usize sh28_attr(ref Sh28Terminal t) { return t.fg | (t.bg << 24) | (t.style << 48); }
unsafe ptr byte sh28_cell(ref Sh28Terminal t, usize x, usize y) { return t.cells + (((t.origin + y) % t.rows) * 240 + x) * 16; }
unsafe ptr byte sh28_visible_cell(ref Sh28Terminal t, usize x, usize y) {
    usize offset = t.viewport; if offset > t.history_count { offset = t.history_count; }
    usize row = t.history_count + y - offset;
    if row < t.history_count { return t.history + (((t.history_head + 512 - t.history_count + row) % 512) * 240 + x) * 16; }
    return sh28_cell(t, x, row - t.history_count);
}
unsafe void sh28_terminal_page(ref Sh28Terminal t, bool up) {
    if t.alternate { return; }
    if up { t.viewport = t.viewport + t.rows; if t.viewport > t.history_count { t.viewport = t.history_count; } }
    else { if t.viewport > t.rows { t.viewport = t.viewport - t.rows; } else { t.viewport = 0; } }
    t.generation = t.generation + 1;
}
unsafe void sh28_blank(ref Sh28Terminal t, usize x, usize y) {
    ptr byte cell = sh28_cell(t, x, y); memory.store_usize(cell, 32); memory.store_usize(cell + 8, sh28_attr(t));
}
unsafe void sh28_terminal_rebase(ptr byte grid, usize origin, usize rows) {
    if origin == 0 { return; }
    ptr byte temporary = memory.alloc(rows * 3840);
    usize y = 0; while y < rows { sh28_workbench_copy(temporary + y * 3840, grid + ((origin + y) % rows) * 3840, 3840); y = y + 1; }
    sh28_workbench_copy(grid, temporary, rows * 3840); memory.free(temporary);
}
unsafe void sh28_terminal_resize_cells(ref Sh28Terminal t, usize old_columns, usize old_rows) {
    usize y = 0;
    while y < t.rows { usize x = 0; while x < t.columns {
        if y >= old_rows || x >= old_columns || (x + 1 == t.columns && sh28_width(memory.load_usize(sh28_cell(t,x,y)) & 2097151) == 2) { sh28_blank(t, x, y); }
        x = x + 1;
    } y = y + 1; }
}
unsafe void sh28_terminal_resize(ref Sh28Terminal t, usize columns, usize rows) {
    if columns < 1 { columns = 1; } if columns > 240 { columns = 240; }
    if rows < 1 { rows = 1; } if rows > 100 { rows = 100; }
    sh28_terminal_rebase(t.cells, t.origin, t.rows); t.origin = 0;
    if t.alternate { sh28_terminal_rebase(t.main_cells, t.main_origin, t.rows); } t.main_origin = 0;
    usize old_rows = t.rows; usize old_columns = t.columns;
    t.rows = rows; t.columns = columns;
    sh28_terminal_resize_cells(t, old_columns, old_rows);
    if t.alternate { t.cells = t.main_cells; sh28_terminal_resize_cells(t, old_columns, old_rows); t.cells = t.alt_cells; }
    t.columns = columns; t.rows = rows; t.top = 0; t.bottom = rows - 1;
    if t.x >= columns { t.x = columns - 1; } if t.y >= rows { t.y = rows - 1; }
    t.pending_wrap = false; t.generation = t.generation + 1;
}
unsafe void sh28_scroll(ref Sh28Terminal t, bool down) {
    if !down && !t.alternate && t.top == 0 && t.bottom == t.rows - 1 {
        sh28_workbench_copy(t.history + t.history_head * 3840, sh28_cell(t, 0, 0), 3840);
        t.history_head = (t.history_head + 1) % 512; if t.history_count < 512 { t.history_count = t.history_count + 1; }
        if t.viewport > 0 && t.viewport < 512 { t.viewport = t.viewport + 1; }
    }
    if t.top == 0 && t.bottom == t.rows - 1 {
        if down { t.origin = (t.origin + t.rows - 1) % t.rows; }
        else { t.origin = (t.origin + 1) % t.rows; }
        usize edge = 0; if !down { edge = t.rows - 1; }
        usize column = 0; while column < t.columns { sh28_blank(t, column, edge); column = column + 1; } return;
    }
    if down {
        usize y = t.bottom; while y > t.top {
            sh28_workbench_copy(sh28_cell(t, 0, y), sh28_cell(t, 0, y - 1), 3840); y = y - 1;
        }
        usize x = 0; while x < t.columns { sh28_blank(t, x, t.top); x = x + 1; }
    } else {
        usize y = t.top; while y < t.bottom {
            sh28_workbench_copy(sh28_cell(t, 0, y), sh28_cell(t, 0, y + 1), 3840); y = y + 1;
        }
        usize x = 0; while x < t.columns { sh28_blank(t, x, t.bottom); x = x + 1; }
    }
}
unsafe void sh28_linefeed(ref Sh28Terminal t) {
    t.pending_wrap = false;
    if t.y == t.bottom { sh28_scroll(t, false); } else if t.y + 1 < t.rows { t.y = t.y + 1; }
}
usize sh28_width(usize cp) {
    if (cp >= 768 && cp <= 879) || (cp >= 65024 && cp <= 65039) || cp == 8205 { return 0; }
    if (cp >= 4352 && cp <= 4607) || (cp >= 11904 && cp <= 42191) ||
        (cp >= 44032 && cp <= 55203) || (cp >= 63744 && cp <= 64255) ||
        (cp >= 65040 && cp <= 65131) || (cp >= 65281 && cp <= 65376) ||
        (cp >= 127744 && cp <= 129791) || (cp >= 131072 && cp <= 196605) { return 2; }
    return 1;
}
unsafe void sh28_terminal_scalar(ref Sh28Terminal t, usize cp) {
    if t.line_drawing {
        if cp == 113 { cp = 9472; } if cp == 120 { cp = 9474; }
        if cp == 108 { cp = 9484; } if cp == 107 { cp = 9488; }
        if cp == 109 { cp = 9492; } if cp == 106 { cp = 9496; }
        if cp == 116 { cp = 9500; } if cp == 117 { cp = 9508; }
        if cp == 118 { cp = 9524; } if cp == 119 { cp = 9516; } if cp == 110 { cp = 9532; }
    }
    usize width = sh28_width(cp);
    if width == 0 {
        usize x = t.x; if x > 0 { x = x - 1; }
        ptr byte combining_cell = sh28_cell(t, x, t.y); if memory.load_usize(combining_cell) == 0 && x > 0 { combining_cell = sh28_cell(t, x - 1, t.y); }
        usize base = memory.load_usize(combining_cell) & 2097151; memory.store_usize(combining_cell, base | (cp << 21)); return;
    }
    if t.pending_wrap || (width == 2 && t.x + 1 == t.columns) {
        if t.wrap { t.x = 0; sh28_linefeed(t); } t.pending_wrap = false;
        if !t.wrap && width == 2 && t.x + 1 == t.columns { cp = 65533; width = 1; }
    }
    ptr byte cell = sh28_cell(t, t.x, t.y); memory.store_usize(cell, cp); memory.store_usize(cell + 8, sh28_attr(t));
    if width == 2 && t.x + 1 < t.columns {
        ptr byte tail = sh28_cell(t, t.x + 1, t.y); memory.store_usize(tail, 0); memory.store_usize(tail + 8, sh28_attr(t));
    }
    if t.x + width >= t.columns { t.x = t.columns - 1; t.pending_wrap = t.wrap; }
    else { t.x = t.x + width; }
}
unsafe usize sh28_param(ref Sh28Terminal t, usize index, usize fallback) {
    if index > t.parameter { return fallback; } usize value = memory.load_usize(t.params + index * 8);
    if value == 0 { return fallback; } return value;
}
usize sh28_ansi_color(usize index) {
    if index == 0 { return 0; } if index == 1 { return 13434880; }
    if index == 2 { return 5263360; } if index == 3 { return 12876800; }
    if index == 4 { return 3433932; } if index == 5 { return 11141324; }
    if index == 6 { return 3976404; } if index == 7 { return 13421772; }
    if index == 8 { return 8421504; } if index == 9 { return 16733525; }
    if index == 10 { return 5635925; } if index == 11 { return 16777045; }
    if index == 12 { return 5592575; } if index == 13 { return 16733695; }
    if index == 14 { return 5636095; } if index == 15 { return 16777215; }
    if index >= 232 { usize gray = 8 + (index - 232) * 10; return gray * 65793; }
    usize n = index - 16; usize r = n / 36; usize g = n / 6 % 6; usize b = n % 6;
    if r > 0 { r = r * 40 + 55; } if g > 0 { g = g * 40 + 55; } if b > 0 { b = b * 40 + 55; }
    return r * 65536 + g * 256 + b;
}
unsafe void sh28_sgr(ref Sh28Terminal t) {
    usize i = 0; while i <= t.parameter {
        usize p = memory.load_usize(t.params + i * 8);
        if p == 0 { t.fg = sh28_default_fg(); t.bg = sh28_default_bg(); t.style = 0; }
        if p == 1 { t.style = t.style | 1; } if p == 4 { t.style = t.style | 2; } if p == 7 { t.style = t.style | 4; }
        if p == 22 { t.style = t.style & 6; } if p == 24 { t.style = t.style & 5; } if p == 27 { t.style = t.style & 3; }
        if p >= 30 && p <= 37 { t.fg = sh28_ansi_color(p - 30); }
        if p >= 40 && p <= 47 { t.bg = sh28_ansi_color(p - 40); }
        if p >= 90 && p <= 97 { t.fg = sh28_ansi_color(p - 90 + 8); }
        if p >= 100 && p <= 107 { t.bg = sh28_ansi_color(p - 100 + 8); }
        if p == 39 { t.fg = sh28_default_fg(); } if p == 49 { t.bg = sh28_default_bg(); }
        if (p == 38 || p == 48) && i + 2 <= t.parameter {
            usize mode = memory.load_usize(t.params + (i + 1) * 8); usize color = 0; bool valid = false;
            if mode == 5 { color = sh28_ansi_color(sh28_param(t, i + 2, 0) % 256); i = i + 2; valid = true; }
            if mode == 2 && i + 4 <= t.parameter {
                color = (sh28_param(t, i + 2, 0) % 256) * 65536 + (sh28_param(t, i + 3, 0) % 256) * 256 + sh28_param(t, i + 4, 0) % 256;
                i = i + 4; valid = true;
            }
            if valid { if p == 38 { t.fg = color; } else { t.bg = color; } }
        }
        i = i + 1;
    }
}
unsafe void sh28_alternate(ref Sh28Terminal t, bool on) {
    if on == t.alternate { return; }
    if on {
        t.main_x = t.x; t.main_y = t.y; t.main_origin = t.origin; t.origin = 0; t.cells = t.alt_cells; t.x = 0; t.y = 0;
        usize y = 0; while y < t.rows { usize x = 0; while x < t.columns { sh28_blank(t, x, y); x = x + 1; } y = y + 1; }
    } else { t.cells = t.main_cells; t.origin = t.main_origin; t.x = t.main_x; t.y = t.main_y; if t.x >= t.columns { t.x = t.columns - 1; } if t.y >= t.rows { t.y = t.rows - 1; } }
    t.alternate = on; t.pending_wrap = false;
    t.viewport = 0;
}
unsafe void sh28_csi(ref Sh28Terminal t, u8 final) {
    usize n = sh28_param(t, 0, 1);
    if final == 109 { sh28_sgr(t); return; }
    if t.private_mode && (final == 104 || final == 108) {
        if n == 1049 || n == 47 || n == 1047 { sh28_alternate(t, final == 104); }
        if n == 25 { t.cursor_visible = final == 104; } if n == 7 { t.wrap = final == 104; } return;
    }
    t.pending_wrap = false;
    if final == 110 {
        if n == 5 { sh28_put(t.replies, "\u{1b}[0n"); }
        if n == 6 { sh28_put(t.replies, "\u{1b}["); sh28_number(t.replies, t.y + 1); sh28_put(t.replies, ";"); sh28_number(t.replies, t.x + 1); sh28_put(t.replies, "R"); } return;
    }
    if final == 99 { sh28_put(t.replies, "\u{1b}[?1;2c"); return; }
    if final == 65 { if n > t.y { t.y = 0; } else { t.y = t.y - n; } }
    if final == 66 { t.y = t.y + n; }
    if final == 67 { t.x = t.x + n; }
    if final == 68 { if n > t.x { t.x = 0; } else { t.x = t.x - n; } }
    if final == 69 { t.y = t.y + n; t.x = 0; }
    if final == 70 { if n > t.y { t.y = 0; } else { t.y = t.y - n; } t.x = 0; }
    if final == 71 || final == 96 { t.x = n - 1; }
    if final == 100 { t.y = n - 1; }
    if final == 72 || final == 102 { t.y = n - 1; t.x = sh28_param(t, 1, 1) - 1; }
    if final == 115 { t.saved_x = t.x; t.saved_y = t.y; }
    if final == 117 { t.x = t.saved_x; t.y = t.saved_y; }
    if t.x >= t.columns { t.x = t.columns - 1; } if t.y >= t.rows { t.y = t.rows - 1; }
    if final == 114 {
        usize top = n - 1; usize bottom = sh28_param(t, 1, t.rows) - 1;
        if top < bottom && bottom < t.rows { t.top = top; t.bottom = bottom; t.x = 0; t.y = 0; }
    }
    if final == 74 || final == 75 {
        usize mode = memory.load_usize(t.params); usize y = 0;
        while y < t.rows { usize x = 0; while x < t.columns {
            bool after = y > t.y || (y == t.y && x >= t.x);
            bool before = y < t.y || (y == t.y && x <= t.x);
            bool clear = mode == 2 || (mode == 0 && after) || (mode == 1 && before);
            if clear && (final == 74 || y == t.y) { sh28_blank(t, x, y); } x = x + 1;
        } y = y + 1; }
        if final == 74 && mode == 3 { t.history_count = 0; }
    }
    if final == 83 || final == 84 { usize i = 0; while i < n && i < t.rows { sh28_scroll(t, final == 84); i = i + 1; } }
    if final == 80 || final == 64 || final == 88 {
        if n > t.columns - t.x { n = t.columns - t.x; }
        usize x = t.x;
        if final == 64 { x = t.columns; while x > t.x + n { x = x - 1; sh28_workbench_copy(sh28_cell(t, x, t.y), sh28_cell(t, x - n, t.y), 16); } }
        if final == 80 { while x + n < t.columns { sh28_workbench_copy(sh28_cell(t, x, t.y), sh28_cell(t, x + n, t.y), 16); x = x + 1; } }
        x = 0; while x < n { usize at = t.x + x; if final == 80 { at = t.columns - n + x; } sh28_blank(t, at, t.y); x = x + 1; }
    }
    if final == 76 || final == 77 {
        usize old_top = t.top; t.top = t.y; usize i = 0;
        while i < n && i < t.rows { sh28_scroll(t, final == 76); i = i + 1; } t.top = old_top;
    }
}
unsafe void sh28_terminal_byte(ref Sh28Terminal t, u8 b) {
    if t.state == 7 { t.line_drawing = b == 48; t.state = 0; return; }
    if t.state == 3 || t.state == 4 {
        if b == 7 && t.state == 3 { t.state = 0; }
        else if b == 27 { t.state = 5; } return;
    }
    if t.state == 5 { if b == 92 { t.state = 0; } else { t.state = 4; } return; }
    if t.state == 1 {
        t.state = 0;
        if b == 91 { t.state = 2; t.parameter = 0; t.private_mode = false; sh28_workbench_zero(t.params, 128); }
        if b == 93 { t.state = 3; } if b == 80 { t.state = 4; }
        if b == 40 || b == 41 { t.state = 7; }
        if b == 55 { t.saved_x = t.x; t.saved_y = t.y; }
        if b == 56 { t.x = t.saved_x; t.y = t.saved_y; }
        if b == 68 { sh28_linefeed(t); }
        if b == 77 { if t.y == t.top { sh28_scroll(t, true); } else if t.y > 0 { t.y = t.y - 1; } }
        if b == 99 { t.fg = sh28_default_fg(); t.bg = sh28_default_bg(); t.style = 0; sh28_alternate(t, false); t.x = 0; t.y = 0; sh28_workbench_zero(t.params, 128); memory.store_usize(t.params, 2); sh28_csi(t, 74); }
        return;
    }
    if t.state == 2 {
        if b == 63 { t.private_mode = true; return; }
        if b >= 48 && b <= 57 {
            usize old = memory.load_usize(t.params + t.parameter * 8);
            if old < 100000 { memory.store_usize(t.params + t.parameter * 8, old * 10 + cast(usize, b - 48)); } return;
        }
        if b == 59 { if t.parameter < 15 { t.parameter = t.parameter + 1; } else { t.state = 6; } return; }
        if b >= 64 && b <= 126 { sh28_csi(t, b); t.state = 0; } return;
    }
    if t.state == 6 { if b >= 64 && b <= 126 { t.state = 0; } return; }
    if t.utf_left > 0 {
        if b >= 128 && b < 192 {
            t.utf = t.utf * 64 + cast(usize, b - 128); t.utf_left = t.utf_left - 1;
            if t.utf_left == 0 { usize cp = t.utf; if cp < t.utf_min || cp > 1114111 || (cp >= 55296 && cp <= 57343) { cp = 65533; } sh28_terminal_scalar(t, cp); } return;
        }
        t.utf_left = 0; sh28_terminal_scalar(t, 65533);
    }
    if b == 27 { t.state = 1; return; }
    if b == 13 { t.x = 0; t.pending_wrap = false; return; }
    if b == 10 || b == 11 || b == 12 { sh28_linefeed(t); return; }
    if b == 8 { if t.x > 0 { t.x = t.x - 1; } t.pending_wrap = false; return; }
    if b == 9 { t.x = (t.x / 8 + 1) * 8; if t.x >= t.columns { t.x = t.columns - 1; } return; }
    if b < 32 || b == 127 { return; }
    if b < 128 { sh28_terminal_scalar(t, cast(usize, b)); return; }
    if b >= 194 && b < 224 { t.utf = cast(usize, b - 192); t.utf_left = 1; t.utf_min = 128; return; }
    if b >= 224 && b < 240 { t.utf = cast(usize, b - 224); t.utf_left = 2; t.utf_min = 2048; return; }
    if b >= 240 && b < 245 { t.utf = cast(usize, b - 240); t.utf_left = 3; t.utf_min = 65536; return; }
    sh28_terminal_scalar(t, 65533);
}
unsafe void sh28_terminal_feed(ref Sh28Terminal t, text value) {
    usize i = 0; while i < text.byte_length(value) { sh28_terminal_byte(t, sh28_byte(value, i)); i = i + 1; }
    t.generation = t.generation + 1;
}
unsafe void sh28_terminal_finish(ref Sh28Terminal t) {
    if t.utf_left>0 {t.utf_left=0;sh28_terminal_scalar(t,65533);}
    t.state=0;sh28_alternate(t,false);t.wrap=true;t.cursor_visible=true;t.pending_wrap=false;t.line_drawing=false;
    t.fg=sh28_default_fg();t.bg=sh28_default_bg();t.style=0;t.top=0;t.bottom=t.rows-1;
    sh28_clear(t.replies);t.generation=t.generation+1;
}
unsafe void sh28_terminal_text(ref Sh28Terminal t, ref Sh28Bytes output) {
    sh28_clear(output); usize y = 0; while y < t.rows {
        usize end = t.columns; while end > 0 && memory.load_usize(sh28_visible_cell(t, end - 1, y)) == 32 { end = end - 1; }
        usize x = 0; while x < end { usize cp = memory.load_usize(sh28_visible_cell(t, x, y)); if cp != 0 { sh28_utf8(output, cp & 2097151); if cp >> 21 != 0 { sh28_utf8(output, cp >> 21); } } x = x + 1; }
        if y + 1 < t.rows { sh28_put(output, "\r\n"); } y = y + 1;
    }
}

