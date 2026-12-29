import system.memory;
import system.path;
import system.text;

unsafe usize sh28_rgb_windows(usize rgb) { return ((rgb & 255) << 16) | (rgb & 65280) | ((rgb >> 16) & 255); }
unsafe void sh28_gui_terminal_render(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    sh28_gui_terminal_render_grid(h,w.terminal,g);
}
unsafe void sh28_gui_terminal_render_grid(ref Sh28Host h, ref Sh28Terminal terminal, ref Sh28Gui g) {
    // RichEdit text comes only from the terminal grid; raw escape sequences
    // (including OSC clipboard strings) are never sent to the native control.
    sh28_terminal_text(terminal,g.terminal_text);
    sh28_os(h, 34, g.terminal, 11, 0, 0, 0, 0); // WM_SETREDRAW
    sh28_gui_text(h, g.terminal, sh28_view(g.terminal_text));
    ptr byte format = memory.alloc(128); scope memory.free(format); sh28_workbench_zero(format, 128);
    ptr byte range = memory.alloc(8); scope memory.free(range);
    sh28_u32(format, 0, 116); sh28_u32(format, 4, 1140850691); // COLOR|BACKCOLOR|BOLD|UNDERLINE
    usize position = 0; usize y = 0;
    while y < terminal.rows {
        usize end = terminal.columns;
        while end > 0 && memory.load_usize(sh28_visible_cell(terminal, end - 1, y)) == 32 { end = end - 1; }
        usize x = 0; while x < end {
            usize start = position; usize attr = memory.load_usize(sh28_visible_cell(terminal, x, y) + 8);
            while x < end && memory.load_usize(sh28_visible_cell(terminal, x, y) + 8) == attr {
                usize cp = memory.load_usize(sh28_visible_cell(terminal, x, y));
                if cp != 0 { if (cp & 2097151) >= 65536 { position = position + 2; } else { position = position + 1; } if cp >> 21 != 0 { position = position + 1; } }
                x = x + 1;
            }
            usize fg = attr & 16777215; usize bg = (attr >> 24) & 16777215; usize style = attr >> 48;
            if (style & 4) != 0 { usize swap = fg; fg = bg; bg = swap; }
            sh28_u32(format, 20, sh28_rgb_windows(fg)); sh28_u32(format, 96, sh28_rgb_windows(bg));
            usize effects = 0; if (style & 1) != 0 { effects = 1; } if (style & 2) != 0 { effects = effects | 4; } sh28_u32(format, 8, effects);
            sh28_u32(range, 0, start); sh28_u32(range, 4, position);
            sh28_os(h, 34, g.terminal, 1079, 0, sh28_address(range), 0, 0);
            sh28_os(h, 34, g.terminal, 1092, 1, sh28_address(format), 0, 0);
        }
        if y + 1 < terminal.rows { position = position + 1; } y = y + 1;
    }
    sh28_u32(range, 0, position); sh28_u32(range, 4, position); sh28_os(h, 34, g.terminal, 1079, 0, sh28_address(range), 0, 0);
    // The shared terminal already selected its logical viewport. RichEdit
    // selection/formatting can scroll this serialized grid to the final
    // caret; display the grid from its origin without changing selection.
    sh28_u32(range, 0, 0); sh28_u32(range, 4, 0);
    sh28_os(h, 34, g.terminal, 1246, 0, sh28_address(range), 0, 0); // EM_SETSCROLLPOS (0,0)
    sh28_os(h, 34, g.terminal, 11, 1, 0, 0, 0);
    sh28_os(h, 73, g.terminal, 0, 0, 0, 0, 0); // InvalidateRect
}
unsafe void sh28_gui_browser_tick(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if sh28_os(h, 44, 0, 0, 0, 0, 0, 0) != g.browser { return; }
    usize selection = sh28_os(h, 34, g.browser, 392, 0, 0, 0, 0);
    if selection == ~cast(usize, 0) || cast(u32, selection) == 4294967295 || selection == g.browser_selection { return; }
    g.browser_selection = selection; usize index = 0; usize start = 0; usize i = 0;
    while i <= w.browser.length {
        if i == w.browser.length || *(w.browser.data + i) == cast(byte, 10) {
            if index == selection && i > start + 4 {
                text name = text.from_utf8(w.browser.data + start + 4, i - start - 4);
                Sh28Bytes full = sh28_bytes(32768); sh28_put(full, sh28_view(w.project)); sh28_put(full, "\\"); sh28_put(full, name);
                if *(w.browser.data + start) == cast(byte, 91) { sh28_browser(h, w, sh28_view(full)); sh28_gui_browser_fill(h, w, g); }
                else { sh28_workbench_open(h, w, sh28_view(full)); }
                sh28_free(full); return;
            }
            index = index + 1; start = i + 1;
        } i = i + 1;
    }
}
