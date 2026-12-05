import system.memory;
import system.text;

usize sh31_density_value(ref Sh31Design design,usize compact,usize comfortable) {if design.density==1 {return comfortable;}return compact;}
usize sh31_source_top(ref Sh31Design design,usize dpi) {return sh31_density_value(design,40,56)*dpi/96+2*(sh31_density_value(design,30,42)*dpi/96);}
usize sh31_tab_top(ref Sh31Design design,usize dpi) {return sh31_density_value(design,40,56)*dpi/96+sh31_density_value(design,30,42)*dpi/96;}
usize sh31_close_width(ref Sh31Design design) {return sh31_density_value(design,22,26);}
usize sh31_close_icon_size(ref Sh31Design design) {return sh31_density_value(design,7,9);}

unsafe usize sh31_setting(ref Sh28Host host,ref Sh31Design design,text key,usize fallback) {
    Sh28Bytes section=sh28_wide("DesignV1");Sh28Bytes name=sh28_wide(key);Sh28Bytes path=sh28_wide(sh28_view(design.settings_path));
    usize value=sh28_os(host,178,sh28_address(section.data),sh28_address(name.data),fallback,sh28_address(path.data),0,0);sh28_free(section);sh28_free(name);sh28_free(path);return value;
}
unsafe void sh31_settings_load(ref Sh28Host host,ref Sh31Design design) {
    Sh28Bytes variable=sh28_wide("LOCALAPPDATA");ptr byte value=memory.alloc(65536);usize units=sh28_os(host,108,sh28_address(variable.data),sh28_address(value),32768,0,0,0);sh28_free(variable);
    if units>0 && units<32768 {sh28_from_wide(design.settings_path,value,units);sh28_put(design.settings_path,"\\OpenC");Sh28Bytes directory=sh28_wide(sh28_view(design.settings_path));sh28_os(host,180,sh28_address(directory.data),0,0,0,0,0);sh28_free(directory);sh28_put(design.settings_path,"\\workbench-v1.ini");}memory.free(value);
    if design.settings_path.length==0 {return;}usize font=sh31_setting(host,design,"font",14);usize sidebar=sh31_setting(host,design,"sidebar",280);usize ratio=sh31_setting(host,design,"editor",72);usize density=sh31_setting(host,design,"density",0);
    if density<=1 {design.density=density;}
    design.night=sh31_setting(host,design,"night",0)==1;
    if font>=12 && font<=28 {design.font_size=font;}if sidebar>=150 && sidebar<=600 {design.sidebar=sidebar;}if ratio>=20 && ratio<=85 {design.editor_ratio=ratio;}
}
unsafe void sh31_setting_write(ref Sh28Host host,ref Sh31Design design,text key,usize number) {
    Sh28Bytes digits=sh28_bytes(32);sh28_number(digits,number);Sh28Bytes section=sh28_wide("DesignV1");Sh28Bytes name=sh28_wide(key);Sh28Bytes value=sh28_wide(sh28_view(digits));Sh28Bytes path=sh28_wide(sh28_view(design.settings_path));
    sh28_os(host,179,sh28_address(section.data),sh28_address(name.data),sh28_address(value.data),sh28_address(path.data),0,0);sh28_free(digits);sh28_free(section);sh28_free(name);sh28_free(value);sh28_free(path);
}
unsafe void sh31_settings_save(ref Sh28Host host,ref Sh31Design design) {if design.settings_path.length==0 {return;}sh31_setting_write(host,design,"font",design.font_size);sh31_setting_write(host,design,"sidebar",design.sidebar);sh31_setting_write(host,design,"editor",design.editor_ratio);sh31_setting_write(host,design,"density",design.density);usize night=0;if design.night {night=1;}sh31_setting_write(host,design,"night",night);}
unsafe usize sh31_code_font(ref Sh28Host host,usize dpi,usize height) {
    Sh28Bytes face=sh28_wide("Consolas");sh28_workbench_zero(host.args,128);memory.store_usize(host.args,4294967296-height*dpi/96);memory.store_usize(host.args+32,400);memory.store_usize(host.args+64,1);memory.store_usize(host.args+88,5);memory.store_usize(host.args+96,49);memory.store_usize(host.args+104,sh28_address(face.data));usize font=sh28_platform_call(memory.load_usize(host.api+60*8),host.args,14);sh28_free(face);return font;
}
usize sh31_tone(ref Sh31Design design,usize color) {
    if !design.night {return color;}
    if color==16185339 {return 2106412;}if color==16777215 {return 1382690;}if color==1515561 {return 14936304;}
    if color==13161441 {return 4213595;}if color==6452603 || color==7831945 {return 10530233;}
    if color==7995573 {return 13079274;}if color==2254369 {return 9160330;}if color==10687765 {return 16758183;}if color==26316 {return 8572927;}
    return color;
}
unsafe void sh31_palette_apply(ref Sh28Host host,ref Sh31Design design) {
    usize index=0;
    while index<3 {usize color=16185339;usize previous=design.background;if index==1 {color=16777215;previous=design.paper;}if index==2 {color=13161441;previous=design.edge;}
        usize brush=sh28_os(host,128,sh28_rgb_windows(sh31_tone(design,color)),0,0,0,0,0);if index==0 {design.background=brush;}if index==1 {design.paper=brush;}if index==2 {design.edge=brush;}if previous!=0 {sh28_os(host,61,previous,0,0,0,0,0);}index=index+1;
    }
    sh31_icons_theme(design);
    if design.scroll_thumb!=0 {sh28_os(host,61,design.scroll_thumb,0,0,0,0,0);}design.scroll_thumb=sh28_os(host,128,sh28_rgb_windows(6715275),0,0,0,0,0);
}
unsafe void sh31_theme_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize now=sh28_os(host,27,0,0,0,0,0,0);if now<design.theme_check {return;}design.theme_check=now+250;
    bool night=sh31_setting(host,design,"night",0)==1;if night!=design.night {design.night=night;sh31_theme_apply(host,workbench,gui);}
}
unsafe void sh31_theme_apply(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    if gui.reference {sh32_theme(host,workbench,gui);return;}
    sh28_gui_sync_editor(host,workbench,gui);
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);design.theme_changing=true;sh28_os(host,34,gui.editor,11,0,0,0,0);sh28_os(host,34,gui.browser,11,0,0,0,0);sh28_os(host,34,gui.terminal,11,0,0,0,0);
    sh31_palette_apply(host,design);sh28_os(host,34,gui.editor,1091,0,sh28_rgb_windows(sh31_tone(design,16777215)),0,0);sh31_scrollbars_tick(host,gui);
    sh31_editor_base(host,gui);
    if gui.dpi!=0 {sh31_tree_images(host,gui);sh31_highlight(host,workbench,gui);}design.syntax_due=1;
    sh28_os(host,34,gui.editor,11,1,0,0,0);sh28_os(host,34,gui.browser,11,1,0,0,0);sh28_os(host,34,gui.terminal,11,1,0,0,0);sh31_frame_theme(host,gui);design.theme_changing=false;sh28_os(host,187,gui.window,0,0,1413,0,0);
}
unsafe void sh31_frame_theme(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.design==null {return;}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.frame_sync {return;}design.frame_sync=true;
    ptr byte enabled=memory.alloc(4);usize night=0;if design.night {night=1;}sh28_u32(enabled,0,night);sh28_os(host,210,gui.window,20,sh28_address(enabled),4,0,0);memory.free(enabled);
    usize flags=55;if design.theme_changing {flags=flags|8;}sh28_os12(host,72,gui.window,0,0,0,0,0,flags,0,0,0,0,0);if !design.theme_changing {sh28_os(host,187,gui.window,0,0,1345,0,0);}design.frame_sync=false;
}
unsafe void sh31_title(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    Sh28Bytes title=sh28_bytes(32832);sh28_put(title,"OpenC Editor - ");
    if gui.design!=null {ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh28_put(title,"[");sh28_put(title,cli_version());sh28_put(title," / build ");if design.build_hash.length==64 {sh28_put(title,project_slice(sh28_view(design.build_hash),0,12));}else {sh28_put(title,sh28_view(design.build_hash));}sh28_put(title,"] ");}
    if workbench.document.path.length==0 && gui.tab_count>0 {ref Sh28GuiTab active=*sh28_gui_tab_at(gui,gui.tab_active);sh28_put(title,sh28_view(active.untitled_name));}else {sh28_put(title,sh28_view(workbench.document.path));}
    if sh28_dirty(workbench.document) || gui.editor_input_due>0 {sh28_put(title," *");}sh31_caption(host,gui.window,sh28_view(title));sh28_free(title);
}
