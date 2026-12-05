import system.memory;

unsafe bool sh36_scene_init(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh28_host_bind(host,219,"user32.dll","GetWindow");sh28_host_bind(host,224,"user32.dll","SetParent");
    ptr byte window_class=memory.alloc(80);scope memory.free(window_class);sh28_workbench_zero(window_class,80);Sh28Bytes name=sh28_wide("OpenC.SH36.Scene.v1");scope sh28_free(name);
    sh28_u32(window_class,0,80);memory.store_usize(window_class+8,sh28_gui_callback_address());usize instance=sh28_os(host,68,0,0,0,0,0,0);memory.store_usize(window_class+24,instance);memory.store_usize(window_class+64,sh28_address(name.data));if sh28_os(host,67,sh28_address(window_class),0,0,0,0,0)==0 {return false;}
    usize context=sh28_os(host,142,gui.window,4294967275,0,0,0,0);design.scene_host=sh28_os12(host,30,0,sh28_address(name.data),0,1442840576,0,0,1,1,gui.window,299,instance,context);if design.scene_host==0 {return false;}
    usize child=sh28_os(host,219,gui.window,5,0,0,0,0);if child!=0 {child=sh28_os(host,219,child,1,0,0,0,0);}usize count=0;
    while child!=0 && count<256 {usize next=sh28_os(host,219,child,3,0,0,0,0);if child!=design.scene_host && sh28_os(host,224,child,design.scene_host,0,0,0,0)==0 {return false;}child=next;count=count+1;}Sh28Bytes key=sh28_wide("OpenC.Scene.Host.v1");sh28_os(host,101,gui.window,sh28_address(key.data),design.scene_host,0,0,0);sh28_free(key);return true;
}
unsafe void sh36_scene_begin(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.scene_host==0 || design.paint_dc!=0 {return;}design.paint_dc=sh28_os(host,114,design.scene_host,0,0,0,0,0);
}
unsafe void sh36_scene_end(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.scene_host==0 {return;}sh28_os(host,211,0,0,0,0,0,0);if design.paint_dc!=0 {sh28_os(host,115,design.scene_host,design.paint_dc,0,0,0,0);design.paint_dc=0;}sh28_os(host,211,0,0,0,0,0,0);
}
unsafe usize sh36_redraw(ref Sh28Host host,ref Sh28Gui gui,usize flags) {
    if gui.design==null {return sh28_os(host,187,gui.window,0,0,flags,0,0);}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.scene_host==0 || (flags&128)==0 {return sh28_os(host,187,gui.window,0,0,flags,0,0);}bool owned=design.paint_dc==0;Sh28Bytes key=sh28_wide("OpenC.Paint.Transaction.v1");if owned {sh31_scrollbars_tick(host,gui);sh36_scene_begin(host,gui);if design.paint_dc==0 {sh28_free(key);return 0;}design.paint_depth=1;sh28_os(host,101,gui.window,sh28_address(key.data),1,0,0,0);}
    usize frame=sh28_os(host,187,gui.window,0,0,(flags&~cast(usize,128))|cast(usize,64),0,0);usize scene=sh28_os(host,187,design.scene_host,0,0,flags,0,0);if owned {sh36_scene_end(host,gui);design.paint_depth=0;sh28_os(host,102,gui.window,sh28_address(key.data),0,0,0,0);}sh28_free(key);if frame==0 || scene==0 {return 0;}return 1;
}
unsafe void sh36_normalize_edit(ref Sh28Bytes buffer) {
    usize read=0;usize written=0;while read<buffer.length {if buffer.length-read>=8 {usize chunk=memory.load_usize(buffer.data+read);usize probe=chunk^cast(usize,940422246894996749);usize low_bits=9187201950435737471;if ~(((probe&low_bits)+low_bits)|probe|low_bits)==0 {memory.store_usize(buffer.data+written,chunk);read=read+8;written=written+8;continue;}}
        byte character=*(buffer.data+read);if character!=cast(byte,13) {*(buffer.data+written)=character;written=written+1;}read=read+1;
    }buffer.length=written;*(buffer.data+written)=cast(byte,0);
}
unsafe usize sh36_matching_prefix(ptr byte first,ptr byte second,usize limit) {
    usize matched=0;while limit-matched>=8 && memory.load_usize(first+matched)==memory.load_usize(second+matched) {matched=matched+8;}while matched<limit && *(first+matched)==*(second+matched) {matched=matched+1;}return matched;
}
unsafe usize sh36_matching_suffix(ptr byte first,usize first_length,ptr byte second,usize second_length,usize limit) {
    usize matched=0;while limit-matched>=8 && memory.load_usize(first+first_length-matched-8)==memory.load_usize(second+second_length-matched-8) {matched=matched+8;}while matched<limit && *(first+first_length-matched-1)==*(second+second_length-matched-1) {matched=matched+1;}return matched;
}
