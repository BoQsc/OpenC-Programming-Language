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
    if font>=12 && font<=28 {design.font_size=font;}if sidebar>=150 && sidebar<=600 {design.sidebar=sidebar;}if ratio>=20 && ratio<=85 {design.editor_ratio=ratio;}
}
unsafe void sh31_setting_write(ref Sh28Host host,ref Sh31Design design,text key,usize number) {
    Sh28Bytes digits=sh28_bytes(32);sh28_number(digits,number);Sh28Bytes section=sh28_wide("DesignV1");Sh28Bytes name=sh28_wide(key);Sh28Bytes value=sh28_wide(sh28_view(digits));Sh28Bytes path=sh28_wide(sh28_view(design.settings_path));
    sh28_os(host,179,sh28_address(section.data),sh28_address(name.data),sh28_address(value.data),sh28_address(path.data),0,0);sh28_free(digits);sh28_free(section);sh28_free(name);sh28_free(value);sh28_free(path);
}
unsafe void sh31_settings_save(ref Sh28Host host,ref Sh31Design design) {if design.settings_path.length==0 {return;}sh31_setting_write(host,design,"font",design.font_size);sh31_setting_write(host,design,"sidebar",design.sidebar);sh31_setting_write(host,design,"editor",design.editor_ratio);sh31_setting_write(host,design,"density",design.density);}
unsafe usize sh31_code_font(ref Sh28Host host,usize dpi,usize height) {
    Sh28Bytes face=sh28_wide("Consolas");sh28_workbench_zero(host.args,128);memory.store_usize(host.args,4294967296-height*dpi/96);memory.store_usize(host.args+32,400);memory.store_usize(host.args+64,1);memory.store_usize(host.args+88,5);memory.store_usize(host.args+96,49);memory.store_usize(host.args+104,sh28_address(face.data));usize font=sh28_platform_call(memory.load_usize(host.api+60*8),host.args,14);sh28_free(face);return font;
}
