import system.memory;
import system.text;

struct Sh31Message {bool handled;usize value;}
unsafe Sh31Message sh31_message(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize window,usize message,usize first,usize second) {
    if gui.design==null {return Sh31Message{handled=false,value=0};}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if window!=gui.window {
        usize control=sh28_os(host,172,window,0,0,0,0,0);usize original=design.button_proc;
        if message==20 && window!=gui.editor && window!=gui.tabs {return Sh31Message{handled=true,value=1};}
        if window==gui.editor {
            original=design.editor_proc;
            if message==277 || message==276 || message==522 || message==526 || message==161 {design.scroll_due=sh28_os(host,27,0,0,0,0,0,0)+150;}
            if (message==522 || message==526) && (first&12)==0 && sh31_editor_wheel(host,gui,message,first) {return Sh31Message{handled=true,value=0};}
            if message==770 {sh31_paste(host,workbench,gui);return Sh31Message{handled=true,value=0};}
            if message==772 {sh28_gui_action(host,workbench,gui,3);return Sh31Message{handled=true,value=0};}
        }else if window==gui.tabs {
            original=design.tab_proc;
            if message==514 {
                usize horizontal=second&65535;usize vertical=(second>>16)&65535;ptr byte rectangle=memory.alloc(16);usize index=0;
                while index<gui.tab_count {
                    sh28_workbench_zero(rectangle,16);sh28_os(host,34,gui.tabs,4874,index,sh28_address(rectangle),0,0);
                    usize right=sh28_read32(rectangle,8);usize left=sh28_read32(rectangle,0);
                    usize close=sh31_close_width(design)*gui.dpi/96;if right>=close && horizontal>=left && horizontal>=right-close && horizontal<right && vertical>=sh28_read32(rectangle,4) && vertical<sh28_read32(rectangle,12) {design.pending_close=index;break;}index=index+1;
                }memory.free(rectangle);
            }
        }else if control==224 || control==225 {
            original=design.static_proc;
            if message==513 {design.dragging=control-223;sh28_os(host,151,gui.window,0,0,0,0,0);return Sh31Message{handled=true,value=0};}
        }else if message==513 && (control==100 || control==101 || control==102) {
            sh28_os(host,39,window,sh28_address(host.scratch),0,0,0,0);usize width=sh28_read32(host.scratch,8);
            if width>20*gui.dpi/96 && (second&65535)>width-20*gui.dpi/96 {sh31_popup(host,workbench,gui,window,control);return Sh31Message{handled=true,value=0};}
        }
        usize result=sh28_os(host,171,original,window,message,first,second,0);
        if window==gui.editor && (message==277 || message==276 || message==522 || message==526 || message==256 || message==258) {sh28_os(host,73,design.gutter,0,0,0,0,0);}
        return Sh31Message{handled=true,value=result};
    }
    if message==43 {bool drawn=sh31_draw_item(host,workbench,gui,second);return Sh31Message{handled=drawn,value=1};}
    if message==5 {if first!=1 {sh31_layout(host,workbench,gui);}return Sh31Message{handled=true,value=0};}
    if message==20 {
        sh28_os(host,39,gui.window,sh28_address(host.scratch),0,0,0,0);sh28_os(host,129,first,sh28_address(host.scratch),design.background,0,0,0);sh31_chrome(host,gui,first);return Sh31Message{handled=true,value=1};
    }
    if message==312 || message==306 || message==308 {
        usize brush=design.background;usize color=16185339;if second==gui.editor || second==gui.browser || second==design.search {brush=design.paper;color=16777215;}
        usize foreground=1515561;if second==gui.terminal {brush=design.dark;color=sh28_default_bg();foreground=sh28_default_fg();}
        sh28_os(host,130,first,sh28_rgb_windows(foreground),0,0,0,0);sh28_os(host,131,first,sh28_rgb_windows(color),0,0,0,0);return Sh31Message{handled=true,value=brush};
    }
    if message==273 && (first>>16)==0 && (first&65535)>=214 && (first&65535)<=228 {bool acted=sh31_action(host,workbench,gui,first&65535);return Sh31Message{handled=acted,value=0};}
    if message==78 && second!=0 {
        ptr byte notice=sh28_pointer(second);usize source=memory.load_usize(notice);usize code=sh28_read32(notice,16);
        if source==gui.browser && (code==4294966845 || code==4294966842) {design.pending_tree=memory.load_usize(notice+136);design.tree_action=sh28_read32(notice,24);return Sh31Message{handled=true,value=0};}
    }
    if message==512 && design.dragging!=0 {
        if design.dragging==1 {usize side=second&65535;usize minimum=150*gui.dpi/96;if side<minimum {side=minimum;}if side>gui.width/2 {side=gui.width/2;}design.sidebar=side*96/gui.dpi;}
        else {usize vertical=(second>>16)&65535;usize top=sh31_source_top(design,gui.dpi);usize available=gui.height-top-sh31_density_value(design,22,26)*gui.dpi/96;usize ratio=20;if vertical>top {ratio=(vertical-top)*100/available;}if ratio<20 {ratio=20;}if ratio>85 {ratio=85;}design.editor_ratio=ratio;}
        gui.width=0;sh31_layout(host,workbench,gui);return Sh31Message{handled=true,value=0};
    }
    if message==514 && design.dragging!=0 {design.dragging=0;sh28_os(host,152,0,0,0,0,0,0);sh31_settings_save(host,design);return Sh31Message{handled=true,value=0};}
    if message==36 && second!=0 {
        ptr byte limits=sh28_pointer(second);usize dpi=gui.dpi;if dpi==0 {dpi=96;}usize width=640*dpi/96;usize height=480*dpi/96;usize screen_width=sh28_os(host,177,0,0,0,0,0,0);usize screen_height=sh28_os(host,177,1,0,0,0,0,0);
        if screen_width>64 && width>screen_width-32 {width=screen_width-32;}if screen_height>120 && height>screen_height-80 {height=screen_height-80;}sh28_u32(limits,24,width);sh28_u32(limits,28,height);return Sh31Message{handled=true,value=0};
    }
    return Sh31Message{handled=false,value=0};
}
