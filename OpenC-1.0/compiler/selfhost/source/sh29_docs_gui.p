import system.io;
import system.memory;
import system.process;
import system.text;

// The reader has its own process, read-only controls and navigation state.
// It shares only the native host/callback infrastructure with the editor.
unsafe void sh29_gui_layout(ref Sh28Host h, ref Sh28Gui g) {
    sh28_os(h, 39, g.window, sh28_address(h.scratch), 0, 0, 0, 0);
    usize width = sh28_read32(h.scratch, 8); usize height = sh28_read32(h.scratch, 12);
    usize dpi = sh28_os(h, 48, g.window, 0, 0, 0, 0, 0); if dpi == 0 { dpi = 96; }
    if g.width == width && g.height == height && g.dpi == dpi { return; }
    g.width = width; g.height = height;
    if dpi != g.dpi {
        usize old = g.font; g.font = sh28_gui_font(h, dpi); g.dpi = dpi;
        sh28_os(h, 34, g.editor, 48, g.font, 1, 0, 0); sh28_os(h, 34, g.command, 48, g.font, 1, 0, 0); sh28_os(h, 34, g.browser, 48, g.font, 1, 0, 0);
        sh28_os(h, 34, g.terminal, 48, g.font, 1, 0, 0);
        if old != 0 { sh28_os(h, 61, old, 0, 0, 0, 0, 0); }
    }
    usize bar = 32 * dpi / 96; usize help = 24 * dpi / 96; usize sidebar = 290 * dpi / 96;
    if width < sidebar + 160 || height < 4 * bar { return; }
    usize i = 0; while i < 5 {
        usize action = i; if i == 3 { action = 5; } if i == 4 { action = 7; }
        sh28_os(h, 38, memory.load_usize(g.buttons + action * 8), i * width / 5, 0, (i + 1) * width / 5 - i * width / 5, bar, 1); i = i + 1;
    }
    sh28_os(h, 38, g.command_label, 0, bar + 3, 110 * dpi / 96, bar - 3, 1);
    sh28_os(h, 38, g.command, 110 * dpi / 96, bar, width - 110 * dpi / 96, bar, 1);
    sh28_os(h, 38, g.guide, 0, 2 * bar, width, help, 1);
    usize top = 2 * bar + help; usize bottom = 24 * dpi / 96;
    sh28_os(h, 38, g.browser, 0, top, sidebar, height - top - bottom, 1);
    usize links_height = (height - top - bottom) / 5;
    sh28_os(h, 38, g.editor, sidebar, top, width - sidebar, height - top - bottom - links_height, 1);
    sh28_os(h, 38, g.terminal, sidebar, height - bottom - links_height, width - sidebar, links_height, 1);
    sh28_os(h, 38, g.status_window, 0, height - bottom, width, bottom, 1);
}
unsafe void sh29_gui_links(ref Sh28Host h, ref Sh28Gui g, text contents) {
    sh28_os(h, 34, g.terminal, 388, 0, 0, 0, 0); g.reference_link_count = 0; g.reference_link_selection = ~cast(usize, 0);
    usize at = 0;
    while at + 3 < text.byte_length(contents) && g.reference_link_count < 512 {
        if byte_at_or_zero(contents, at) == 91 && byte_at_or_zero(contents, at + 1) == 91 {
            usize end = at + 2; while end + 1 < text.byte_length(contents) && byte_at_or_zero(contents, end) != 93 { end = end + 1; }
            if end + 1 < text.byte_length(contents) && byte_at_or_zero(contents, end + 1) == 93 {
                usize topic = sh29_topic(project_slice(contents, at + 2, end - at - 2)); bool duplicate = false; usize i = 0;
                while i < g.reference_link_count { if memory.load_usize(g.reference_links + i * 8) == topic { duplicate = true; } i = i + 1; }
                if topic < 4096 && !duplicate {
                    text entry = sh29_line(sh29_index(), topic); Sh28Bytes label = sh28_bytes(4096); sh28_put(label, "Go to: "); sh28_put(label, sh29_field(entry, 1)); sh28_put(label, " ["); sh28_put(label, sh29_field(entry, 0)); sh28_put(label, "]");
                    Sh28Bytes wide = sh28_wide(sh28_view(label)); sh28_os(h, 34, g.terminal, 384, 0, sh28_address(wide.data), 0, 0); sh28_free(wide); sh28_free(label);
                    memory.store_usize(g.reference_links + g.reference_link_count * 8, topic); g.reference_link_count = g.reference_link_count + 1;
                } at = end + 1;
            }
        } at = at + 1;
    }
}
unsafe void sh29_gui_show(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, usize topic, bool remember) {
    text entry = sh29_line(sh29_index(), topic);
    if text.byte_length(entry) == 0 { sh28_gui_text(h, g.status_window, "Unknown topic. Enter a topic ID or search text."); return; }
    text contents = sh29_resource(sh29_field(entry, 2));
    if text.byte_length(contents) == 0 { sh28_gui_text(h, g.status_window, "Reference resource could not be verified."); return; }
    sh28_set(w.document.path, sh29_field(entry, 0));
    sh28_set(w.document.body, contents);
    sh28_clear(g.edit_text); usize at = 0;
    while at < text.byte_length(contents) {
        u8 b = byte_at_or_zero(contents, at); if b == 10 { sh28_octet(g.edit_text, 13); } sh28_octet(g.edit_text, b); at = at + 1;
    }
    if !g.edit_text.ok { sh28_gui_text(h, g.status_window, "Reference page exceeds display limit."); return; }
    sh28_gui_text(h, g.editor, sh28_view(g.edit_text)); sh28_os(h, 34, g.editor, 177, 0, 0, 0, 0);
    usize offset = sh29_offset(sh29_field(entry, 4));
    if offset > 0 && offset < text.byte_length(contents) {
        usize unit = sh28_gui_unit_at(w.document, offset);usize scan=0;while scan<offset {if byte_at_or_zero(contents,scan)==10 {unit=unit+1;}scan=scan+1;}
        sh28_os(h, 34, g.editor, 177, unit, unit, 0, 0); sh28_os(h, 34, g.editor, 183, 0, 0, 0, 0);
    }
    sh29_gui_links(h, g, contents);
    sh28_gui_text(h, g.status_window, sh29_field(entry, 1));
    usize selected = ~cast(usize, 0); usize map_at = 0;
    while map_at < g.topic_count { if memory.load_usize(g.topic_map + map_at * 8) == topic { selected = map_at; } map_at = map_at + 1; }
    sh28_os(h, 34, g.browser, 390, selected, 0, 0, 0); g.browser_selection = selected;
    Sh28Bytes title = sh28_bytes(4096); sh28_put(title, "OpenC reference - "); sh28_put(title, sh29_field(entry, 1)); sh28_gui_text(h, g.window, sh28_view(title)); sh28_free(title);
    if remember {
        if g.reference_count > 0 && memory.load_usize(g.reference_history + g.reference_at * 8) == topic { return; }
        if g.reference_count > 0 { g.reference_count = g.reference_at + 1; }
        if g.reference_count == 64 {
            usize i = 1; while i < 64 { memory.store_usize(g.reference_history + (i - 1) * 8, memory.load_usize(g.reference_history + i * 8)); i = i + 1; } g.reference_count = 63;
        }
        memory.store_usize(g.reference_history + g.reference_count * 8, topic); g.reference_at = g.reference_count; g.reference_count = g.reference_count + 1;
    }
}
unsafe void sh29_gui_filter(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, text query) {
    sh28_os(h,34,g.browser,11,0,0,0,0);
    sh28_os(h, 34, g.browser, 388, 0, 0, 0, 0); g.topic_count = 0;
    text index = sh29_index(); usize row = 0; usize at = 0;
    while row < 4096 && at < text.byte_length(index) {
        text entry = sh29_next_line(index, at); if text.byte_length(entry) == 0 { break; }
        if sh29_match(entry, query) {
            Sh28Bytes label = sh28_bytes(4096); sh28_put(label, sh29_field(entry, 0)); sh28_put(label, "  "); sh28_put(label, sh29_field(entry, 1));
            Sh28Bytes wide = sh28_wide(sh28_view(label)); sh28_os(h, 34, g.browser, 384, 0, sh28_address(wide.data), 0, 0); sh28_free(wide); sh28_free(label);
            memory.store_usize(g.topic_map + g.topic_count * 8, row); g.topic_count = g.topic_count + 1;
        } row = row + 1;
    }
    sh28_os(h,34,g.browser,11,1,0,0,0);sh28_os(h,73,g.browser,0,1,0,0,0);
    g.browser_selection = ~cast(usize, 0);
    if g.topic_count > 0 {
        sh28_os(h, 34, g.browser, 390, 0, 0, 0, 0); g.browser_selection = 0;
        sh29_gui_show(h, w, g, memory.load_usize(g.topic_map), true);
    } else {
        sh29_gui_links(h, g, "");
        sh28_gui_text(h, g.editor, "No matching topics. Try a module name, API name, diagnostic ID, or a shorter search.");
        sh28_gui_text(h, g.status_window, "No matching reference topics"); sh28_set(w.document.path, "");
    }
}
unsafe void sh29_gui_action(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, usize action) {
    if action == 0 { sh28_gui_text(h, g.command, ""); sh29_gui_filter(h, w, g, ""); return; }
    if action == 1 && g.reference_count > 0 && g.reference_at > 0 { g.reference_at = g.reference_at - 1; sh29_gui_show(h, w, g, memory.load_usize(g.reference_history + g.reference_at * 8), false); return; }
    if action == 2 && g.reference_at + 1 < g.reference_count { g.reference_at = g.reference_at + 1; sh29_gui_show(h, w, g, memory.load_usize(g.reference_history + g.reference_at * 8), false); return; }
    if action == 5 {
        sh28_gui_get_text(h, g.command, g.terminal_text);
        if !g.terminal_text.ok || g.terminal_text.length > 1024 { sh28_gui_text(h, g.status_window, "Search is limited to 1024 UTF-8 bytes"); return; }
        text query = sh28_view(g.terminal_text); usize topic = sh29_topic(query);
        if text.byte_length(query) > 0 && topic < 4096 { sh29_gui_show(h, w, g, topic, true); }
        else { sh29_gui_filter(h, w, g, query); } return;
    }
    if action == 7 {
        text id = sh28_view(w.document.path);
        if sh28_prefix(id, "example.") { id = project_slice(id, 8, text.byte_length(id) - 8); }
        if !sh29_open_example(h, id, false) { sh28_gui_text(h, g.status_window, "Select an example topic first. Opening creates a separate editable copy."); }
        else { sh28_gui_text(h, g.status_window, "Example copy opened in an editor tab. Select its tab and click Run when ready."); }
    }
}
unsafe bool sh29_gui_key(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, usize target, usize message, usize key) {
    if message != 256 && message != 260 { return false; }
    bool control = (sh28_os(h, 45, 17, 0, 0, 0, 0, 0) & 32768) != 0;
    bool alt = (sh28_os(h, 45, 18, 0, 0, 0, 0, 0) & 32768) != 0;
    if key == 27 { w.quit = true; return true; }
    if key == 112 { sh29_gui_action(h, w, g, 0); return true; }
    if control && (key == 70 || key == 76) { sh28_os(h, 43, g.command, 0, 0, 0, 0, 0); sh28_os(h, 34, g.command, 177, 0, ~cast(usize, 0), 0, 0); return true; }
    if alt && key == 37 { sh29_gui_action(h, w, g, 1); return true; }
    if alt && key == 39 { sh29_gui_action(h, w, g, 2); return true; }
    if target == g.command && key == 13 { sh29_gui_action(h, w, g, 5); return true; }
    if key == 9 {
        usize next = g.command; if target == g.command { next = g.browser; } if target == g.browser { next = g.editor; } if target == g.editor { next = g.terminal; }
        sh28_os(h, 43, next, 0, 0, 0, 0, 0); return true;
    }
    return false;
}
unsafe i32 sh29_gui_reference(text initial_topic) {
    if text.byte_length(sh29_index()) == 0 { io.error("error[OPENC-DOCS]: reference unavailable\n"); return 1; }
    Sh28Host h = sh28_host(); sh28_os(h, 47, ~cast(usize, 3), 0, 0, 0, 0, 0);
    Sh28Workbench w = sh28_workbench();
    Sh28Gui g = Sh28Gui{window = 0, editor = 0, terminal = 0, command = 0, browser = 0, status_window = 0, command_label = 0, guide = 0, status_separator = 0, design = null,
        buttons = memory.alloc(128), message = memory.alloc(48), edit_text = sh28_bytes(2097154), terminal_text = sh28_bytes(4096),
        width = 0, height = 0, dpi = 0, font = 0, revision = 0, terminal_generation = 0, browser_selection = ~cast(usize, 0), high_surrogate = 0, editor_valid = true, showing_diagnostics = false, association_check = 0, association_enabled = false,
        reveal_path = sh28_bytes(0), reveal_started = 0, reveal_next = 0, reveal_pending = false, reveal_generation = 0, reveal_selected_at = 0,
        reference = true, topic_map = memory.alloc(32768), topic_count = 0, reference_history = memory.alloc(512), reference_count = 0, reference_at = 0,
        reference_links = memory.alloc(4096), reference_link_count = 0, reference_link_selection = ~cast(usize, 0),
        host=reinterpret(ptr byte,&h),tabs=0,close_tab=0,output_label=0,tab_data=null,tab_count=0,tab_active=0,tab_serial=0,pending_tab=~cast(usize,0),
        pending_close=false,closing=false,open_requests=sh28_bytes(0),profile_token=0};
    sh28_workbench_zero(g.buttons, 128); sh28_workbench_zero(g.reference_history, 512);
    ptr byte context = memory.alloc(24); memory.store_usize(context, sh28_address(reinterpret(ptr byte, &h)));
    memory.store_usize(context + 8, sh28_address(reinterpret(ptr byte, &w))); memory.store_usize(context + 16, sh28_address(reinterpret(ptr byte, &g)));
    g.window = sh28_gui_top(h, context);
    g.editor = sh28_gui_create(h, "EDIT", "", 1353783748, g.window, 200);
    g.command = sh28_gui_create(h, "EDIT", "", 1350631552, g.window, 202);
    g.browser = sh28_gui_create(h, "LISTBOX", "", 1352728833, g.window, 203);
    g.terminal = sh28_gui_create(h, "LISTBOX", "", 1352728833, g.window, 201);
    g.status_window = sh28_gui_create(h, "STATIC", "Offline reference", 1342177280, g.window, 204);
    g.command_label = sh28_gui_create(h, "STATIC", "Search / topic:", 1342177280, g.window, 205);
    g.guide = sh28_gui_create(h, "STATIC", "Enter searches; Ctrl+F search; F1 index. Related topic links below each page. Examples open as editor tabs.", 1342177280, g.window, 206);
    usize i = 0; while i < 5 {
        usize action = i; text caption = "Index (F1)";
        if i == 1 { caption = "Back"; } if i == 2 { caption = "Forward"; }
        if i == 3 { action = 5; caption = "Search / Go"; } if i == 4 { action = 7; caption = "Open example"; }
        memory.store_usize(g.buttons + action * 8, sh28_gui_create(h, "BUTTON", caption, 1342242816, g.window, 100 + action)); i = i + 1;
    }
    bool initialized = g.window != 0 && g.editor != 0 && g.command != 0 && g.browser != 0 && g.terminal != 0 && g.status_window != 0 && g.guide != 0 && g.command_label != 0;
    i = 0; while i < 5 { usize action = i; if i == 3 { action = 5; } if i == 4 { action = 7; } if memory.load_usize(g.buttons + action * 8) == 0 { initialized = false; } i = i + 1; }
    sh28_os(h, 34, g.editor, 197, 1048576, 0, 0, 0); sh28_os(h, 34, g.editor, 207, 1, 0, 0, 0);
    sh28_os(h, 34, g.command, 197, 1024, 0, 0, 0);
    if initialized {
        sh29_gui_filter(h, w, g, "");
        if text.byte_length(initial_topic) > 0 { sh28_gui_text(h, g.command, initial_topic); sh29_gui_action(h, w, g, 5); }
        sh29_gui_layout(h, g); sh28_os(h, 40, g.window, 5, 0, 0, 0, 0); sh28_os(h, 43, g.command, 0, 0, 0, 0, 0);
    } else { w.quit = true; io.error("error[OPENC-DOCS]: could not create reference controls\n"); }
    while !w.quit && sh28_os(h, 42, g.window, 0, 0, 0, 0, 0) != 0 {
        usize messages = 0;
        while messages < 128 && sh28_os(h, 31, sh28_address(g.message), 0, 0, 0, 1, 0) != 0 {
            usize target = memory.load_usize(g.message); usize message = sh28_read32(g.message, 8); usize key = memory.load_usize(g.message + 16);
            bool consumed = false;
            if message == 256 || message == 258 || message == 260 { consumed = sh29_gui_key(h, w, g, target, message, key); }
            if message == 16 || (message == 274 && (key & 65520) == 61536) { w.quit = true; consumed = true; }
            if !consumed { sh28_os(h, 32, sh28_address(g.message), 0, 0, 0, 0, 0); sh28_os(h, 33, sh28_address(g.message), 0, 0, 0, 0, 0); }
            messages = messages + 1;
        }
        usize selection = sh28_os(h, 34, g.browser, 392, 0, 0, 0, 0);
        if selection < g.topic_count && selection != g.browser_selection { g.browser_selection = selection; sh29_gui_show(h, w, g, memory.load_usize(g.topic_map + selection * 8), true); }
        usize linked = sh28_os(h, 34, g.terminal, 392, 0, 0, 0, 0);
        if linked < g.reference_link_count && linked != g.reference_link_selection { g.reference_link_selection = linked; sh29_gui_show(h, w, g, memory.load_usize(g.reference_links + linked * 8), true); }
        sh29_gui_layout(h, g); sh28_os(h, 90, 0, 0, 16, 1279, 4, 0);
    }
    sh28_os(h, 41, g.window, 0, 0, 0, 0, 0); if g.font != 0 { sh28_os(h, 61, g.font, 0, 0, 0, 0, 0); }
    memory.free(context); memory.free(g.topic_map); memory.free(g.reference_history); memory.free(g.reference_links); sh28_free(g.edit_text); sh28_free(g.terminal_text); sh28_free(g.reveal_path); memory.free(g.buttons); memory.free(g.message);
    sh28_free(g.open_requests);sh28_workbench_free(h, w); sh28_host_free(h); if !initialized { return 1; } return 0;
}
