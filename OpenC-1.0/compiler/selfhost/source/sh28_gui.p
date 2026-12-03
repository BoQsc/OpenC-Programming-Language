import system.memory;
import system.io;
import system.path;
import system.process;
import system.text;

// Registered native Win32 host with system EDIT/RichEdit/LISTBOX controls.
// The callback owns close/toolbar/DPI messages; the polled loop owns shared
// model updates. There is no HTML/WebView or mutable process-global state.
struct Sh28Gui {
    usize window; usize editor; usize terminal; usize command; usize browser; usize status_window;
    usize command_label;
    ptr byte buttons; ptr byte message; Sh28Bytes edit_text; Sh28Bytes terminal_text;
    usize width; usize height; usize dpi; usize font; usize revision;
    usize terminal_generation; usize browser_selection; usize high_surrogate;
    bool editor_valid;
}
unsafe usize sh28_gui_create(ref Sh28Host h, text kind, text title, usize style, usize parent, usize id) {
    Sh28Bytes class_name = sh28_wide(kind); Sh28Bytes caption = sh28_wide(title);
    usize handle = sh28_os12(h, 30, 0, sh28_address(class_name.data), sh28_address(caption.data), style, 40, 40, 1100, 760, parent, id, 0, 0);
    sh28_free(class_name); sh28_free(caption); return handle;
}
unsafe void sh28_gui_text(ref Sh28Host h, usize handle, text value) {
    Sh28Bytes wide = sh28_wide(value); sh28_os(h, 35, handle, sh28_address(wide.data), 0, 0, 0, 0); sh28_free(wide);
}
unsafe void sh28_gui_get_text(ref Sh28Host h, usize handle, ref Sh28Bytes output) {
    usize length = sh28_os(h, 37, handle, 0, 0, 0, 0, 0);
    if length > output.capacity { sh28_clear(output); output.ok = false; return; }
    ptr byte data = memory.alloc((length + 1) * 2); scope memory.free(data); sh28_workbench_zero(data, (length + 1) * 2);
    usize got = sh28_os(h, 36, handle, sh28_address(data), length + 1, 0, 0, 0); sh28_from_wide(output, data, got);
}
unsafe usize sh28_gui_confirm(ref Sh28Host h, ref Sh28Gui g, text question, usize flags) {
    Sh28Bytes wide = sh28_wide(question); Sh28Bytes title = sh28_wide("OpenC workbench");
    usize result = sh28_os(h, 46, g.window, sh28_address(wide.data), sh28_address(title.data), flags, 0, 0);
    sh28_free(wide); sh28_free(title); return result;
}
unsafe bool sh28_gui_discard(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if g.editor_valid && !sh28_dirty(w.document) { return true; }
    return sh28_gui_confirm(h, g, "Discard unsaved source changes?", 292) == 6;
}
unsafe bool sh28_gui_file_dialog(ref Sh28Host h, ref Sh28Gui g, bool save, ref Sh28Bytes destination) {
    ptr byte structure = memory.alloc(152); ptr byte file_name = memory.alloc(65536);
    scope memory.free(structure); scope memory.free(file_name); sh28_workbench_zero(structure, 152); sh28_workbench_zero(file_name, 65536);
    Sh28Bytes initial = sh28_wide(sh28_view(destination)); if initial.length < 65536 { sh28_workbench_copy(file_name, initial.data, initial.length); } sh28_free(initial);
    sh28_u32(structure, 0, 152); memory.store_usize(structure + 8, g.window);
    memory.store_usize(structure + 48, sh28_address(file_name)); sh28_u32(structure, 56, 32768);
    usize flags = 524800; if save { flags = flags | 2; } else { flags = flags | 4096; }
    sh28_u32(structure, 96, flags);
    usize api = 50; if save { api = 51; }
    if sh28_os(h, api, sh28_address(structure), 0, 0, 0, 0, 0) == 0 { return false; }
    sh28_from_wide(destination, file_name, 32768); return destination.ok;
}
unsafe usize sh28_gui_font(ref Sh28Host h, usize dpi) {
    Sh28Bytes face = sh28_wide("Consolas"); sh28_workbench_zero(h.args, 128);
    memory.store_usize(h.args, 4294967296 - (16 * dpi / 96));
    memory.store_usize(h.args + 32, 400); memory.store_usize(h.args + 64, 1);
    memory.store_usize(h.args + 88, 5); memory.store_usize(h.args + 96, 49);
    memory.store_usize(h.args + 104, sh28_address(face.data));
    usize font = sh28_platform_call(memory.load_usize(h.api + 60 * 8), h.args, 14); sh28_free(face); return font;
}
unsafe void sh28_gui_layout(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    sh28_os(h, 39, g.window, sh28_address(h.scratch), 0, 0, 0, 0);
    usize width = sh28_read32(h.scratch, 8); usize height = sh28_read32(h.scratch, 12);
    usize dpi = sh28_os(h, 48, g.window, 0, 0, 0, 0, 0); if dpi == 0 { dpi = 96; }
    if width == g.width && height == g.height && dpi == g.dpi { return; }
    g.width = width; g.height = height;
    if dpi != g.dpi {
        usize old = g.font; g.font = sh28_gui_font(h, dpi); g.dpi = dpi;
        sh28_os(h, 34, g.editor, 48, g.font, 1, 0, 0); sh28_os(h, 34, g.terminal, 48, g.font, 1, 0, 0); sh28_os(h, 34, g.command, 48, g.font, 1, 0, 0);
        if old != 0 { sh28_os(h, 61, old, 0, 0, 0, 0, 0); }
    }
    usize toolbar = 32 * dpi / 96; usize bottom = 52 * dpi / 96; usize sidebar = 180 * dpi / 96;
    if width < sidebar + 160 || height < toolbar + bottom + 120 { return; }
    usize editor_height = (height - toolbar - bottom) * 2 / 3; usize term_height = height - toolbar - bottom - editor_height;
    usize i = 0; while i < 10 {
        usize button = memory.load_usize(g.buttons + i * 8);
        sh28_os(h, 38, button, i * width / 10, 0, width / 10, toolbar, 1); i = i + 1;
    }
    sh28_os(h, 38, g.browser, 0, toolbar, sidebar, height - toolbar - bottom, 1);
    sh28_os(h, 38, g.editor, sidebar, toolbar, width - sidebar, editor_height, 1);
    sh28_os(h, 38, g.terminal, sidebar, toolbar + editor_height, width - sidebar, term_height, 1);
    sh28_os(h, 38, g.command_label, 0, height - bottom, sidebar, bottom / 2, 1);
    sh28_os(h, 38, g.command, sidebar, height - bottom, width - sidebar, bottom / 2, 1);
    sh28_os(h, 38, g.status_window, 0, height - bottom / 2, width, bottom / 2, 1);
    usize cols = (width - sidebar) / (8 * dpi / 96); usize rows = term_height / (19 * dpi / 96);
    if cols > 240 { cols = 240; } if rows > 100 { rows = 100; } if cols < 1 { cols = 1; } if rows < 1 { rows = 1; }
    sh28_terminal_resize(w.terminal, cols, rows); sh28_child_resize(h, w.program, cols, rows);
    g.terminal_generation = 0;
}
unsafe void sh28_gui_sync_editor(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if sh28_os(h, 34, g.editor, 184, 0, 0, 0, 0) == 0 { return; }
    sh28_gui_get_text(h, g.editor, g.edit_text);
    if !g.edit_text.ok { g.editor_valid = false; sh28_status(w, "Source limit exceeded; shorten the native edit buffer before saving"); return; }
    // Native edit uses CRLF. Normalize to the shared UTF-8/LF document.
    usize read = 0; usize written = 0;
    while read < g.edit_text.length { byte b = *(g.edit_text.data + read); if b != cast(byte, 13) { *(g.edit_text.data + written) = b; written = written + 1; } read = read + 1; } g.edit_text.length = written;
    usize start = 0; usize old_n = w.document.body.length; usize new_n = g.edit_text.length;
    while start < old_n && start < new_n && *(w.document.body.data + start) == *(g.edit_text.data + start) { start = start + 1; }
    if start < old_n || start < new_n {
        while start > 0 && start < new_n && cast(u8, *(g.edit_text.data + start)) >= 128 && cast(u8, *(g.edit_text.data + start)) < 192 { start = start - 1; }
        usize old_end = old_n; usize new_end = new_n;
        while old_end > start && new_end > start && *(w.document.body.data + old_end - 1) == *(g.edit_text.data + new_end - 1) { old_end = old_end - 1; new_end = new_end - 1; }
        while new_end < new_n && cast(u8, *(g.edit_text.data + new_end)) >= 128 && cast(u8, *(g.edit_text.data + new_end)) < 192 { new_end = new_end + 1; old_end = old_end + 1; }
        if !sh28_edit(w.document, start, old_end - start, text.from_utf8(g.edit_text.data + start, new_end - start)) {
            g.editor_valid = false; sh28_status(w, "Source exceeds 1 MiB; shorten it before saving"); return;
        }
        w.revision = w.revision + 1;
    }
    sh28_os(h, 34, g.editor, 185, 0, 0, 0, 0);
    g.editor_valid = true;
}
unsafe usize sh28_gui_unit_at(ref Sh28Document doc, usize byte_offset) {
    usize i = 0; usize units = 0;
    while i < byte_offset && i < doc.body.length {
        u8 b = cast(u8, *(doc.body.data + i)); if b == 10 { units = units + 1; }
        if b >= 240 { units = units + 2; } else { units = units + 1; } i = sh28_next(sh28_view(doc.body), i);
    } return units;
}
unsafe void sh28_gui_show_editor(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    sh28_clear(g.edit_text); usize i = 0;
    while i < w.document.body.length { u8 b = cast(u8, *(w.document.body.data + i)); if b == 10 { sh28_octet(g.edit_text, 13); } sh28_octet(g.edit_text, b); i = i + 1; }
    sh28_gui_text(h, g.editor, sh28_view(g.edit_text)); sh28_os(h, 34, g.editor, 185, 0, 0, 0, 0);
    sh28_os(h, 34, g.editor, 177, sh28_gui_unit_at(w.document, w.document.cursor), sh28_gui_unit_at(w.document, w.document.anchor), 0, 0);
    sh28_os(h, 34, g.editor, 183, 0, 0, 0, 0);
    g.editor_valid = true;
}
unsafe void sh28_gui_browser_fill(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    sh28_os(h, 34, g.browser, 388, 0, 0, 0, 0); // LB_RESETCONTENT
    usize start = 0; usize i = 0; while i <= w.browser.length {
        if i == w.browser.length || *(w.browser.data + i) == cast(byte, 10) {
            if i > start { Sh28Bytes wide = sh28_wide(text.from_utf8(w.browser.data + start, i - start)); sh28_os(h, 34, g.browser, 384, 0, sh28_address(wide.data), 0, 0); sh28_free(wide); } start = i + 1;
        } i = i + 1;
    } g.browser_selection = ~cast(usize, 0);
}
unsafe void sh28_gui_action(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, usize action) {
    sh28_gui_sync_editor(h, w, g);
    if !g.editor_valid && (action == 2 || action == 6 || action == 7 || action == 8) { return; }
    if action == 0 { if sh28_gui_discard(h, w, g) { sh28_new(w.document); sh28_gui_show_editor(h, w, g); } }
    if action == 1 {
        if sh28_gui_discard(h, w, g) { Sh28Bytes name = sh28_bytes(32768); if sh28_gui_file_dialog(h, g, false, name) { sh28_workbench_open(h, w, sh28_view(name)); sh28_gui_show_editor(h, w, g); } sh28_free(name); }
    }
    if action == 2 {
        if w.document.path.length > 0 { sh28_workbench_save(w, sh28_view(w.document.path)); }
        else { Sh28Bytes name = sh28_bytes(32768); if sh28_gui_file_dialog(h, g, true, name) { sh28_workbench_save(w, sh28_view(name)); } sh28_free(name); }
    }
    if action == 3 { sh28_undo(w.document, false); sh28_gui_show_editor(h, w, g); }
    if action == 4 { sh28_undo(w.document, true); sh28_gui_show_editor(h, w, g); }
    if action == 5 { sh28_gui_text(h, g.command, ":find "); sh28_os(h, 43, g.command, 0, 0, 0, 0, 0); sh28_os(h, 34, g.command, 177, 6, 6, 0, 0); }
    if action == 6 || action == 7 { if w.document.path.length == 0 { sh28_gui_action(h, w, g, 2); } if w.document.path.length != 0 { sh28_workbench_build(h, w, action == 7); } }
    if action == 8 { sh28_workbench_evaluate(h, w, sh28_view(w.document.body)); }
    if action == 9 { sh28_workbench_cancel(h, w); }
    w.revision = w.revision + 1;
}
unsafe void sh28_gui_clipboard_input(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if sh28_os(h, 62, g.window, 0, 0, 0, 0, 0) == 0 { return; }
    usize data = sh28_os(h, 63, 13, 0, 0, 0, 0, 0); // CF_UNICODETEXT
    usize locked = sh28_os(h, 65, data, 0, 0, 0, 0, 0);
    if locked != 0 {
        usize units = sh28_os(h, 82, data, 0, 0, 0, 0, 0) / 2; if units > 131072 { units = 131072; }
        Sh28Bytes input = sh28_bytes(262144); sh28_from_wide(input, sh28_pointer(locked), units);
        if !input.ok || !sh28_child_input(w.program, sh28_view(input)) { sh28_status(w, "Program input queue full"); }
        sh28_free(input); sh28_os(h, 66, data, 0, 0, 0, 0, 0);
    }
    sh28_os(h, 64, 0, 0, 0, 0, 0, 0);
}
unsafe bool sh28_gui_key(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, usize target, usize message, usize key) {
    bool control = (sh28_os(h, 45, 17, 0, 0, 0, 0, 0) & 32768) != 0;
    bool shift = (sh28_os(h, 45, 16, 0, 0, 0, 0, 0) & 32768) != 0;
    if message == 256 {
        if control && key==9 {
            usize pane=0;if target==g.terminal {pane=1;}if target==g.command {pane=2;}if target==g.browser {pane=3;}
            if shift {pane=(pane+3)%4;}else {pane=(pane+1)%4;}
            usize next=g.editor;if pane==1 {next=g.terminal;}if pane==2 {next=g.command;}if pane==3 {next=g.browser;}
            sh28_os(h,43,next,0,0,0,0,0);return true;
        }
        if target==g.browser && key==8 {
            Sh28Bytes full=sh28_absolute_path(h,sh28_view(w.project));
            while full.length>3 && (sh28_byte(sh28_view(full),full.length-1)==92 || sh28_byte(sh28_view(full),full.length-1)==47) {full.length=full.length-1;}
            Sh28Bytes parent=sh28_bytes(32768);sh28_parent_directory(parent,sh28_view(full));
            if parent.length>0 {sh28_browser(h,w,sh28_view(parent));sh28_gui_browser_fill(h,w,g);}sh28_free(parent);sh28_free(full);return true;
        }
        if target == g.terminal && shift && (key == 33 || key == 34) { sh28_terminal_page(w.terminal, key == 33); return true; }
        if key == 112 { sh28_workbench_help(w); return true; }
        if key == 113 { usize focus = g.terminal; if target == g.terminal { focus = g.editor; } sh28_os(h, 43, focus, 0, 0, 0, 0, 0); return true; }
        if key == 114 { sh28_gui_action(h, w, g, 5); return true; }
        if key == 115 { sh28_diagnostic_next(h,w); sh28_gui_show_editor(h, w, g); sh28_os(h,43,g.editor,0,0,0,0,0);return true; }
        if key == 116 { sh28_gui_action(h, w, g, 7); return true; }
        if key == 117 { sh28_gui_action(h, w, g, 8); return true; }
        if key == 118 { sh28_gui_action(h, w, g, 6); return true; }
        if key == 119 { sh28_gui_action(h, w, g, 9); return true; }
        if control {
            if key == 78 { sh28_gui_action(h, w, g, 0); return true; }
            if key == 79 { sh28_gui_action(h, w, g, 1); return true; }
            if key == 83 { sh28_gui_action(h, w, g, 2); return true; }
            if key == 90 { sh28_gui_action(h, w, g, 3); return true; }
            if key == 89 { sh28_gui_action(h, w, g, 4); return true; }
            if key == 70 { sh28_gui_action(h, w, g, 5); return true; }
            if key == 82 || key == 80 { sh28_os(h, 43, g.command, 0, 0, 0, 0, 0); return true; }
            if key == 81 { if sh28_gui_discard(h, w, g) { w.quit = true; } return true; }
        }
        if target == g.command && key == 13 {
            sh28_gui_get_text(h, g.command, g.edit_text);
            bool editor_focus=sh28_prefix(sh28_view(g.edit_text),":open ") || sh28_prefix(sh28_view(g.edit_text),":find ") || sh28_prefix(sh28_view(g.edit_text),":newproject ") || sh28_view(g.edit_text)==":discard";
            if g.edit_text.ok { sh28_workbench_command(h, w, sh28_view(g.edit_text)); }
            sh28_gui_text(h, g.command, ""); sh28_gui_show_editor(h, w, g); sh28_gui_browser_fill(h, w, g);
            if editor_focus {sh28_os(h,43,g.editor,0,0,0,0,0);}return true;
        }
        if target == g.terminal {
            if control && key == 86 { sh28_gui_clipboard_input(h, w, g); return true; }
            Sh28Bytes input = sh28_bytes(16);
            if key == 37 { sh28_put(input, "\u{1b}[D"); } if key == 38 { sh28_put(input, "\u{1b}[A"); }
            if key == 39 { sh28_put(input, "\u{1b}[C"); } if key == 40 { sh28_put(input, "\u{1b}[B"); }
            if key == 36 { sh28_put(input, "\u{1b}[H"); } if key == 35 { sh28_put(input, "\u{1b}[F"); }
            if key == 46 { sh28_put(input, "\u{1b}[3~"); }
            bool consumed = input.length > 0; if consumed { sh28_child_input(w.program, sh28_view(input)); } sh28_free(input); if consumed { return true; }
        }
    }
    if message == 258 && target == g.terminal {
        if key == 3 {
            sh28_os(h, 34, g.terminal, 1076, 0, sh28_address(h.scratch), 0, 0); // EM_EXGETSEL
            if sh28_read32(h.scratch, 0) != sh28_read32(h.scratch, 4) { return false; }
        }
        if key >= 55296 && key <= 56319 { g.high_surrogate = key; return true; }
        usize cp = key; if key >= 56320 && key <= 57343 && g.high_surrogate != 0 { cp = 65536 + (g.high_surrogate - 55296) * 1024 + key - 56320; } g.high_surrogate = 0;
        Sh28Bytes input = sh28_bytes(8); sh28_utf8(input, cp); if !sh28_child_input(w.program, sh28_view(input)) { sh28_status(w, "Program input unavailable or full"); } sh28_free(input); return true;
    }
    return false;
}
unsafe i32 sh28_gui_command() {
    Sh28Host h = sh28_host(); sh28_os(h, 47, ~cast(usize, 3), 0, 0, 0, 0, 0); // per-monitor V2
    Sh28Workbench w = sh28_workbench();
    Sh28Gui g = Sh28Gui{window = 0, editor = 0, terminal = 0, command = 0, browser = 0, status_window = 0, command_label = 0,
        buttons = memory.alloc(80), message = memory.alloc(48), edit_text = sh28_bytes(2097154), terminal_text = sh28_bytes(262144),
        width = 0, height = 0, dpi = 0, font = 0, revision = 0, terminal_generation = 0, browser_selection = ~cast(usize, 0), high_surrogate = 0, editor_valid = true};
    ptr byte callback_context = memory.alloc(24);
    memory.store_usize(callback_context, sh28_address(reinterpret(ptr byte, &h)));
    memory.store_usize(callback_context + 8, sh28_address(reinterpret(ptr byte, &w)));
    memory.store_usize(callback_context + 16, sh28_address(reinterpret(ptr byte, &g)));
    g.window = sh28_gui_top(h, callback_context);
    // CHILD|VISIBLE|BORDER|scrollbars|TABSTOP plus MULTILINE,
    // AUTOHSCROLL|AUTOVSCROLL|NOHIDESEL|WANTRETURN. ES_NUMBER would
    // silently reject ordinary typed source while still allowing paste.
    g.editor = sh28_gui_create(h, "EDIT", "", 1353781700, g.window, 200);
    g.terminal = sh28_gui_create(h, "RICHEDIT50W", "", 1353775300, g.window, 201);
    g.command = sh28_gui_create(h, "EDIT", "", 1350631552, g.window, 202);
    g.command_label = sh28_gui_create(h, "STATIC", "REPL / command (Ctrl+R):", 1342177280, g.window, 205);
    g.browser = sh28_gui_create(h, "LISTBOX", "", 1352728833, g.window, 203);
    g.status_window = sh28_gui_create(h, "STATIC", "Ctrl+R REPL; :browse directory; F1 Help", 1342177280, g.window, 204);
    sh28_os(h, 34, g.terminal, 1091, 0, sh28_rgb_windows(sh28_default_bg()), 0, 0);
    Sh28Bytes cue = sh28_wide("REPL expression or :command (Ctrl+R; :help for shortcuts)");
    sh28_os(h, 34, g.command, 5377, 1, sh28_address(cue.data), 0, 0); sh28_free(cue);
    usize i = 0; while i < 10 {
        text name = "New"; if i == 1 { name = "Open"; } if i == 2 { name = "Save"; } if i == 3 { name = "Undo"; } if i == 4 { name = "Redo"; }
        if i == 5 { name = "Find"; } if i == 6 { name = "Build"; } if i == 7 { name = "Run"; } if i == 8 { name = "Evaluate"; } if i == 9 { name = "Cancel"; }
        memory.store_usize(g.buttons + i * 8, sh28_gui_create(h, "BUTTON", name, 1342242816, g.window, 100 + i)); i = i + 1;
    }
    bool initialized=g.window!=0 && g.editor!=0 && g.terminal!=0 && g.command!=0 && g.browser!=0;
    if !initialized {
        io.error("OpenC could not create the native workbench controls\n");
        sh28_status(w, "Native controls could not be created"); w.quit = true;
    }
    sh28_os(h, 34, g.editor, 197, 1048576, 0, 0, 0); sh28_os(h, 34, g.command, 197, 65536, 0, 0, 0);
    if process.argument_count() > 1 { sh28_workbench_open(h, w, process.argument(1)); }
    sh28_browser(h, w, process.current_directory()); sh28_gui_browser_fill(h, w, g); sh28_gui_show_editor(h, w, g);
    sh28_gui_layout(h, w, g); sh28_os(h, 40, g.window, 5, 0, 0, 0, 0); sh28_os(h, 43, g.editor, 0, 0, 0, 0, 0);
    while !w.quit && sh28_os(h, 42, g.window, 0, 0, 0, 0, 0) != 0 {
        usize messages = 0;
        while messages < 128 && sh28_os(h, 31, sh28_address(g.message), 0, 0, 0, 1, 0) != 0 {
            usize target = memory.load_usize(g.message); usize message = sh28_read32(g.message, 8); usize key = memory.load_usize(g.message + 16);
            bool consumed = false;
            if message == 522 && target == g.terminal { sh28_terminal_page(w.terminal, (key >> 16 & 32768) == 0); consumed = true; }
            if message == 256 || message == 258 { consumed = sh28_gui_key(h, w, g, target, message, key); }
            if message == 16 || (message == 274 && (key & 65520) == 61536) {
                consumed = true; sh28_gui_sync_editor(h, w, g); if sh28_gui_discard(h, w, g) { w.quit = true; }
            }
            if !consumed { sh28_os(h, 32, sh28_address(g.message), 0, 0, 0, 0, 0); sh28_os(h, 33, sh28_address(g.message), 0, 0, 0, 0, 0); }
            messages = messages + 1;
        }
        sh28_gui_sync_editor(h, w, g); sh28_workbench_tick(h, w); sh28_gui_layout(h, w, g);
        if w.focus==1 {sh28_os(h,43,g.terminal,0,0,0,0,0);w.focus=0;}
        if g.terminal_generation != w.terminal.generation { sh28_gui_terminal_render(h, w, g); g.terminal_generation = w.terminal.generation; }
        if g.revision != w.revision {
            sh28_gui_text(h, g.status_window, sh28_view(w.notice));
            Sh28Bytes title = sh28_bytes(32832); sh28_put(title, "OpenC - "); sh28_put(title, sh28_view(w.document.path)); if sh28_dirty(w.document) { sh28_put(title, " *"); }
            sh28_gui_text(h, g.window, sh28_view(title)); sh28_free(title); g.revision = w.revision;
        }
        sh28_gui_browser_tick(h, w, g);
        // Wake immediately for posted keys and cross-thread native control
        // messages; the timeout still services worker pipes without polling.
        sh28_os(h, 90, 0, 0, 8, 1279, 4, 0);
    }
    sh28_os(h, 41, g.window, 0, 0, 0, 0, 0); if g.font != 0 { sh28_os(h, 61, g.font, 0, 0, 0, 0, 0); }
    memory.free(callback_context); sh28_workbench_free(h, w); sh28_free(g.edit_text); sh28_free(g.terminal_text); memory.free(g.buttons); memory.free(g.message); sh28_host_free(h);
    if !initialized {return 1;}return 0;
}

