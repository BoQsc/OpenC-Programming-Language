import system.io;
import system.memory;
import system.process;
import system.text;

unsafe void sh29_gui_layout(ref Sh28Host h,ref Sh28Gui g) {if g.design!=null {sh32_layout(h,g);}}
unsafe void sh29_gui_links(ref Sh28Host h, ref Sh28Gui g, text contents) {
    sh28_os(h, 34, g.terminal, 388, 0, 0, 0, 0); g.reference_link_count = 0; g.reference_link_selection = ~cast(usize, 0);
    usize at = 0;
    while at + 3 < text.byte_length(contents) && g.reference_link_count < 512 {
        if byte_at_or_zero(contents, at) == 91 && byte_at_or_zero(contents, at + 1) == 91 {
            usize end = at + 2; while end + 1 < text.byte_length(contents) && byte_at_or_zero(contents, end) != 93 { end = end + 1; }
            if end + 1 < text.byte_length(contents) && byte_at_or_zero(contents, end + 1) == 93 {
                usize topic = sh34_topic_find(g,project_slice(contents, at + 2, end - at - 2)); bool duplicate = false; usize i = 0;
                while i < g.reference_link_count { if memory.load_usize(g.reference_links + i * 8) == topic { duplicate = true; } i = i + 1; }
                if topic < 4096 && !duplicate {
                    text entry = sh34_topic_row(g,topic); Sh28Bytes label = sh28_bytes(4096); sh28_put(label, "Go to: "); sh28_put(label, sh29_field(entry, 1)); sh28_put(label, " ["); sh28_put(label, sh29_field(entry, 0)); sh28_put(label, "]");
                    Sh28Bytes wide = sh28_wide(sh28_view(label)); sh28_os(h, 34, g.terminal, 384, 0, sh28_address(wide.data), 0, 0); sh28_free(wide); sh28_free(label);
                    memory.store_usize(g.reference_links + g.reference_link_count * 8, topic); g.reference_link_count = g.reference_link_count + 1;
                } at = end + 1;
            }
        } at = at + 1;
    }
}
unsafe void sh29_gui_show(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, usize topic, bool remember) {
    text entry = sh34_topic_row(g,topic);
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
    sh34_reference_begin(h,g);ref Sh32Reference style=sh32_state(g);style.format_ready=false;sh28_gui_text(h, g.editor, sh28_view(g.edit_text)); sh32_format(h,w,g); sh28_os(h, 34, g.editor, 177, 0, 0, 0, 0);
    usize offset = sh29_offset(sh29_field(entry, 4));
    if offset > 0 && offset < text.byte_length(contents) {
        usize unit = sh28_gui_unit_at(w.document, offset);
        sh28_os(h, 34, g.editor, 177, unit, unit, 0, 0); sh28_os(h, 34, g.editor, 183, 0, 0, 0, 0);
    }
    sh29_gui_links(h, g, contents);
    sh28_gui_text(h, g.status_window, "Ready");
    usize selected = ~cast(usize, 0); usize map_at = 0;
    while map_at < g.topic_count { if memory.load_usize(g.topic_map + map_at * 8) == topic { selected = map_at; } map_at = map_at + 1; }
    sh28_os(h, 34, g.browser, 390, selected, 0, 0, 0); g.browser_selection = selected;
    Sh28Bytes title = sh28_bytes(4096); sh28_put(title, "OpenC reference - "); sh28_put(title, sh29_field(entry, 1)); sh28_gui_text(h, g.window, sh28_view(title)); sh28_free(title);
    if remember {
        if g.reference_count > 0 && memory.load_usize(g.reference_history + g.reference_at * 8) == topic { sh32_navigation(h,w,g);sh34_reference_end(h,g,false); return; }
        if g.reference_count > 0 { g.reference_count = g.reference_at + 1; }
        if g.reference_count == 64 {
            usize i = 1; while i < 64 { memory.store_usize(g.reference_history + (i - 1) * 8, memory.load_usize(g.reference_history + i * 8)); i = i + 1; } g.reference_count = 63;
        }
        memory.store_usize(g.reference_history + g.reference_count * 8, topic); g.reference_at = g.reference_count; g.reference_count = g.reference_count + 1;
    }
    sh32_navigation(h,w,g);sh34_reference_end(h,g,false);
}
unsafe void sh29_gui_filter(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, text query) {
    sh34_reference_begin(h,g);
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
    g.browser_selection = ~cast(usize, 0);
    if g.topic_count > 0 {
        sh28_os(h, 34, g.browser, 390, 0, 0, 0, 0); g.browser_selection = 0;
        sh29_gui_show(h, w, g, memory.load_usize(g.topic_map), true);
    } else {
        sh29_gui_links(h, g, "");
        sh28_set(w.document.body,"No matching topics. Try a module name, API name, diagnostic ID, or a shorter search.");ref Sh32Reference style=sh32_state(g);style.format_ready=false;sh28_gui_text(h, g.editor,sh28_view(w.document.body));sh32_format(h,w,g);
        sh28_gui_text(h, g.status_window, "No matching reference topics"); sh28_set(w.document.path, "");
        sh32_navigation(h,w,g);
    }
    sh34_reference_end(h,g,false);
}
unsafe void sh29_gui_action(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, usize action) {
    if action == 0 { sh28_gui_text(h, g.command, ""); sh29_gui_filter(h, w, g, ""); return; }
    if action == 1 && g.reference_count > 0 && g.reference_at > 0 { g.reference_at = g.reference_at - 1; sh29_gui_show(h, w, g, memory.load_usize(g.reference_history + g.reference_at * 8), false); return; }
    if action == 2 && g.reference_at + 1 < g.reference_count { g.reference_at = g.reference_at + 1; sh29_gui_show(h, w, g, memory.load_usize(g.reference_history + g.reference_at * 8), false); return; }
    if action == 5 {
        sh28_gui_get_text(h, g.command, g.terminal_text);
        if !g.terminal_text.ok || g.terminal_text.length > 1024 { sh28_gui_text(h, g.status_window, "Search is limited to 1024 UTF-8 bytes"); return; }
        text query = sh28_view(g.terminal_text); usize topic = sh34_topic_find(g,query);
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
        if g.design!=null {
            ref Sh31Design design=*reinterpret(ptr Sh31Design,g.design);ref Sh32Reference state=sh32_state(g);ptr byte order=memory.alloc(120);
            memory.store_usize(order,g.command);memory.store_usize(order+8,g.browser);memory.store_usize(order+16,g.editor);memory.store_usize(order+24,g.terminal);memory.store_usize(order+32,design.project_header);memory.store_usize(order+40,design.project_menu);memory.store_usize(order+48,state.page_header);memory.store_usize(order+56,state.close);memory.store_usize(order+64,design.vertical_split);memory.store_usize(order+72,design.horizontal_split);
            memory.store_usize(order+80,memory.load_usize(g.buttons));memory.store_usize(order+88,memory.load_usize(g.buttons+8));memory.store_usize(order+96,memory.load_usize(g.buttons+16));memory.store_usize(order+104,memory.load_usize(g.buttons+40));memory.store_usize(order+112,memory.load_usize(g.buttons+56));
            usize current=14;usize index=0;while index<15 {if memory.load_usize(order+index*8)==target {current=index;}index=index+1;}
            usize step=1;if (sh28_os(h,45,16,0,0,0,0,0)&32768)!=0 {step=14;}usize attempts=0;while attempts<15 {current=(current+step)%15;usize candidate=memory.load_usize(order+current*8);if (sh28_os(h,142,candidate,4294967280,0,0,0,0)&134217728)==0 {sh28_os(h,43,candidate,0,0,0,0,0);break;}attempts=attempts+1;}memory.free(order);return true;
        }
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
        pending_close=false,closing=false,open_requests=sh28_bytes(0),profile_token=0,
        tooltips=0,tooltip_texts=null,tooltip_flags=0,tooltip_dpi=0,tooltip_tab_mode=0,editor_input_due=0,editor_sync_limit=0,startup_held=false,startup_presented=false,geometry_pending=false};
    sh28_workbench_zero(g.buttons, 128); sh28_workbench_zero(g.reference_history, 512);
    ptr byte context = memory.alloc(24); memory.store_usize(context, sh28_address(reinterpret(ptr byte, &h)));
    memory.store_usize(context + 8, sh28_address(reinterpret(ptr byte, &w))); memory.store_usize(context + 16, sh28_address(reinterpret(ptr byte, &g)));
    g.window = sh28_gui_top(h, context);
    g.startup_held=sh34_startup_hold(h,g);
    g.editor = sh28_gui_create(h, "RICHEDIT50W", "", 1352730692, g.window, 200);
    g.command = sh28_gui_create(h, "EDIT", "", 1350631552, g.window, 202);
    g.browser = sh28_gui_create(h, "LISTBOX", "", 1352728913, g.window, 203);
    g.terminal = sh28_gui_create(h, "LISTBOX", "", 1352728913, g.window, 201);
    g.status_window = sh28_gui_create(h, "STATIC", "Offline reference", 1342177280, g.window, 204);
    g.command_label = sh28_gui_create(h, "STATIC", "Search / topic:", 1342177280, g.window, 205);
    g.guide = sh28_gui_create(h, "STATIC", "Enter searches; Ctrl+F search; F1 index. Related topic links below each page. Examples open as editor tabs.", 1342177280, g.window, 206);
    usize i = 0; while i < 5 {
        usize action = i; text caption = "Index (F1)";
        if i == 1 { caption = "Back"; } if i == 2 { caption = "Forward"; }
        if i == 3 { action = 5; caption = "Search / Go"; } if i == 4 { action = 7; caption = "Open example"; }
        memory.store_usize(g.buttons + action * 8, sh28_gui_create(h, "BUTTON", caption, 1342242816, g.window, 100 + action)); i = i + 1;
    }
    bool initialized = g.startup_held && g.window != 0 && g.editor != 0 && g.command != 0 && g.browser != 0 && g.terminal != 0 && g.status_window != 0 && g.guide != 0 && g.command_label != 0;
    i = 0; while i < 5 { usize action = i; if i == 3 { action = 5; } if i == 4 { action = 7; } if memory.load_usize(g.buttons + action * 8) == 0 { initialized = false; } i = i + 1; }
    if initialized && !sh32_init(h,w,g) {initialized=false;}
    if initialized && !sh36_scene_init(h,g) {initialized=false;}
    if initialized && !sh31_tooltips_init(h,g) {initialized=false;}
    sh28_os(h, 34, g.editor, 197, 1048576, 0, 0, 0); sh28_os(h, 34, g.editor, 207, 1, 0, 0, 0);
    sh28_os(h, 34, g.command, 197, 1024, 0, 0, 0);
    if initialized {
        sh29_gui_filter(h, w, g, "");
        if text.byte_length(initial_topic) > 0 { sh28_gui_text(h, g.command, initial_topic); sh29_gui_action(h, w, g, 5); }
        sh29_gui_layout(h, g); sh28_os(h, 40, g.window, 5, 0, 0, 0, 0); sh31_frame_theme(h,g);sh36_redraw(h,g,1413);sh28_os(h, 43, g.command, 0, 0, 0, 0, 0);
        if !sh34_startup_present(h,g) {initialized=false;w.quit=true;io.error("Could not present the initialized reference\n");}
    } else { w.quit = true; io.error("error[OPENC-DOCS]: could not create reference controls\n"); }
    while !w.quit && sh28_os(h, 42, g.window, 0, 0, 0, 0, 0) != 0 {
        usize messages = 0;usize pump_start=sh28_os(h,27,0,0,0,0,0,0);
        while messages < 128 && sh28_os(h,27,0,0,0,0,0,0)-pump_start<8 && sh28_os(h, 31, sh28_address(g.message), 0, 0, 0, 1, 0) != 0 {
            usize target = memory.load_usize(g.message); usize message = sh28_read32(g.message, 8); usize key = memory.load_usize(g.message + 16);
            bool consumed = false;
            sh31_tooltips_event(h,g,message);
            if message == 256 || message == 258 || message == 260 { consumed = sh29_gui_key(h, w, g, target, message, key); }
            if message == 16 || (message == 274 && (key & 65520) == 61536) { w.quit = true; consumed = true; }
            if !consumed { sh28_os(h, 32, sh28_address(g.message), 0, 0, 0, 0, 0); sh28_os(h, 33, sh28_address(g.message), 0, 0, 0, 0, 0); }
            messages = messages + 1;
        }
        usize selection = sh28_os(h, 34, g.browser, 392, 0, 0, 0, 0);
        if selection < g.topic_count && selection != g.browser_selection { g.browser_selection = selection; sh29_gui_show(h, w, g, memory.load_usize(g.topic_map + selection * 8), true); }
        usize linked = sh28_os(h, 34, g.terminal, 392, 0, 0, 0, 0);
        if linked < g.reference_link_count && linked != g.reference_link_selection { g.reference_link_selection = linked; sh29_gui_show(h, w, g, memory.load_usize(g.reference_links + linked * 8), true); }
        if g.design!=null {ref Sh32Reference state=sh32_state(g);if state.request_pending {state.request_pending=false;sh28_gui_text(h,g.command,sh28_view(state.request));sh29_gui_action(h,w,g,5);sh28_clear(state.request);}if state.pending<4096 {usize pending=state.pending;state.pending=4096;sh29_gui_show(h,w,g,pending,true);}sh31_theme_tick(h,w,g);sh31_scrollbars_tick(h,g);}
        sh29_gui_layout(h, g);sh31_tooltips_tick(h,g); sh28_os(h, 90, 0, 0, 16, 1279, 4, 0);
    }
    sh31_tooltips_free(h,g);sh28_os(h, 41, g.window, 0, 0, 0, 0, 0); sh32_free(h,g);
    memory.free(context); memory.free(g.topic_map); memory.free(g.reference_history); memory.free(g.reference_links); sh28_free(g.edit_text); sh28_free(g.terminal_text); sh28_free(g.reveal_path); memory.free(g.buttons); memory.free(g.message);
    sh28_free(g.open_requests);sh28_workbench_free(h, w); sh28_host_free(h); if !initialized { return 1; } return 0;
}
