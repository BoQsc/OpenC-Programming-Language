import system.memory;
import system.text;
import system.process;

struct Sh34Placement {usize window;usize left;usize top;usize width;usize height;usize visibility;bool move;}
unsafe isize sh34_scene_coordinate(ptr byte data,usize offset) {usize value=sh28_read32(data,offset);isize signed_value=cast(isize,value);if value>=2147483648 {signed_value=signed_value-4294967296;}return signed_value;}
unsafe void sh34_geometry_prepare(ref Sh28Host host,ref Sh28Gui gui,usize position) {
    ptr byte proposed=sh28_pointer(position);usize flags=sh28_read32(proposed,32);if (flags&1)!=0 || gui.geometry_pending {return;}ptr byte rectangle=memory.alloc(16);scope memory.free(rectangle);if sh28_os(host,154,gui.window,sh28_address(rectangle),0,0,0,0)==0 {return;}
    isize width=sh34_scene_coordinate(rectangle,8)-sh34_scene_coordinate(rectangle,0);isize height=sh34_scene_coordinate(rectangle,12)-sh34_scene_coordinate(rectangle,4);if width==cast(isize,sh28_read32(proposed,24)) && height==cast(isize,sh28_read32(proposed,28)) {return;}
    sh28_u32(proposed,32,flags|cast(usize,256));gui.geometry_pending=true;sh34_geometry_begin(host,gui);Sh28Bytes key=sh28_wide("OpenC.Geometry.Pending.v1");sh28_os(host,101,gui.window,sh28_address(key.data),1,0,0,0);sh28_free(key);
}
unsafe void sh34_geometry_complete(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    if !gui.geometry_pending {return;}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.paint_committing {return;}design.paint_committing=true;if design.size_state!=1 {if gui.reference {sh32_layout(host,gui);}else {sh31_layout(host,workbench,gui);}}sh34_geometry_end(host,gui);design.paint_committing=false;gui.geometry_pending=false;Sh28Bytes key=sh28_wide("OpenC.Geometry.Pending.v1");sh28_os(host,102,gui.window,sh28_address(key.data),0,0,0,0);sh28_free(key);
}
unsafe void sh34_geometry_begin(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.paint_depth==0 {design.paint_started=sh28_os(host,27,0,0,0,0,0,0);design.paint_dc=sh28_os(host,114,gui.window,0,0,0,0,0);if design.paint_dc==0 {return;}design.paint_count=design.paint_count+1;Sh28Bytes count_key=sh28_wide("OpenC.Paint.Geometry.Count.v1");sh28_os(host,101,gui.window,sh28_address(count_key.data),design.paint_count,0,0,0);sh28_free(count_key);Sh28Bytes key=sh28_wide("OpenC.Paint.Transaction.v1");sh28_os(host,101,gui.window,sh28_address(key.data),1,0,0,0);sh28_free(key);}design.paint_depth=design.paint_depth+1;
}
unsafe void sh34_geometry_end(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.paint_depth==0 {return;}if design.paint_depth>1 {design.paint_depth=design.paint_depth-1;return;}
    sh31_scrollbars_tick(host,gui);sh28_os(host,187,gui.window,0,0,1413,0,0);sh28_os(host,211,0,0,0,0,0,0);sh28_os(host,115,gui.window,design.paint_dc,0,0,0,0);design.paint_dc=0;design.paint_depth=0;Sh28Bytes key=sh28_wide("OpenC.Paint.Transaction.v1");sh28_os(host,102,gui.window,sh28_address(key.data),0,0,0,0);sh28_free(key);
    usize elapsed=sh28_os(host,27,0,0,0,0,0,0)-design.paint_started;if elapsed>design.paint_max {design.paint_max=elapsed;}Sh28Bytes timing_key=sh28_wide("OpenC.Paint.Geometry.Max.v1");sh28_os(host,101,gui.window,sh28_address(timing_key.data),design.paint_max+1,0,0,0);sh28_free(timing_key);
}
unsafe bool sh34_startup_hold(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.window==0 {return false;}sh28_host_bind(host,210,"dwmapi.dll","DwmSetWindowAttribute");sh28_host_bind(host,211,"gdi32.dll","GdiFlush");
    if memory.load_usize(host.api+210*8)==0 || memory.load_usize(host.api+211*8)==0 {return false;}ptr byte enabled=memory.alloc(4);scope memory.free(enabled);sh28_u32(enabled,0,1);
    usize result=sh28_os(host,210,gui.window,13,sh28_address(enabled),4,0,0);if cast(u32,result)>=2147483648 {return false;}sh28_os(host,210,gui.window,3,sh28_address(enabled),4,0,0);return true;
}
unsafe bool sh34_startup_present(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.startup_presented {return true;}if !gui.startup_held || gui.design==null || gui.dpi==0 {return false;}
    sh31_frame_theme(host,gui);sh31_scrollbars_tick(host,gui);if sh28_os(host,187,gui.window,0,0,1413,0,0)==0 || sh28_os(host,211,0,0,0,0,0,0)==0 {return false;}
    Sh28Bytes property=sh28_wide("OpenC.Presentation.Ready.v1");if sh28_os(host,101,gui.window,sh28_address(property.data),1,0,0,0)==0 {sh28_free(property);return false;}sh28_free(property);
    ptr byte disabled=memory.alloc(4);scope memory.free(disabled);sh28_u32(disabled,0,0);usize result=sh28_os(host,210,gui.window,13,sh28_address(disabled),4,0,0);if cast(u32,result)>=2147483648 {return false;}if cast(u32,sh28_os(host,210,gui.window,3,sh28_address(disabled),4,0,0))>=2147483648 {return false;}
    Sh28Bytes transitions=sh28_wide("OpenC.Transitions.Native.v1");usize marked=sh28_os(host,101,gui.window,sh28_address(transitions.data),1,0,0,0);sh28_free(transitions);if marked==0 {return false;}gui.startup_presented=true;return true;
}
unsafe ptr Sh34Placement sh34_placement(ref Sh31Design design,usize window) {
    usize index=0;while index<design.layout_count {ptr Sh34Placement found=reinterpret(ptr Sh34Placement,design.layout_ops+index*size_of(Sh34Placement));if (*found).window==window {return found;}index=index+1;}
    if design.layout_count>=128 {return null;}ptr Sh34Placement entry=reinterpret(ptr Sh34Placement,design.layout_ops+design.layout_count*size_of(Sh34Placement));sh28_workbench_zero(reinterpret(ptr byte,entry),size_of(Sh34Placement));(*entry).window=window;design.layout_count=design.layout_count+1;return entry;
}
unsafe void sh34_layout_begin(ref Sh31Design design) {
    if design.layout_ops==null {design.layout_ops=memory.alloc(128*size_of(Sh34Placement));}
    design.layout_count=0;design.layout_queue=design.layout_ops!=null;
}
unsafe void sh34_layout_commit(ref Sh28Host host,ref Sh31Design design) {
    design.layout_queue=false;if design.layout_count==0 {return;}usize batch=sh28_os(host,206,design.layout_count,0,0,0,0,0);usize index=0;
    while batch!=0 && index<design.layout_count {
        ref Sh34Placement entry=*reinterpret(ptr Sh34Placement,design.layout_ops+index*size_of(Sh34Placement));usize flags=cast(usize,284)|entry.visibility;if !entry.move {flags=flags|3;}
        batch=sh28_os12(host,207,batch,entry.window,0,entry.left,entry.top,entry.width,entry.height,flags,0,0,0,0);index=index+1;
    }
    bool committed=false;if batch!=0 {committed=sh28_os(host,208,batch,0,0,0,0,0)!=0;}
    if !committed {index=0;while index<design.layout_count {ref Sh34Placement entry=*reinterpret(ptr Sh34Placement,design.layout_ops+index*size_of(Sh34Placement));usize flags=cast(usize,284)|entry.visibility;if !entry.move {flags=flags|3;}sh28_os12(host,72,entry.window,0,entry.left,entry.top,entry.width,entry.height,flags,0,0,0,0,0);index=index+1;}}
    design.layout_count=0;
}
unsafe void sh34_visible(ref Sh28Host host,ref Sh28Gui gui,usize window,bool shown) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if !design.layout_queue {sh31_visible(host,window,shown);return;}
    bool current=(sh28_os(host,142,window,4294967280,0,0,0,0)&268435456)!=0;if current==shown {return;}
    ptr Sh34Placement entry=sh34_placement(design,window);if entry==null {sh31_visible(host,window,shown);return;}(*entry).visibility=128;if shown {(*entry).visibility=64;}
}
unsafe void sh34_free(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design presentation=*reinterpret(ptr Sh31Design,gui.design);if presentation.paint_dc!=0 {sh28_os(host,115,gui.window,presentation.paint_dc,0,0,0,0);presentation.paint_dc=0;presentation.paint_depth=0;}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.layout_ops!=null {memory.free(design.layout_ops);design.layout_ops=null;}
}
unsafe void sh34_theme_register(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.profile_token==0 {gui.profile_token=sh28_gui_profile(host);}Sh28Bytes property=sh28_wide("OpenC.Theme.Profile.v1");sh28_os(host,101,gui.window,sh28_address(property.data),gui.profile_token,0,0,0);sh28_free(property);
}
unsafe void sh34_theme_notify(ref Sh28Host host,ref Sh28Gui gui) {
    Sh28Bytes kind=sh28_wide("OpenC.SH28.Workbench.v1");Sh28Bytes property=sh28_wide("OpenC.Theme.Profile.v1");usize window=0;usize count=0;usize night=0;if (*reinterpret(ptr Sh31Design,gui.design)).night {night=1;}
    Sh28GuiFileId identity=sh28_gui_file_id(host,process.executable_path());
    while count<256 {window=sh28_os(host,99,0,window,sh28_address(kind.data),0,0,0);if window==0 {break;}
        if window!=gui.window && sh28_os(host,100,window,sh28_address(property.data),0,0,0,0)==gui.profile_token && sh28_gui_peer(host,window,identity) {sh28_os(host,110,window,32797,night,0,0,0);}
        count=count+1;
    }sh28_free(kind);sh28_free(property);
}
unsafe void sh34_theme_receive(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize value) {
    if value>1 {return;}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);bool night=value==1;if night!=design.night {design.night=night;sh31_theme_apply(host,workbench,gui);}
}
