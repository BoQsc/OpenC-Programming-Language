import system.memory;
import system.process;
import system.text;

unsafe void sh31_subclass(ref Sh28Host host,ref Sh28Gui gui,usize window,usize kind) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    usize context=sh28_os(host,142,gui.window,4294967275,0,0,0,0);Sh28Bytes context_key=sh28_wide("OpenC.Context.v1");sh28_os(host,101,window,sh28_address(context_key.data),context,0,0,0);sh28_free(context_key);
    usize previous=sh28_os(host,140,window,4294967292,sh28_gui_callback_address(),0,0,0);
    if kind==0 {design.editor_proc=previous;}else if kind==1 {design.button_proc=previous;}else if kind==2 {design.static_proc=previous;}else if kind==3 {design.tab_proc=previous;}else if kind==4 {design.scroll_proc=previous;}else if kind==5 {design.tree_proc=previous;}else {design.terminal_proc=previous;}
}
unsafe void sh31_app_icon(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);text name="app";if gui.reference {name="ref-app";}usize index=sh31_icon_find(name);ref Sh31Icon icon=*reinterpret(ptr Sh31Icon,design.icons+index*size_of(Sh31Icon));
    ptr byte bits=memory.alloc(288);sh28_workbench_zero(bits,288);usize mask=sh28_os(host,146,48,48,1,1,sh28_address(bits),0);memory.free(bits);
    ptr byte info=memory.alloc(32);sh28_workbench_zero(info,32);sh28_u32(info,0,1);memory.store_usize(info+16,mask);memory.store_usize(info+24,icon.bitmap);
    sh28_os(host,116,icon.dc,icon.previous,0,0,0,0);design.app_icon=sh28_os(host,147,sh28_address(info),0,0,0,0,0);sh28_os(host,116,icon.dc,icon.bitmap,0,0,0,0);
    memory.free(info);sh28_os(host,61,mask,0,0,0,0,0);if design.app_icon!=0 {sh28_os(host,34,gui.window,128,0,design.app_icon,0,0);sh28_os(host,34,gui.window,128,1,design.app_icon,0,0);}
}
unsafe void sh31_menu_item(ref Sh28Host host,usize menu,usize command,text label) {Sh28Bytes wide=sh28_wide(label);sh28_os(host,157,menu,0,command,sh28_address(wide.data),0,0);sh28_free(wide);}
unsafe void sh31_choose_folder(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ptr byte data=memory.alloc(64);sh28_workbench_zero(data,64);ptr byte display=memory.alloc(65536);sh28_workbench_zero(display,65536);Sh28Bytes title=sh28_wide("Open project folder");
    memory.store_usize(data,gui.window);memory.store_usize(data+16,sh28_address(display));memory.store_usize(data+24,sh28_address(title.data));sh28_u32(data,32,81);
    usize selected=sh28_os(host,174,sh28_address(data),0,0,0,0,0);
    if selected!=0 {
        if sh28_os(host,175,selected,sh28_address(display),0,0,0,0)!=0 {Sh28Bytes path=sh28_bytes(32768);sh28_from_wide(path,display,32768);if path.ok {sh31_tree_directory(host,gui,sh28_view(path));sh28_status(workbench,"Project folder opened");}sh28_free(path);}
        sh28_os(host,176,selected,0,0,0,0,0);
    }sh28_free(title);memory.free(display);memory.free(data);
}
unsafe void sh31_popup(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize button,usize kind) {
    usize menu=sh28_os(host,156,0,0,0,0,0,0);if menu==0 {return;}
    if kind==102 {sh31_menu_item(host,menu,6002,"Save\tCtrl+S");sh31_menu_item(host,menu,6010,"Save As...\tCtrl+Shift+S");}
    else if kind==100 {sh31_menu_item(host,menu,6000,"Blank script\tCtrl+N");sh31_menu_item(host,menu,6100,"Hello program");}
    else if kind==101 {sh31_menu_item(host,menu,6001,"Open file...\tCtrl+O");sh31_menu_item(host,menu,6101,"Open folder...");}
    else if kind==215 {
        sh31_menu_item(host,menu,6212,"Editor font: 12 px");sh31_menu_item(host,menu,6214,"Editor font: 14 px");sh31_menu_item(host,menu,6216,"Editor font: 16 px");sh31_menu_item(host,menu,6218,"Editor font: 18 px");sh31_menu_item(host,menu,6220,"Editor font: 20 px");
        sh28_os(host,157,menu,2048,0,0,0,0);sh31_menu_item(host,menu,6230,"UI density: Compact");sh31_menu_item(host,menu,6231,"UI density: Comfortable");sh28_os(host,157,menu,2048,0,0,0,0);sh31_menu_item(host,menu,6204,"Reset pane sizes");
        ref Sh31Design state=*reinterpret(ptr Sh31Design,gui.design);sh28_os(host,182,menu,6200+state.font_size,8,0,0,0);sh28_os(host,182,menu,6230+state.density,8,0,0,0);
        sh28_os(host,157,menu,2048,0,0,0,0);sh31_menu_item(host,menu,6240,"Copy build information");
        sh28_os(host,157,menu,2048,0,0,0,0);sh31_menu_item(host,menu,6250,"Night mode");if state.night {sh28_os(host,182,menu,6250,8,0,0,0);}
    }
    else {sh31_menu_item(host,menu,6101,"Open folder...");sh31_menu_item(host,menu,6102,"Refresh project tree");sh31_menu_item(host,menu,6103,"Parent folder");sh31_menu_item(host,menu,6000,"New file\tCtrl+N");}
    ptr byte rectangle=memory.alloc(16);sh28_os(host,154,button,sh28_address(rectangle),0,0,0,0);
    usize command=sh28_os(host,158,menu,258,sh28_read32(rectangle,0),sh28_read32(rectangle,12),gui.window,0);memory.free(rectangle);sh28_os(host,159,menu,0,0,0,0,0);
    if command>=6000 && command<=6010 {sh28_gui_action(host,workbench,gui,command-6000);}
    if command==6100 {sh28_gui_tab_new(host,workbench,gui);sh28_edit(workbench.document,0,0,"import system.io;\n\ni32 main() {\n    io.println(\"Hello, world!\");\n    return 0;\n}\n");sh28_gui_show_editor(host,workbench,gui);workbench.revision=workbench.revision+1;}
    if command==6101 {sh31_choose_folder(host,workbench,gui);}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if command==6102 {Sh28Bytes root=sh28_bytes(32768);sh28_set(root,sh28_view(design.tree_root));sh31_tree_directory(host,gui,sh28_view(root));sh28_free(root);}
    if command==6103 {Sh28Bytes parent=sh28_bytes(32768);sh28_parent_directory(parent,sh28_view(design.tree_root));if parent.length>0 {sh31_tree_directory(host,gui,sh28_view(parent));}sh28_free(parent);}
    if command==6212 || command==6214 || command==6216 || command==6218 || command==6220 {design.font_size=command-6200;sh28_os(host,34,gui.editor,1249,0,0,0,0);gui.dpi=0;gui.width=0;sh31_settings_save(host,design);}
    if command==6230 || command==6231 {design.density=command-6230;gui.dpi=0;gui.width=0;sh31_settings_save(host,design);}
    if command==6204 {design.sidebar=280;design.editor_ratio=72;gui.width=0;sh31_settings_save(host,design);}
    if command==6240 {sh31_copy_build(host,workbench,gui);}
    if command==6250 {design.night=!design.night;sh31_settings_save(host,design);sh34_theme_notify(host,gui);sh31_theme_apply(host,workbench,gui);}
}
unsafe void sh31_copy_build(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);Sh28Bytes info=sh28_bytes(33100);
    sh28_put(info,"OpenC ");sh28_put(info,cli_version());sh28_put(info,"\r\nbuild-sha256: ");sh28_put(info,sh28_view(design.build_hash));sh28_put(info,"\r\nexecutable: ");sh28_put(info,process.executable_path());sh28_put(info,"\r\n");
    if info.ok && sh28_gui_copy_path(host,gui,sh28_view(info)) {sh28_status(workbench,"Build information copied to clipboard");}else {sh28_status(workbench,"Could not copy build information");}sh28_free(info);
}
unsafe bool sh31_key(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize target,usize message,usize key) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if message==256 && target==gui.tabs && (key==93 || (key==121 && (sh28_os(host,45,16,0,0,0,0,0)&32768)!=0)) {sh31_tab_menu(host,workbench,gui,gui.tab_active,~cast(usize,0));return true;}
    if message==256 && target==gui.editor {
        if key==13 && (sh28_os(host,45,17,0,0,0,0,0)&32768)!=0 {sh28_gui_action(host,workbench,gui,7);return true;}
        if key==93 || (key==121 && (sh28_os(host,45,16,0,0,0,0,0)&32768)!=0) {sh31_editor_menu(host,workbench,gui,~cast(usize,0));return true;}
    }
    if message==256 && (target==design.vertical_split || target==design.horizontal_split) && key>=37 && key<=40 {
        if target==design.vertical_split {if key==37 && design.sidebar>=160 {design.sidebar=design.sidebar-10;}if key==39 && design.sidebar<600 {design.sidebar=design.sidebar+10;}}
        else {if key==38 && design.editor_ratio>=25 {design.editor_ratio=design.editor_ratio-5;}if key==40 && design.editor_ratio<=80 {design.editor_ratio=design.editor_ratio+5;}}
        gui.width=0;sh31_layout(host,workbench,gui);sh31_settings_save(host,design);return true;
    }
    if message==256 && target==design.search && key==13 {
        Sh28Bytes query=sh28_bytes(4096);sh28_gui_get_text(host,design.search,query);sh28_gui_sync_editor(host,workbench,gui);
        if query.length>0 && sh28_find(workbench.document,sh28_view(query)) {sh28_gui_show_editor(host,workbench,gui);sh28_status(workbench,"Found");}else {sh28_status(workbench,"Search text not found");}sh28_free(query);return true;
    }
    if message==256 && target==design.search && key==27 {sh31_find_close(host,gui);return true;}
    if message==256 && key==113 {if target==gui.terminal {sh28_os(host,43,gui.editor,0,0,0,0,0);}else {sh31_panel_select(host,workbench,gui,0);sh28_os(host,43,gui.terminal,0,0,0,0,0);}return true;}
    if target==gui.terminal && !sh33_console_live(workbench,design) {
        if message==258 {if key==3 {sh28_os(host,34,gui.terminal,769,0,0,0,0);}return true;}
        if message==256 && key==86 && (sh28_os(host,45,17,0,0,0,0,0)&32768)!=0 {return true;}
        if message==256 && (key==33 || key==34) && (sh28_os(host,45,16,0,0,0,0,0)&32768)!=0 {sh31_panel_page(workbench,gui,key==33);return true;}
        if message==256 && key>=33 && key<=46 {sh28_os(host,34,gui.terminal,message,key,0,0,0);return true;}
        if message==256 && key==13 {return true;}
    }
    return false;
}
unsafe void sh31_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    sh32_reference_tick(host,workbench,gui);
    sh31_theme_tick(host,workbench,gui);
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.pending_close<gui.tab_count {usize closing=design.pending_close;design.pending_close=~cast(usize,0);sh28_gui_tab_close_at(host,workbench,gui,closing);}
    sh31_tab_file_tick(host,workbench,gui);sh31_tree_tick(host,workbench,gui);sh31_editor_tick(host,workbench,gui);sh31_close_position(host,gui);sh31_scrollbars_tick(host,gui);
    bool busy=sh31_busy(workbench);if busy!=design.run_busy {design.run_busy=busy;text caption="Run (F5)";if busy {caption="Stop (F8)";}sh31_caption(host,memory.load_usize(gui.buttons+56),caption);sh28_os(host,73,memory.load_usize(gui.buttons+56),0,0,0,0,0);}
    sh28_workbench_zero(host.scratch,8);
    if sh28_os(host,143,sh28_address(host.scratch),0,0,0,0,0)!=0 {
        usize point=sh28_read32(host.scratch,0)|(sh28_read32(host.scratch,4)<<32);usize hovered=sh28_os(host,144,point,0,0,0,0,0);usize parent=sh28_os(host,173,hovered,0,0,0,0,0);if (parent!=gui.window && parent!=design.scene_host) || hovered==design.scene_host {hovered=0;}
        if hovered!=design.hover {usize previous=design.hover;design.hover=hovered;if previous!=0 {sh28_os(host,73,previous,0,1,0,0,0);}if hovered!=0 {sh28_os(host,73,hovered,0,1,0,0,0);}}
    }
}
unsafe bool sh31_action(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize control) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if control==216 || control==217 {sh31_panel_select(host,workbench,gui,control-216);return true;}
    if control==218 {sh33_session_reset(host,workbench,gui);return true;}
    if control==229 {sh33_session_close(host,workbench,gui);return true;}
    if control==219 {sh31_panel_clear(host,workbench,gui);return true;}
    if control==220 {Sh28Bytes copied=sh28_bytes(262144);sh28_gui_get_text(host,gui.terminal,copied);if copied.ok && sh28_gui_copy_path(host,gui,sh28_view(copied)) {sh28_status(workbench,"Output copied to clipboard");}sh28_free(copied);return true;}
    if control==221 {sh28_gui_tab_new(host,workbench,gui);return true;}
    if control==226 {sh31_find_open(host,gui);return true;}
    if control==214 || control==215 || control==222 {usize button=design.project_header;if control==215 {button=design.settings;}if control==222 {button=design.project_menu;}sh31_popup(host,workbench,gui,button,control);return true;}
    if control==227 || control==228 {sh28_gui_confirm(host,gui,sh28_view(workbench.notice),64);return true;}return false;
}
bool sh31_busy(ref Sh28Workbench workbench) {return workbench.building || workbench.evaluating || workbench.program.running;}
unsafe void sh31_find_open(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);design.search_hint_visible=false;sh31_visible(host,design.search_hint,false);sh31_visible(host,design.search,true);sh28_os(host,43,design.search,0,0,0,0,0);
}
unsafe void sh31_find_close(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.search_hint_visible {return;}design.search_hint_visible=true;
    if sh28_os(host,44,0,0,0,0,0,0)==design.search {sh28_os(host,43,gui.editor,0,0,0,0,0);}sh31_visible(host,design.search,false);sh31_visible(host,design.search_hint,true);
}
unsafe void sh31_editor_menu_item(ref Sh28Host host,usize menu,usize command,text label,bool enabled) {
    Sh28Bytes wide=sh28_wide(label);usize flags=0;if !enabled {flags=1;}sh28_os(host,157,menu,flags,command,sh28_address(wide.data),0,0);sh28_free(wide);
}
unsafe void sh31_editor_menu(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize point) {
    sh31_find_close(host,gui);sh28_gui_sync_editor(host,workbench,gui);sh28_os(host,43,gui.editor,0,0,0,0,0);
    usize menu=sh28_os(host,156,0,0,0,0,0,0);if menu==0 {return;}
    ptr byte range=memory.alloc(8);sh28_workbench_zero(range,8);sh28_os(host,34,gui.editor,1076,0,sh28_address(range),0,0);usize caret=sh28_read32(range,4);bool selected=sh28_read32(range,0)!=caret;memory.free(range);
    sh31_editor_menu_item(host,menu,7001,"Undo\tCtrl+Z",workbench.document.undo>0);sh31_editor_menu_item(host,menu,7002,"Redo\tCtrl+Y",workbench.document.undo<workbench.document.count);
    sh28_os(host,157,menu,2048,0,0,0,0);sh31_editor_menu_item(host,menu,7003,"Cut\tCtrl+X",selected);sh31_editor_menu_item(host,menu,7004,"Copy\tCtrl+C",selected);sh31_editor_menu_item(host,menu,7005,"Paste\tCtrl+V",sh28_os(host,194,13,0,0,0,0,0)!=0);sh31_editor_menu_item(host,menu,7006,"Delete\tDel",selected);sh31_menu_item(host,menu,7007,"Select All\tCtrl+A");
    sh28_os(host,157,menu,2048,0,0,0,0);sh31_menu_item(host,menu,7008,"Find...\tCtrl+F");text run="Run\tCtrl+Enter / F5";if sh31_busy(workbench) {run="Stop\tF8";}sh31_menu_item(host,menu,7009,run);sh31_menu_item(host,menu,7010,"Build\tF7");sh31_editor_menu_item(host,menu,7011,"Evaluate selection in Interactive Session",selected);
    usize horizontal=point&65535;usize vertical=(point>>16)&65535;
    if point==~cast(usize,0) {ptr byte bounds=memory.alloc(16);ptr byte location=memory.alloc(8);sh28_workbench_zero(location,8);sh28_os(host,39,gui.editor,sh28_address(bounds),0,0,0,0);sh28_os(host,34,gui.editor,1062,sh28_address(location),caret,0,0);horizontal=sh28_read32(location,0);vertical=sh28_read32(location,4);if horizontal>=sh28_read32(bounds,8) {horizontal=16;}if vertical>=sh28_read32(bounds,12) {vertical=16;}sh28_u32(location,0,horizontal);sh28_u32(location,4,vertical+sh31_line_height(host,gui));sh28_os(host,186,gui.editor,0,sh28_address(location),1,0,0);horizontal=sh28_read32(location,0);vertical=sh28_read32(location,4);memory.free(bounds);memory.free(location);}
    else {if horizontal>=32768 {horizontal=horizontal|cast(usize,4294901760);}if vertical>=32768 {vertical=vertical|cast(usize,4294901760);}}
    sh28_os(host,158,menu,2,horizontal,vertical,gui.window,0);sh28_os(host,159,menu,0,0,0,0,0);
}
unsafe void sh31_editor_command(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize command) {
    if command==7001 || command==7002 {sh28_gui_action(host,workbench,gui,command-6998);}
    if command==7003 {sh28_os(host,34,gui.editor,768,0,0,0,0);}if command==7004 {sh28_os(host,34,gui.editor,769,0,0,0,0);}if command==7005 {sh28_os(host,34,gui.editor,770,0,0,0,0);}if command==7006 {sh28_os(host,34,gui.editor,771,0,0,0,0);}if command==7007 {sh28_os(host,34,gui.editor,177,0,~cast(usize,0),0,0);}
    if command==7008 {sh31_find_open(host,gui);}if command==7009 {usize action=7;if sh31_busy(workbench) {action=9;}sh28_gui_action(host,workbench,gui,action);}if command==7010 {sh28_gui_action(host,workbench,gui,6);}
    sh28_gui_sync_editor(host,workbench,gui);
    if command==7011 {sh33_evaluate_selection(host,workbench,gui);}
}
