import system.memory;
import system.text;

unsafe void sh31_split_cursor(ref Sh28Host host,usize direction) {
    usize cursor_id=32644;if direction==2 {cursor_id=32645;}usize cursor=sh28_os(host,195,0,cursor_id,0,0,0,0);if cursor!=0 {sh28_os(host,196,cursor,0,0,0,0,0);}
}
unsafe usize sh31_context_point(ref Sh28Host host,usize window,usize point_value) {
    ptr byte point=memory.alloc(8);usize horizontal=point_value&65535;usize vertical=(point_value>>16)&65535;
    if horizontal>=32768 {horizontal=horizontal|cast(usize,4294901760);}if vertical>=32768 {vertical=vertical|cast(usize,4294901760);}
    sh28_u32(point,0,horizontal);sh28_u32(point,4,vertical);sh28_os(host,186,window,0,sh28_address(point),1,0,0);
    usize result=(sh28_read32(point,0)&65535)|((sh28_read32(point,4)&65535)<<16);memory.free(point);return result;
}
unsafe usize sh31_tab_hit(ref Sh28Host host,ref Sh28Gui gui,usize point_value) {
    usize horizontal=point_value&65535;usize vertical=(point_value>>16)&65535;ptr byte bounds=memory.alloc(16);scope memory.free(bounds);usize index=0;
    while index<gui.tab_count {sh28_workbench_zero(bounds,16);if sh28_os(host,34,gui.tabs,4874,index,sh28_address(bounds),0,0)!=0 && horizontal>=sh28_read32(bounds,0) && horizontal<sh28_read32(bounds,8) && vertical>=sh28_read32(bounds,4) && vertical<sh28_read32(bounds,12) {return index;}index=index+1;}
    return ~cast(usize,0);
}
unsafe void sh31_tab_menu(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize index,usize point) {
    if index>=gui.tab_count {return;}sh31_find_close(host,gui);ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    design.tab_menu_serial=(*sh28_gui_tab_at(gui,index)).serial;design.tab_file_action=0;usize menu=sh28_os(host,156,0,0,0,0,0,0);if menu==0 {return;}
    sh31_menu_item(host,menu,7201,"Show in Explorer");sh31_menu_item(host,menu,7202,"Copy Path");
    if point==~cast(usize,0) {ptr byte bounds=memory.alloc(16);sh28_workbench_zero(bounds,16);sh28_os(host,34,gui.tabs,4874,index,sh28_address(bounds),0,0);usize local=(sh28_read32(bounds,0)+8)|(sh28_read32(bounds,12)<<16);memory.free(bounds);point=sh31_context_point(host,gui.tabs,local);}
    usize horizontal=point&65535;usize vertical=(point>>16)&65535;if horizontal>=32768 {horizontal=horizontal|cast(usize,4294901760);}if vertical>=32768 {vertical=vertical|cast(usize,4294901760);}
    sh28_os(host,158,menu,2,horizontal,vertical,gui.window,0);sh28_os(host,159,menu,0,0,0,0,0);
}
unsafe bool sh31_tab_location(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize index,ref Sh28Bytes location) {
    if index>=gui.tab_count {return false;}
    if index==gui.tab_active {if !sh28_workbench_location(host,workbench) {return false;}return sh28_set(location,sh28_view(workbench.document.path));}
    sh28_gui_tab_store(workbench,gui);ref Sh28GuiTab tab=*sh28_gui_tab_at(gui,index);Sh28Document current=workbench.document;Sh28Bytes automatic=workbench.automatic_path;ptr byte connection=workbench.gui_tabs;
    workbench.document=tab.document;workbench.automatic_path=tab.automatic_path;workbench.gui_tabs=null;
    bool okay=true;if workbench.document.path.length==0 {okay=sh28_workbench_autosave_named(host,workbench,sh28_view(tab.untitled_name));}
    if okay {okay=sh28_workbench_location(host,workbench);}if okay {okay=sh28_set(location,sh28_view(workbench.document.path));}
    tab.document=workbench.document;tab.automatic_path=workbench.automatic_path;workbench.document=current;workbench.automatic_path=automatic;workbench.gui_tabs=connection;
    if okay {tab.identity=sh28_gui_file_id(host,sh28_view(location));}sh28_gui_tabs_refresh(host,workbench,gui);return okay;
}
unsafe void sh31_tab_file_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.tab_file_action==0 {return;}usize action=design.tab_file_action;usize serial=design.tab_menu_serial;design.tab_file_action=0;design.tab_menu_serial=0;
    usize index=0;while index<gui.tab_count && (*sh28_gui_tab_at(gui,index)).serial!=serial {index=index+1;}
    Sh28Bytes location=sh28_bytes(32768);if !sh31_tab_location(host,workbench,gui,index,location) {sh28_free(location);return;}
    if action==2 {if sh28_gui_copy_path(host,gui,sh28_view(location)) {sh28_status(workbench,"File location copied to clipboard");}else {sh28_status(workbench,"Could not copy file location; clipboard may be busy");}}
    else {
        gui.reveal_generation=gui.reveal_generation+1;usize generation=gui.reveal_generation;gui.reveal_pending=false;bool opened=sh28_shell_reveal(sh28_view(location));
        if generation==gui.reveal_generation && !workbench.quit {if opened && sh28_set(gui.reveal_path,sh28_view(location)) {gui.reveal_started=sh28_os(host,27,0,0,0,0,0,0);gui.reveal_next=gui.reveal_started;gui.reveal_pending=true;gui.reveal_selected_at=0;sh28_status(workbench,"Opening file in Explorer...");}else {sh28_status(workbench,"Could not show file in Explorer");}}
    }sh28_free(location);
}
