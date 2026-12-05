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
    usize command_label; usize guide; usize status_separator; ptr byte design;
    ptr byte buttons; ptr byte message; Sh28Bytes edit_text; Sh28Bytes terminal_text;
    usize width; usize height; usize dpi; usize font; usize revision;
    usize terminal_generation; usize browser_selection; usize high_surrogate;
    bool editor_valid; bool showing_diagnostics;
    usize association_check; bool association_enabled;
    Sh28Bytes reveal_path; usize reveal_started; usize reveal_next; bool reveal_pending;
    usize reveal_generation; usize reveal_selected_at;
    bool reference; ptr byte topic_map; usize topic_count;
    ptr byte reference_history; usize reference_count; usize reference_at;
    ptr byte reference_links; usize reference_link_count; usize reference_link_selection;
    ptr byte host; usize tabs; usize close_tab; usize output_label; ptr byte tab_data;
    usize tab_count; usize tab_active; usize tab_serial; usize pending_tab;
    bool pending_close; bool closing; Sh28Bytes open_requests; usize profile_token;
    usize tooltips;ptr byte tooltip_texts;usize tooltip_flags;usize tooltip_dpi;usize tooltip_tab_mode;
    usize editor_input_due;usize editor_sync_limit;
    bool startup_held;bool startup_presented;
    bool geometry_pending;
}
unsafe usize sh28_gui_create(ref Sh28Host h, text kind, text title, usize style, usize parent, usize id) {
    if parent!=0 {style=style|cast(usize,67108864);}
    Sh28Bytes class_name = sh28_wide(kind); Sh28Bytes caption = sh28_wide(title);
    usize handle = sh28_os12(h, 30, 0, sh28_address(class_name.data), sh28_address(caption.data), style, 40, 40, 1100, 760, parent, id, 0, 0);
    sh28_free(class_name); sh28_free(caption); return handle;
}
unsafe void sh28_gui_text(ref Sh28Host h, usize handle, text value) {
    sh28_gui_text_message(h,handle,12,0,value);
}
unsafe void sh28_gui_text_message(ref Sh28Host host,usize handle,usize message,usize flags,text value) {
    usize length=text.byte_length(value);if length>2097154 {return;}Sh28Bytes input=sh28_bytes(length);sh28_put(input,value);scope sh28_free(input);
    usize units=0;if length>0 {units=sh28_os(host,204,65001,8,sh28_address(input.data),length,0,0);if units==0 {return;}}
    ptr byte wide=memory.alloc((units+1)*2);scope memory.free(wide);if units>0 && sh28_os(host,204,65001,8,sh28_address(input.data),length,sh28_address(wide),units)!=units {return;}*(wide+units*2)=cast(byte,0);*(wide+units*2+1)=cast(byte,0);sh28_os(host,34,handle,message,flags,sh28_address(wide),0,0);
}
unsafe bool sh28_gui_association_enabled() {
    return sh28_shell_is_enabled();
}
unsafe void sh28_gui_association_refresh(ref Sh28Host h, ref Sh28Gui g, bool force) {
    usize now=sh28_os(h,27,0,0,0,0,0,0);
    if !force && g.association_check!=0 && now-g.association_check<1000 {return;}
    bool enabled=sh28_gui_association_enabled();
    if force || enabled!=g.association_enabled {
        text caption="Enable .p opening";if enabled {caption="Disable .p opening";}
        sh28_gui_text(h,memory.load_usize(g.buttons+104),caption);
    }
    g.association_enabled=enabled;g.association_check=now;
}
unsafe void sh28_gui_get_text(ref Sh28Host h, usize handle, ref Sh28Bytes output) {
    usize length = sh28_os(h, 37, handle, 0, 0, 0, 0, 0);
    if length > output.capacity { sh28_clear(output); output.ok = false; return; }
    ptr byte data = memory.alloc((length + 1) * 2); scope memory.free(data); sh28_workbench_zero(data, (length + 1) * 2);
    usize got = sh28_os(h, 36, handle, sh28_address(data), length + 1, 0, 0, 0);sh28_clear(output);if got==0 {return;}
    usize needed=sh28_os12(h,203,65001,0,sh28_address(data),got,0,0,0,0,0,0,0,0);if needed==0 || needed>output.capacity {output.ok=false;return;}
    usize written=sh28_os12(h,203,65001,0,sh28_address(data),got,sh28_address(output.data),output.capacity,0,0,0,0,0,0);if written!=needed {output.ok=false;return;}output.length=written;*(output.data+written)=cast(byte,0);
}
unsafe usize sh28_gui_confirm(ref Sh28Host h, ref Sh28Gui g, text question, usize flags) {
    Sh28Bytes wide = sh28_wide(question); Sh28Bytes title = sh28_wide("OpenC workbench");
    usize result = sh28_os(h, 46, g.window, sh28_address(wide.data), sh28_address(title.data), flags, 0, 0);
    sh28_free(wide); sh28_free(title); return result;
}
unsafe bool sh28_gui_discard(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if g.tab_count>0 {return sh28_gui_tabs_confirm_all(h,w,g);}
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
unsafe usize sh28_gui_status_width(ref Sh28Host host, ref Sh28Workbench workbench, ref Sh28Gui gui) {
    Sh28Bytes caption=sh28_wide(sh28_view(workbench.notice));
    usize units=0;if caption.ok && caption.length>=2 {units=(caption.length-2)/2;}
    usize measured=units*8*gui.dpi/96;
    usize dc=sh28_os(host,114,gui.status_window,0,0,0,0,0);
    if dc!=0 {
        usize font=sh28_os(host,34,gui.status_window,49,0,0,0,0);usize previous=0;
        if font!=0 {previous=sh28_os(host,116,dc,font,0,0,0,0);}
        ptr byte extent=memory.alloc(8);sh28_workbench_zero(extent,8);
        if sh28_os(host,118,dc,sh28_address(caption.data),units,sh28_address(extent),0,0)!=0 {measured=sh28_read32(extent,0);}
        memory.free(extent);
        if previous!=0 && previous!=~cast(usize,0) {sh28_os(host,116,dc,previous,0,0,0,0);}
        sh28_os(host,115,gui.status_window,dc,0,0,0,0);
    }
    sh28_free(caption);
    return measured;
}
unsafe void sh28_gui_status_layout(ref Sh28Host host, ref Sh28Workbench workbench, ref Sh28Gui gui) {
    if gui.dpi==0 || gui.width==0 {return;}
    usize measured=sh28_gui_status_width(host,workbench,gui);
    usize padding=8*gui.dpi/96;usize first_width=measured+padding;
    if first_width>gui.width/2 {first_width=gui.width/2;}
    usize row_height=(52*gui.dpi/96)/2;usize top=gui.height-row_height;usize divider=2*gui.dpi/96;
    usize guide_left=first_width+divider+padding;
    if guide_left>=gui.width {return;}
    sh28_os(host,38,gui.status_window,0,top,first_width,row_height,1);
    sh28_os(host,38,gui.status_separator,first_width,top+padding/2,divider,row_height-padding,1);
    sh28_os(host,38,gui.guide,guide_left,top,gui.width-guide_left,row_height,1);
}
unsafe void sh28_gui_layout(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if g.design!=null {sh31_layout(h,w,g);}
}
unsafe void sh28_gui_sync_editor(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    g.editor_input_due=0;g.editor_sync_limit=0;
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
        bool lexical_safe=sh31_edit_safe(sh28_view(w.document.body),sh28_view(g.edit_text),start,old_end,new_end);
        if !sh28_edit(w.document, start, old_end - start, text.from_utf8(g.edit_text.data + start, new_end - start)) {
            g.editor_valid = false; sh28_status(w, "Source exceeds 1 MiB; shorten it before saving"); return;
        }
        if g.design!=null {ref Sh31Design design=*reinterpret(ptr Sh31Design,g.design);bool local=lexical_safe && (!design.syntax_edit || design.syntax_local);usize dirty_begin=start;usize dirty_end=new_end;
            if local && design.syntax_edit {usize previous_begin=design.syntax_edit_begin;usize previous_end=design.syntax_edit_end;
                if previous_begin>start {if previous_begin>=old_end {previous_begin=new_end+previous_begin-old_end;}else {previous_begin=start;}}
                if previous_end>=start {if previous_end>=old_end {previous_end=new_end+previous_end-old_end;}else {previous_end=new_end;}}
                if previous_begin<dirty_begin {dirty_begin=previous_begin;}if previous_end>dirty_end {dirty_end=previous_end;}
            }
            design.syntax_local=local;design.syntax_edit=true;design.syntax_edit_begin=dirty_begin;design.syntax_edit_end=dirty_end;if start<=design.syntax_checkpoint_byte {design.syntax_checkpoint_valid=false;}
        }
        w.revision = w.revision + 1;
    }
    sh28_os(h, 34, g.editor, 185, 0, 0, 0, 0);
    g.editor_valid = true;
}
unsafe void sh34_gui_sync_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    bool pending=gui.editor_input_due>0;if pending {usize now=sh28_os(host,27,0,0,0,0,0,0);if now<gui.editor_input_due && now<gui.editor_sync_limit {return;}}
    sh28_gui_sync_editor(host,workbench,gui);if pending && gui.design!=null {sh31_title(host,workbench,gui);}
}
unsafe usize sh28_gui_unit_at(ref Sh28Document doc, usize byte_offset) {
    return sh28_gui_text_units(sh28_view(doc.body),byte_offset);
}
unsafe usize sh28_gui_text_units(text source,usize byte_offset) {
    usize offset = 0; usize units = 0;
    while offset < byte_offset && offset < text.byte_length(source) {
        u8 character = sh28_byte(source,offset);
        if character >= 240 { units = units + 2; } else { units = units + 1; } offset = sh28_next(source, offset);
    } return units;
}
unsafe void sh28_gui_show_editor(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if g.editor_valid && g.edit_text.ok {
        usize first=0;usize old_end=g.edit_text.length;usize new_end=w.document.body.length;
        while first<old_end && first<new_end && *(g.edit_text.data+first)==*(w.document.body.data+first) {first=first+1;}
        if first<old_end || first<new_end {
            while first>0 && first<new_end && cast(u8,*(w.document.body.data+first))>=128 && cast(u8,*(w.document.body.data+first))<192 {first=first-1;}
            while old_end>first && new_end>first && *(g.edit_text.data+old_end-1)==*(w.document.body.data+new_end-1) {old_end=old_end-1;new_end=new_end-1;}
            while new_end<w.document.body.length && cast(u8,*(w.document.body.data+new_end))>=128 && cast(u8,*(w.document.body.data+new_end))<192 {new_end=new_end+1;old_end=old_end+1;}
            usize start_units=sh28_gui_text_units(sh28_view(g.edit_text),first);usize removed_units=sh28_gui_text_units(text.from_utf8(g.edit_text.data+first,old_end-first),old_end-first);
            sh28_os(h,34,g.editor,177,start_units,start_units+removed_units,0,0);sh28_gui_text_message(h,g.editor,194,0,text.from_utf8(w.document.body.data+first,new_end-first));
        }
    }else {sh28_gui_text(h,g.editor,sh28_view(w.document.body));}
    sh28_set(g.edit_text,sh28_view(w.document.body));sh28_os(h, 34, g.editor, 185, 0, 0, 0, 0);
    if g.design!=null {ref Sh31Design design=*reinterpret(ptr Sh31Design,g.design);design.syntax_checkpoint_valid=false;design.syntax_local=false;design.syntax_full=true;design.syntax_due=1;}
    sh28_os(h, 34, g.editor, 177, sh28_gui_unit_at(w.document, w.document.cursor), sh28_gui_unit_at(w.document, w.document.anchor), 0, 0);
    sh28_os(h, 34, g.editor, 183, 0, 0, 0, 0);
    g.editor_valid = true;
}
unsafe void sh28_gui_browser_fill(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if g.design!=null {sh31_tree_fill(h,w,g);return;}
    sh28_os(h, 34, g.browser, 388, 0, 0, 0, 0); // LB_RESETCONTENT
    usize start = 0; usize i = 0; while i <= w.browser.length {
        if i == w.browser.length || *(w.browser.data + i) == cast(byte, 10) {
            if i > start { Sh28Bytes wide = sh28_wide(text.from_utf8(w.browser.data + start, i - start)); sh28_os(h, 34, g.browser, 384, 0, sh28_address(wide.data), 0, 0); sh28_free(wide); } start = i + 1;
        } i = i + 1;
    } g.browser_selection = ~cast(usize, 0);
}
unsafe void sh28_gui_show_diagnostics(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    sh28_gui_text(h, g.terminal, sh28_view(w.diagnostics));
    // A previous terminal render leaves its caret at the end. Apply an
    // explicit readable color to the full retained diagnostic text.
    ptr byte format = memory.alloc(116); scope memory.free(format); sh28_workbench_zero(format, 116);
    sh28_u32(format, 0, 116); sh28_u32(format, 4, 1073741824);
    sh28_u32(format, 20, sh28_rgb_windows(sh28_default_fg()));
    sh28_os(h, 34, g.terminal, 1092, 4, sh28_address(format), 0, 0);
}
unsafe usize sh28_gui_symbol(usize library, text name) {
    usize address; status resolved = sh28_platform_symbol(library, name, out address);
    if resolved.ok { return address; } return 0;
}
unsafe bool sh28_gui_copy_path(ref Sh28Host h, ref Sh28Gui g, text path) {
    usize user; status user_loaded = sh28_platform_library_open("user32.dll", out user);
    if !user_loaded.ok { return false; }
    usize kernel; status kernel_loaded = sh28_platform_library_open("kernel32.dll", out kernel);
    if !kernel_loaded.ok { sh28_platform_library_close(user); return false; }
    usize allocate = sh28_gui_symbol(kernel, "GlobalAlloc"); usize release = sh28_gui_symbol(kernel, "GlobalFree");
    usize empty = sh28_gui_symbol(user, "EmptyClipboard"); usize put = sh28_gui_symbol(user, "SetClipboardData");
    bool copied = false;
    if allocate != 0 && release != 0 && empty != 0 && put != 0 {
        Sh28Bytes wide = sh28_wide(path);
        ptr byte args = memory.alloc(16);
        memory.store_usize(args, 2); memory.store_usize(args + 8, wide.length); // GMEM_MOVEABLE
        usize data = 0; if wide.ok { data = sh28_platform_call(allocate, args, 2); }
        if data != 0 {
            usize locked = sh28_os(h, 65, data, 0, 0, 0, 0, 0);
            if locked != 0 {
                sh28_workbench_copy(sh28_pointer(locked), wide.data, wide.length);
                sh28_os(h, 66, data, 0, 0, 0, 0, 0);
                if sh28_os(h, 62, g.window, 0, 0, 0, 0, 0) != 0 {
                    if sh28_platform_call(empty, args, 0) != 0 {
                        memory.store_usize(args, 13); memory.store_usize(args + 8, data); // CF_UNICODETEXT
                        copied = sh28_platform_call(put, args, 2) != 0;
                    }
                    sh28_os(h, 64, 0, 0, 0, 0, 0, 0);
                }
            }
            // Only successful SetClipboardData transfers ownership to Windows.
            if !copied { memory.store_usize(args, data); sh28_platform_call(release, args, 1); }
        }
        memory.free(args); sh28_free(wide);
    }
    sh28_platform_library_close(kernel); sh28_platform_library_close(user); return copied;
}
unsafe void sh28_gui_reveal_tick(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g) {
    if !g.reveal_pending || w.quit { return; }
    usize now = sh28_os(h, 27, 0, 0, 0, 0, 0, 0);
    if now - g.reveal_started >= 4000 {
        g.reveal_pending = false; sh28_status(w, "Could not select file in Explorer"); return;
    }
    if now < g.reveal_next { return; }
    g.reveal_next = now + 50;
    usize generation = g.reveal_generation;
    // Shell COM calls may reenter the window callback. Keep this pass's path
    // alive independently and never finish a request superseded during COM.
    Sh28Bytes path = sh28_bytes(g.reveal_path.length);
    sh28_set(path, sh28_view(g.reveal_path));
    bool selected = sh28_shell_view_select(sh28_view(path)); sh28_free(path);
    if generation != g.reveal_generation || !g.reveal_pending || w.quit { return; }
    if selected {
        usize confirmed = sh28_os(h, 27, 0, 0, 0, 0, 0, 0);
        if g.reveal_selected_at == 0 { g.reveal_selected_at = confirmed; }
        else if confirmed - g.reveal_selected_at >= 150 {
            g.reveal_pending = false; sh28_status(w, "Showing file in Explorer");
        }
    } else {
        g.reveal_selected_at = 0;
        if sh28_os(h, 27, 0, 0, 0, 0, 0, 0) - g.reveal_started >= 4000 {
            g.reveal_pending = false; sh28_status(w, "Could not select file in Explorer");
        }
    }
}
unsafe void sh28_gui_action(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Gui g, usize action) {
    if g.reference { sh29_gui_action(h, w, g, action); return; }
    if g.design!=null && action==8 {sh33_tools_menu(h,w,g);return;}
    usize reveal_generation = g.reveal_generation;
    if action == 11 || action == 15 {
        g.reveal_generation = g.reveal_generation + 1; reveal_generation = g.reveal_generation;
        g.reveal_pending = false;
    }
    sh28_gui_sync_editor(h, w, g);
    if !g.editor_valid && (action == 2 || action == 6 || action == 7 || action == 8 || action == 10) { return; }
    if action == 0 { sh28_gui_tab_new(h,w,g); }
    if action == 1 {
        Sh28Bytes name = sh28_bytes(32768); if sh28_gui_file_dialog(h, g, false, name) { sh28_workbench_open(h, w, sh28_view(name)); } sh28_free(name);
    }
    if action == 2 {
        if w.document.path.length > 0 { sh28_workbench_save(w, sh28_view(w.document.path)); }
        else { Sh28Bytes name = sh28_bytes(32768); if sh28_gui_file_dialog(h, g, true, name) { sh28_workbench_save(w, sh28_view(name)); } sh28_free(name); }
    }
    if action == 3 { sh28_undo(w.document, false); sh28_gui_show_editor(h, w, g); }
    if action == 4 { sh28_undo(w.document, true); sh28_gui_show_editor(h, w, g); }
    if action == 5 {if g.design!=null {sh31_find_open(h,g);}else {sh28_gui_text(h, g.command, ":find ");sh28_os(h,43,g.command,0,0,0,0,0);sh28_os(h,34,g.command,177,6,6,0,0);}}
    if g.design!=null && (action==6 || action==7) {sh31_panel_select(h,w,g,0);}
    if g.design!=null && action==8 {sh31_panel_select(h,w,g,1);}
    if action == 6 || action == 7 { if sh28_workbench_build(h, w, action == 7) { g.showing_diagnostics = false; g.terminal_generation = 0; } }
    if action == 8 { if sh28_workbench_evaluate(h, w, sh28_view(w.document.body)) { g.showing_diagnostics = false; g.terminal_generation = 0; } }
    if action == 9 { sh28_workbench_cancel(h, w); }
    if action == 10 { Sh28Bytes name = sh28_bytes(32768); if !sh28_workbench_is_scratch(w) { sh28_set(name, sh28_view(w.document.path)); } if sh28_gui_file_dialog(h, g, true, name) { sh28_workbench_save(w, sh28_view(name)); } sh28_free(name); }
    if action == 11 || action == 12 || action == 15 {
        if !g.editor_valid && w.document.path.length == 0 { return; }
        if sh28_workbench_location(h, w) {
            if action == 12 {
                if sh28_gui_copy_path(h, g, sh28_view(w.document.path)) { sh28_status(w, "File location copied to clipboard"); }
                else { sh28_status(w, "Could not copy file location; clipboard may be busy"); }
            } else {
                Sh28Bytes path = sh28_bytes(32768); sh28_set(path, sh28_view(w.document.path));
                bool opened = sh28_shell_reveal(sh28_view(path));
                if reveal_generation == g.reveal_generation && !w.quit {
                    if opened && sh28_set(g.reveal_path, sh28_view(path)) {
                        g.reveal_started = sh28_os(h, 27, 0, 0, 0, 0, 0, 0);
                        g.reveal_next = g.reveal_started; g.reveal_pending = true; g.reveal_selected_at = 0;
                        sh28_status(w, "Opening file in Explorer...");
                    } else { sh28_status(w, "Could not show file in Explorer"); }
                }
                sh28_free(path);
            }
        }
    }
    if action == 13 {
        // Execute the action shown to the user. An external association change
        // between polling and clicking must not invert the displayed action.
        if g.association_enabled {
            if sh28_shell_disable(process.executable_path()) {
                if !sh28_gui_association_enabled() {sh28_status(w,".p automatic opening with OpenC disabled");}
                else {sh28_status(w,"Windows still selects OpenC. Choose another handler in Windows Settings.");}
            } else {sh28_status(w,"Could not disable the OpenC association; existing defaults were preserved");}
        } else {
            if sh28_shell_enable(process.executable_path()) {
                if sh28_shell_is_default(process.executable_path()) { sh28_status(w, ".p files now open with OpenC automatically"); }
                else { sh28_status(w, "OpenC registered; Windows kept another default. Change it in Windows Settings."); }
            } else { sh28_status(w, "Could not register OpenC for .p files"); }
        }
        sh28_gui_association_refresh(h,g,true);
    }
    if action == 16 {
        if !sh32_reference_open(h,g,"") { sh28_status(w, "Could not open the offline reference"); }
    }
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
    if g.reference { return sh29_gui_key(h, w, g, target, message, key); }
    if g.design!=null && sh31_key(h,w,g,target,message,key) {return true;}
    bool control = (sh28_os(h, 45, 17, 0, 0, 0, 0, 0) & 32768) != 0;
    bool shift = (sh28_os(h, 45, 16, 0, 0, 0, 0, 0) & 32768) != 0;
    if message == 256 {
        if control && key==9 {
            usize next=(g.tab_active+1)%g.tab_count;if shift {next=(g.tab_active+g.tab_count-1)%g.tab_count;}
            sh28_gui_tab_select(h,w,g,next);return true;
        }
        if target==g.browser && key==8 {
            Sh28Bytes full=sh28_absolute_path(h,sh28_view(w.project));
            while full.length>3 && (sh28_byte(sh28_view(full),full.length-1)==92 || sh28_byte(sh28_view(full),full.length-1)==47) {full.length=full.length-1;}
            Sh28Bytes parent=sh28_bytes(32768);sh28_parent_directory(parent,sh28_view(full));
            if parent.length>0 {sh28_browser(h,w,sh28_view(parent));sh28_gui_browser_fill(h,w,g);}sh28_free(parent);sh28_free(full);return true;
        }
        if target == g.terminal && shift && (key == 33 || key == 34) { sh28_terminal_page(w.terminal, key == 33); return true; }
        if key == 112 { if !sh32_reference_open(h,g,"") { sh28_status(w, "Could not open the offline reference"); } return true; }
        if key == 113 { usize focus = g.terminal; if target == g.terminal { focus = g.editor; } sh28_os(h, 43, focus, 0, 0, 0, 0, 0); return true; }
        if key == 114 { sh28_gui_action(h, w, g, 5); return true; }
        if key == 115 { sh28_diagnostic_next(h,w); sh28_gui_show_editor(h, w, g); sh28_os(h,43,g.editor,0,0,0,0,0);return true; }
        if key == 116 { sh28_gui_action(h, w, g, 7); return true; }
        if key == 117 {if g.design!=null {sh31_panel_select(h,w,g,1);}else {sh28_gui_action(h,w,g,8);}return true;}
        if key == 118 { sh28_gui_action(h, w, g, 6); return true; }
        if key == 119 { sh28_gui_action(h, w, g, 9); return true; }
        if control {
            if key==87 {g.pending_close=true;return true;}
            if shift && key == 69 { sh28_gui_action(h, w, g, 11); return true; }
            if shift && key == 67 { sh28_gui_action(h, w, g, 12); return true; }
            if key == 78 { sh28_gui_action(h, w, g, 0); return true; }
            if key == 79 { sh28_gui_action(h, w, g, 1); return true; }
            if key == 83 { usize action = 2; if shift { action = 10; } sh28_gui_action(h, w, g, action); return true; }
            if key == 90 { sh28_gui_action(h, w, g, 3); return true; }
            if key == 89 { sh28_gui_action(h, w, g, 4); return true; }
            if key == 70 { sh28_gui_action(h, w, g, 5); return true; }
            if key == 82 || key == 80 {if g.design!=null {sh31_panel_select(h,w,g,1);}sh28_os(h,43,g.command,0,0,0,0,0);return true;}
            if key == 81 { if sh28_gui_discard(h, w, g) { w.quit = true; } return true; }
        }
        if target == g.command && key == 13 {
            sh28_gui_sync_editor(h,w,g);
            Sh28Bytes request_text=sh28_bytes(262144);sh28_gui_get_text(h,g.command,request_text);
            text request = sh28_view(request_text);
            if request == ":docs" || sh28_prefix(request, ":docs ") || sh28_prefix(request, ":search ") {
                text query = "";
                if sh28_prefix(request, ":docs ") { query = project_slice(request, 6, text.byte_length(request) - 6); }
                if sh28_prefix(request, ":search ") { query = project_slice(request, 8, text.byte_length(request) - 8); }
                if !sh32_reference_open(h,g,query) { sh28_status(w, "Could not open the offline reference"); }
                sh28_gui_text(h, g.command, ""); sh28_free(request_text);return true;
            }
            bool opening=sh28_prefix(request,":open ") || sh28_prefix(request,":newproject ");
            bool editor_focus=opening || sh28_prefix(request,":find ") || request==":discard";
            if request_text.ok {w.log_repl=g.design!=null;sh28_log(w,"\r\n> ");sh28_log_text(w,request);sh28_log(w,"\r\n");if g.design!=null && (request==":run" || request==":build") {w.log_repl=false;sh31_panel_select(h,w,g,0);}sh28_workbench_command(h, w, request);w.log_repl=false;}
            if w.building || w.evaluating || request == ":help" { g.showing_diagnostics = false; g.terminal_generation = 0; }
            sh28_gui_text(h, g.command, ""); if !opening {sh28_gui_show_editor(h,w,g);}sh28_gui_browser_fill(h,w,g);sh28_free(request_text);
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
    text initial_path = "";bool fresh=false;
    if process.argument_count()>1 && process.argument(0)=="gui" && process.argument(1)=="--new-window" {
        fresh=true;if process.argument_count()==3 {initial_path=process.argument(2);}
    }
    else if process.argument_count() > 1 { initial_path = process.argument(1); }
    else if process.argument_count() == 1 {
        text candidate = process.argument(0); usize length = text.byte_length(candidate);
        if length >= 2 && sh28_byte(candidate, length - 2) == 46 && (sh28_byte(candidate, length - 1) == 112 || sh28_byte(candidate, length - 1) == 80) { initial_path = candidate; }
    }
    return sh28_gui_start_command(initial_path,fresh);
}
unsafe usize sh28_gui_shell_begin() {
    // Shell actions can complete asynchronously after returning S_OK. Keep
    // this UI thread's STA alive until the window and message loop are gone;
    // nested action helpers must not tear down the apartment after each click.
    usize gui_ole;
    status gui_ole_opened = sh28_platform_library_open("ole32.dll", out gui_ole);
    if !gui_ole_opened.ok { return 0; }
    usize gui_com = sh28_shell_com_begin(gui_ole);
    if gui_com != 1 { sh28_platform_library_close(gui_ole); return 0; }
    return gui_ole;
}
unsafe void sh28_gui_shell_end(usize gui_ole) {
    if gui_ole == 0 { return; }
    sh28_shell_com_end(gui_ole, true); sh28_platform_library_close(gui_ole);
}
unsafe usize sh28_gui_shell_library() {
    usize library;
    status opened = sh28_platform_library_open("shell32.dll", out library);
    if !opened.ok { return 0; }
    return library;
}
unsafe i32 sh28_gui_open_command(text initial_path) {
    return sh28_gui_start_command(initial_path,false);
}
unsafe i32 sh28_gui_start_command(text initial_path,bool fresh) {
    Sh28Host h = sh28_host(); sh28_os(h, 47, ~cast(usize, 3), 0, 0, 0, 0, 0); // per-monitor V2
    sh28_gui_instance_api(h);Sh28Bytes absolute=sh28_bytes(32768);
    if sh28_prefix(initial_path,"@openc/") {sh28_set(absolute,initial_path);}
    else if text.byte_length(initial_path)>0 {sh28_free(absolute);absolute=sh28_absolute_path(h,initial_path);}
    if !absolute.ok {sh28_free(absolute);sh28_host_free(h);io.error("Could not resolve source file path\n");return 1;}
    Sh28GuiStart startup=sh28_gui_gate(h,sh28_view(absolute),fresh);usize profile=startup.profile;
    if startup.result!=0 {sh28_free(absolute);sh28_host_free(h);if startup.result<0 {io.error("Could not contact the OpenC editor; retry opening the file\n");return 1;}return 0;}
    usize gui_shell = sh28_gui_shell_library();
    scope sh28_platform_library_close(gui_shell);
    usize gui_ole = sh28_gui_shell_begin();
    scope sh28_gui_shell_end(gui_ole);
    Sh28Workbench w = sh28_workbench();
    Sh28Gui g = Sh28Gui{window = 0, editor = 0, terminal = 0, command = 0, browser = 0, status_window = 0, command_label = 0, guide = 0, status_separator = 0, design = null,
        buttons = memory.alloc(136), message = memory.alloc(48), edit_text = sh28_bytes(2097154), terminal_text = sh28_bytes(262144),
        width = 0, height = 0, dpi = 0, font = 0, revision = 0, terminal_generation = 0, browser_selection = ~cast(usize, 0), high_surrogate = 0, editor_valid = true, showing_diagnostics = false, association_check = 0, association_enabled = false,
        reveal_path = sh28_bytes(32768), reveal_started = 0, reveal_next = 0, reveal_pending = false, reveal_generation = 0, reveal_selected_at = 0,
        reference = false, topic_map = null, topic_count = 0, reference_history = null, reference_count = 0, reference_at = 0,
        reference_links = null, reference_link_count = 0, reference_link_selection = ~cast(usize, 0),
        host=reinterpret(ptr byte,&h),tabs=0,close_tab=0,output_label=0,tab_data=null,tab_count=0,tab_active=0,tab_serial=0,pending_tab=~cast(usize,0),
        pending_close=false,closing=false,open_requests=sh28_bytes(1048576),profile_token=profile,
        tooltips=0,tooltip_texts=null,tooltip_flags=0,tooltip_dpi=0,tooltip_tab_mode=0,editor_input_due=0,editor_sync_limit=0,startup_held=false,startup_presented=false,geometry_pending=false};
    ptr byte callback_context = memory.alloc(24);
    memory.store_usize(callback_context, sh28_address(reinterpret(ptr byte, &h)));
    memory.store_usize(callback_context + 8, sh28_address(reinterpret(ptr byte, &w)));
    memory.store_usize(callback_context + 16, sh28_address(reinterpret(ptr byte, &g)));
    g.window = sh28_gui_top(h, callback_context);
    g.startup_held=sh34_startup_hold(h,g);
    // CHILD|VISIBLE|BORDER|scrollbars|TABSTOP plus MULTILINE,
    // AUTOHSCROLL|AUTOVSCROLL|NOHIDESEL|WANTRETURN. ES_NUMBER would
    // silently reject ordinary typed source while still allowing paste.
    g.editor = sh28_gui_create(h, "RICHEDIT50W", "", 1345393092, g.window, 200);
    g.terminal = sh28_gui_create(h, "RICHEDIT50W", "", 1353775300, g.window, 201);
    g.command = sh28_gui_create(h, "EDIT", "", 1350631552, g.window, 202);
    g.command_label = sh28_gui_create(h, "STATIC", "REPL / command (Ctrl+R):", 1342177280, g.window, 205);
    g.browser = sh28_gui_create(h, "SysTreeView32", "", 1342242855, g.window, 203);
    g.status_window = sh28_gui_create(h, "STATIC", "Ctrl+R REPL; :browse directory; F1 Help", 1342193676, g.window, 204);
    g.guide = sh28_gui_create(h, "STATIC", "Write code, then click Run (F5). Saved automatically. Console shows output and errors below.", 1342193676, g.window, 206);
    g.status_separator=sh28_gui_create(h,"STATIC","",1342177297,g.window,210);
    sh28_u32(h.scratch,0,8);sh28_u32(h.scratch,4,8);sh28_os(h,96,sh28_address(h.scratch),0,0,0,0,0);
    g.tabs=sh28_gui_create(h,"SysTabControl32","",1409360896,g.window,207);
    g.close_tab=sh28_gui_create(h,"BUTTON","Close tab",1342242816,g.window,208);
    g.output_label=sh28_gui_create(h,"STATIC","Console (shared across tabs)",1342177280,g.window,209);
    sh28_os(h, 34, g.terminal, 1091, 0, sh28_rgb_windows(sh28_default_bg()), 0, 0);
    Sh28Bytes cue = sh28_wide("OpenC code or :command (Ctrl+R / F6; :help for commands)");
    sh28_os(h, 34, g.command, 5377, 1, sh28_address(cue.data), 0, 0); sh28_free(cue);
    usize i = 0; while i < 17 {
        text name = "New"; if i == 1 { name = "Open"; } if i == 2 { name = "Save"; } if i == 3 { name = "Undo"; } if i == 4 { name = "Redo"; }
        if i == 5 { name = "Find"; } if i == 6 { name = "Build"; } if i == 7 { name = "Run (F5)"; } if i == 8 { name = "Evaluate"; } if i == 9 { name = "Stop (F8)"; } if i == 10 { name = "Save As..."; }
        if i == 11 { name = "Show in Explorer"; } if i == 12 { name = "Copy Path"; }
        if i == 13 { name = "Enable .p opening"; }
        if i == 15 { name = "File not saved yet - click to save automatically and show in Explorer"; }
        if i == 16 { name = "Reference (F1)"; }
        usize button_style = 1342242816; if i == 15 { button_style = button_style + 256; } // BS_LEFT
        usize button=0;if i!=14 {button=sh28_gui_create(h,"BUTTON",name,button_style,g.window,100+i);}memory.store_usize(g.buttons+i*8,button);i=i+1;
    }
    bool initialized=g.window!=0 && g.editor!=0 && g.terminal!=0 && g.command!=0 && g.browser!=0 && g.guide!=0 && g.status_window!=0 && g.status_separator!=0 && g.command_label!=0 && g.tabs!=0 && g.close_tab!=0 && g.output_label!=0;
    usize checked_button = 0; while checked_button < 17 {
        if checked_button!=14 && memory.load_usize(g.buttons + checked_button * 8) == 0 { initialized = false; }
        checked_button = checked_button + 1;
    }
    if !initialized {
        io.error("OpenC could not create the native workbench controls\n");
        sh28_status(w, "Native controls could not be created"); w.quit = true;
    }
    if !g.startup_held {initialized=false;w.quit=true;io.error("Could not prepare GUI presentation\n");}
    if initialized && !sh31_init(h,w,g) {initialized=false;w.quit=true;io.error("Could not initialize Design v1\n");}
    if initialized && !sh31_tooltips_init(h,g) {initialized=false;w.quit=true;io.error("Could not initialize editor tooltips\n");}
    sh28_os(h, 34, g.editor, 197, 1048576, 0, 0, 0); sh28_os(h, 34, g.command, 197, 65536, 0, 0, 0);

    sh28_browser(h, w, process.current_directory()); sh28_gui_browser_fill(h, w, g);

    bool opened_source = true;
    if absolute.length > 0 {
        if !sh28_prefix(sh28_view(absolute),"@openc/") {
            Sh28Bytes directory=sh28_gui_project_directory(h,sh28_view(absolute));
            if directory.length>0 {sh28_browser(h,w,sh28_view(directory));sh28_gui_browser_fill(h,w,g);}sh28_free(directory);
        }
        opened_source = sh28_workbench_open(h, w, sh28_view(absolute));
    }
    if !sh28_gui_tabs_init(h,w,g) {initialized=false;w.quit=true;}

    w.gui_tabs=reinterpret(ptr byte,&g);
    Sh28Bytes instance_property=sh28_wide("OpenC.Editor.Tabs.v1");
    sh28_gui_show_editor(h, w, g);
    g.width=0;sh28_gui_layout(h,w,g);if initialized {sh31_highlight(h,w,g);sh31_title(h,w,g);sh28_os(h,40,g.window,5,0,0,0,0);sh31_frame_theme(h,g);sh31_scrollbars_tick(h,g);sh28_os(h,43,g.editor,0,0,0,0,0);}
    if initialized && sh28_os(h,101,g.window,sh28_address(instance_property.data),profile,0,0,0)==0 {initialized=false;w.quit=true;}
    sh28_gui_gate_release(h,startup.gate);sh28_free(absolute);
    sh28_gui_association_refresh(h,g,true);
    if !opened_source {
        sh28_log(w, "Could not open source file:\r\n"); sh28_log_text(w, initial_path);
        sh28_log(w, "\r\n"); sh28_log_text(w, sh28_view(w.notice)); sh28_log(w, "\r\nUse Open to select another file.\r\n");
    }
    if text.byte_length(initial_path) == 0 {
        sh28_log(w, "Welcome to OpenC - write code, then Run (F5).\r\nTry: io.println(\"Hello, world!\");\r\nSaved automatically. F1: full reference.\r\n");
        sh28_status(w, "Ready - write code, then Run (F5)");
    }
    while !w.quit && sh28_os(h, 42, g.window, 0, 0, 0, 0, 0) != 0 {
        usize messages = 0;usize pump_start=sh28_os(h,27,0,0,0,0,0,0);bool edit_batch=false;
        while messages < 128 && sh28_os(h,27,0,0,0,0,0,0)-pump_start<8 && sh28_os(h, 31, sh28_address(g.message), 0, 0, 0, 1, 0) != 0 {
            usize target = memory.load_usize(g.message); usize message = sh28_read32(g.message, 8); usize key = memory.load_usize(g.message + 16);
            bool consumed = false;
            sh31_tooltips_event(h,g,message);
            if g.design!=null && (message==513 || message==516 || message==523 || message==161) {ref Sh31Design design=*reinterpret(ptr Sh31Design,g.design);if target!=design.search && target!=design.search_hint {sh31_find_close(h,g);}}
            if message == 32796 && target == g.window {
                if key == 11 || key == 15 { sh28_gui_action(h, w, g, key); }
                consumed = true;
            }
            if message == 522 && target == g.terminal && (key&12)==0 {if g.design!=null {ref Sh31Design design=*reinterpret(ptr Sh31Design,g.design);if !(design.panel==0 && g.showing_diagnostics) {sh31_panel_wheel(h,w,g,key);consumed=true;}}else {sh28_terminal_page(w.terminal, (key >> 16 & 32768) == 0); consumed = true;}}
            if message == 256 || message == 258 { consumed = sh28_gui_key(h, w, g, target, message, key); }
            if message == 16 || (message == 274 && (key & 65520) == 61536) {
                consumed = true; sh28_gui_sync_editor(h, w, g); if sh28_gui_discard(h, w, g) { w.quit = true; }
            }
            if !consumed {if target==g.editor && message==258 && !edit_batch && w.document.body.length<65536 {sh28_os(h,34,g.editor,11,0,0,0,0);edit_batch=true;}sh28_os(h, 32, sh28_address(g.message), 0, 0, 0, 0, 0); sh28_os(h, 33, sh28_address(g.message), 0, 0, 0, 0, 0);
                if target==g.editor && message==258 && w.document.body.length>=65536 && sh28_os(h,34,g.editor,184,0,0,0,0)!=0 {usize now=sh28_os(h,27,0,0,0,0,0,0);g.editor_input_due=now+32;if g.editor_sync_limit==0 {g.editor_sync_limit=now+250;sh31_title(h,w,g);}}
            }
            messages = messages + 1;
        }
        if edit_batch {sh28_os(h,34,g.editor,11,1,0,0,0);sh28_os(h,187,g.editor,0,0,257,0,0);}
        bool was_building = w.building;
        sh34_gui_sync_tick(h,w,g);sh28_workbench_tick(h, w);if g.design!=null {sh31_tick(h,w,g);}sh28_gui_tabs_tick(h,w,g);sh28_gui_layout(h,w,g);
        sh28_gui_association_refresh(h,g,false);
        sh31_tooltips_tick(h,g);
        sh28_gui_reveal_tick(h, w, g);
        if was_building && !w.building && !w.program.running && w.program.exit_code != 0 && w.diagnostics.length > 0 { g.showing_diagnostics = true; g.terminal_generation = 0; }
        if w.focus==1 {bool console=true;if g.design!=null {console=(*reinterpret(ptr Sh31Design,g.design)).panel==0;}if console && (!w.program.running || text.equal(sh28_view(w.run_source),sh28_view(w.document.path))) {sh28_os(h,43,g.terminal,0,0,0,0,0);}w.focus=0;}
        if g.design!=null {sh31_panel_tick(h,w,g);}else if g.terminal_generation != w.terminal.generation {
            if g.showing_diagnostics { sh28_gui_show_diagnostics(h, w, g); }
            else { sh28_gui_terminal_render(h, w, g); }
            g.terminal_generation = w.terminal.generation;
        }
        if g.revision != w.revision {

            text guidance = "Write code, then click Run (F5). Saved automatically. Console shows output and errors below.";
            if w.building { guidance = "Building - compiler output appears below. Stop (F8) cancels."; }
            else if w.program.running { guidance = "Running - program output appears below. Stop (F8) ends the program."; }
            else if w.evaluating { guidance = "Evaluating - results appear below. Stop (F8) cancels."; }
            else if g.showing_diagnostics { guidance = "Last build failed - errors are kept below. F4 selects an error; edit the code, then Run (F5)."; }
            else if sh28_prefix(sh28_view(w.notice), "Build failed") || sh28_prefix(sh28_view(w.notice), "Run failed") { guidance = "Run failed - read Console below, edit the code, then click Run (F5)."; }
            else if sh28_view(w.notice) == "Stopped" { guidance = "Stopped - your code is kept. Edit it or click Run (F5) to run again."; }
            else if sh28_prefix(sh28_view(w.notice), "Open failed") { guidance = "Open failed - details appear below. Use Open to select another source file."; }
            else if sh28_prefix(sh28_view(w.notice), "Embedded source has no Explorer location") || sh28_prefix(sh28_view(w.notice), "This file is no longer on disk") || sh28_prefix(sh28_view(w.notice), "Cannot resolve this file location") { guidance = sh28_view(w.notice); }
            sh31_caption(h, g.guide, guidance);
            Sh28Bytes output_title=sh28_bytes(32832);sh28_put(output_title,"Console (shared across tabs)");
            if w.run_source.length>0 {sh28_put(output_title," | Program: ");sh28_put(output_title,sh28_view(w.run_source));}
            sh31_caption(h,g.output_label,sh28_view(output_title));sh28_free(output_title);
            Sh28Bytes location = sh28_bytes(32832);
            if w.document.path.length > 0 {
                sh28_put(location, "File: ");
                if sh28_prefix(sh28_view(w.document.path), "@openc/") { sh28_put(location, sh28_view(w.document.path)); }
                else {
                    Sh28Bytes full_location = sh28_absolute_path(h, sh28_view(w.document.path));
                    if full_location.ok && full_location.length > 0 { sh28_put(location, sh28_view(full_location)); }
                    else { sh28_put(location, sh28_view(w.document.path)); }
                    sh28_free(full_location);
                }
            }
            else { sh28_put(location, "File not saved yet - click to save automatically and show in Explorer"); }
            sh31_caption(h, memory.load_usize(g.buttons + 120), sh28_view(location)); sh28_free(location);
            sh31_caption(h, g.status_window, sh28_view(w.notice));

            sh31_status_layout(h,w,g);
            sh31_title(h,w,g);g.revision=w.revision;

        }
        if g.design==null {sh28_gui_browser_tick(h,w,g);}
        if initialized && !g.startup_presented && !sh34_startup_present(h,g) {initialized=false;w.quit=true;io.error("Could not present the initialized editor\n");}
        // Wake immediately for posted keys and cross-thread native control
        // messages; the timeout still services worker pipes without polling.
        sh28_os(h, 90, 0, 0, 8, 1279, 4, 0);
    }
    g.closing=true;sh28_os(h,102,g.window,sh28_address(instance_property.data),0,0,0,0);sh28_free(instance_property);
    sh31_tooltips_free(h,g);
    sh28_os(h, 41, g.window, 0, 0, 0, 0, 0); if g.font != 0 { sh28_os(h, 61, g.font, 0, 0, 0, 0, 0); }
    sh28_gui_tabs_free(w,g);
    sh31_free(h,g);
    memory.free(callback_context); sh28_workbench_free(h, w); sh28_free(g.edit_text); sh28_free(g.terminal_text); sh28_free(g.reveal_path); memory.free(g.buttons); memory.free(g.message); sh28_host_free(h);
    if !initialized {return 1;}return 0;
}

