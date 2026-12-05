import system.memory;
import system.text;
import system.process;

struct Sh34Placement {usize window;usize left;usize top;usize width;usize height;usize visibility;bool move;}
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
        ref Sh34Placement entry=*reinterpret(ptr Sh34Placement,design.layout_ops+index*size_of(Sh34Placement));usize flags=cast(usize,28)|entry.visibility;if !entry.move {flags=flags|3;}
        batch=sh28_os12(host,207,batch,entry.window,0,entry.left,entry.top,entry.width,entry.height,flags,0,0,0,0);index=index+1;
    }
    bool committed=false;if batch!=0 {committed=sh28_os(host,208,batch,0,0,0,0,0)!=0;}
    if !committed {index=0;while index<design.layout_count {ref Sh34Placement entry=*reinterpret(ptr Sh34Placement,design.layout_ops+index*size_of(Sh34Placement));usize flags=cast(usize,28)|entry.visibility;if !entry.move {flags=flags|3;}sh28_os12(host,72,entry.window,0,entry.left,entry.top,entry.width,entry.height,flags,0,0,0,0,0);index=index+1;}}
    design.layout_count=0;
}
unsafe void sh34_visible(ref Sh28Host host,ref Sh28Gui gui,usize window,bool shown) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if !design.layout_queue {sh31_visible(host,window,shown);return;}
    bool current=(sh28_os(host,142,window,4294967280,0,0,0,0)&268435456)!=0;if current==shown {return;}
    ptr Sh34Placement entry=sh34_placement(design,window);if entry==null {sh31_visible(host,window,shown);return;}(*entry).visibility=128;if shown {(*entry).visibility=64;}
}
unsafe void sh34_free(ref Sh28Gui gui) {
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
