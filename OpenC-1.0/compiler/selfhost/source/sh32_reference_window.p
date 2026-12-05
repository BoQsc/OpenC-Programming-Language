import system.memory;
import system.text;

unsafe void sh32_save_panes(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh31_setting_write(host,design,"reference_sidebar",design.sidebar);sh31_setting_write(host,design,"reference_editor",design.editor_ratio);
}
unsafe void sh32_menu(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize menu=sh28_os(host,156,0,0,0,0,0,0);if menu==0 {return;}
    sh31_menu_item(host,menu,7300,"Full reference\tF1");sh31_menu_item(host,menu,7301,"Focus search\tCtrl+F");sh28_os(host,157,menu,2048,0,0,0,0);sh31_menu_item(host,menu,7302,"Night mode (shared with editor)");if design.night {sh28_os(host,182,menu,7302,8,0,0,0);}sh31_menu_item(host,menu,7303,"Reset pane sizes");
    ptr byte bounds=memory.alloc(16);sh28_os(host,154,design.project_menu,sh28_address(bounds),0,0,0,0);usize command=sh28_os(host,158,menu,258,sh28_read32(bounds,0),sh28_read32(bounds,12),gui.window,0);memory.free(bounds);sh28_os(host,159,menu,0,0,0,0,0);sh32_command(host,workbench,gui,command);
}
unsafe void sh32_command(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize command) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if command==7300 {sh29_gui_action(host,workbench,gui,0);}
    if command==7301 {sh28_os(host,43,gui.command,0,0,0,0,0);}
    if command==7302 {design.night=!design.night;usize flag=0;if design.night {flag=1;}sh31_setting_write(host,design,"night",flag);sh34_theme_notify(host,gui);sh32_theme(host,workbench,gui);}
    if command==7303 {design.sidebar=330;design.editor_ratio=72;sh32_save_panes(host,gui);gui.width=0;sh32_layout(host,gui);}
}
unsafe Sh31Message sh32_message(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize window,usize message,usize first,usize second) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ref Sh32Reference state=sh32_state(gui);
    if window==gui.window && message==32797 {sh34_theme_receive(host,workbench,gui,first);return Sh31Message{handled=true,value=0};}
    if window!=gui.window {
        usize control=sh28_os(host,172,window,0,0,0,0,0);if control>=230 && control<=235 {return sh31_scroll_message(host,workbench,gui,control-230,message,first,second);}
        usize original=design.button_proc;bool surface=window==gui.editor || window==gui.browser || window==gui.terminal;
        if !surface && message==512 && design.hover!=window {usize previous=design.hover;design.hover=window;if previous!=0 {sh28_os(host,73,previous,0,0,0,0,0);}sh28_os(host,73,window,0,0,0,0,0);ptr byte tracking=memory.alloc(24);sh28_workbench_zero(tracking,24);sh28_u32(tracking,0,24);sh28_u32(tracking,4,2);memory.store_usize(tracking+8,window);sh28_os(host,202,sh28_address(tracking),0,0,0,0,0);memory.free(tracking);}
        if message==675 && design.hover==window {design.hover=0;sh28_os(host,73,window,0,0,0,0,0);}
        usize bit=1;if window==gui.terminal {bit=2;}if window==gui.browser {bit=4;}
        if surface && message==11 && first==0 && (sh28_os(host,142,window,4294967280,0,0,0,0)&268435456)!=0 {design.redraw_mask=design.redraw_mask|bit;}
        if window==gui.editor {original=design.editor_proc;}if window==gui.browser {original=design.tree_proc;}if window==gui.terminal {original=design.terminal_proc;}
        if control==224 || control==225 {
            if message==32 {sh31_split_cursor(host,control-223);return Sh31Message{handled=true,value=1};}
            if message==513 {design.dragging=control-223;sh28_os(host,151,gui.window,0,0,0,0,0);return Sh31Message{handled=true,value=0};}
            if message==256 {bool changed=false;if control==224 && (first==37 || first==39) {usize side=design.sidebar;if first==37 && side>=190 {side=side-10;}if first==39 && side<=590 {side=side+10;}design.sidebar=side;changed=true;}if control==225 && (first==38 || first==40) {usize ratio=design.editor_ratio;if first==38 && ratio>=40 {ratio=ratio-5;}if first==40 && ratio<=80 {ratio=ratio+5;}design.editor_ratio=ratio;changed=true;}if changed {sh32_save_panes(host,gui);gui.width=0;sh32_layout(host,gui);return Sh31Message{handled=true,value=0};}}
        }
        if !surface && message==20 {return Sh31Message{handled=true,value=1};}
        if surface && design.night && !design.arranging && !design.theme_changing && design.paint_depth==0 && !gui.geometry_pending && (message==15 || message==133 || message==791 || message==792) {sh31_scrollbars_tick(host,gui);}
        usize result=sh28_os(host,171,original,window,message,first,second,0);
        if surface && message==11 && first!=0 {design.redraw_mask=design.redraw_mask&~bit;}
        if window==gui.editor && message==794 {sh28_os(host,34,window,1091,0,sh28_rgb_windows(sh31_tone(design,16777215)),0,0);}
        if surface && !design.arranging && !design.theme_changing && design.paint_depth==0 && !gui.geometry_pending && (message==5 || message==71 || message==11 || message==12 || message==276 || message==277 || message==522 || message==526 || message==1246) {sh31_scrollbars_tick(host,gui);}
        return Sh31Message{handled=true,value=result};
    }
    if message==43 {return Sh31Message{handled=sh32_draw(host,gui,second),value=1};}
    if message==74 {return Sh31Message{handled=true,value=sh32_reference_receive(host,gui,first,second)};}
    if message==5 {design.size_state=first;if first!=1 {sh32_layout(host,gui);}return Sh31Message{handled=true,value=0};}
    if (message==24 && first!=0 && !gui.startup_presented) || message==794 || message==798 || message==26 {sh31_frame_theme(host,gui);sh31_scrollbars_tick(host,gui);}
    if message==20 {if design.background!=0 {sh28_os(host,39,gui.window,sh28_address(host.scratch),0,0,0,0);sh28_os(host,129,first,sh28_address(host.scratch),design.background,0,0,0);sh32_chrome(host,gui,first);}return Sh31Message{handled=true,value=1};}
    if message>=306 && message<=312 {usize brush=design.background;usize color=sh31_tone(design,16185339);if second==gui.command || second==gui.browser || second==gui.terminal || second==gui.editor {brush=design.paper;color=sh31_tone(design,16777215);}sh28_os(host,130,first,sh28_rgb_windows(sh31_tone(design,1515561)),0,0,0,0);sh28_os(host,131,first,sh28_rgb_windows(color),0,0,0,0);return Sh31Message{handled=true,value=brush};}
    if message==273 && (first>>16)==0 {usize control=first&65535;
        if control==222 {sh32_menu(host,workbench,gui);return Sh31Message{handled=true,value=0};}
        if control==214 {sh28_os(host,43,gui.browser,0,0,0,0,0);return Sh31Message{handled=true,value=0};}
        if control==207 {sh28_os(host,43,gui.editor,0,0,0,0,0);return Sh31Message{handled=true,value=0};}
        if control==208 {sh29_gui_action(host,workbench,gui,0);return Sh31Message{handled=true,value=0};}
        if control>=7300 && control<=7303 {sh32_command(host,workbench,gui,control);return Sh31Message{handled=true,value=0};}
    }
    if message==78 && second!=0 {ptr byte notice=sh28_pointer(second);if memory.load_usize(notice)==gui.editor && sh28_read32(notice,16)==1803 && sh28_read32(notice,24)==514 {
        usize begin=sh28_gui_byte_at_unit(workbench.document,sh28_read32(notice,44));usize end=sh28_gui_byte_at_unit(workbench.document,sh28_read32(notice,48));
        if end>begin+4 && end<=workbench.document.body.length {text link=project_slice(sh28_view(workbench.document.body),begin+2,end-begin-4);usize topic=sh34_topic_find(gui,link);if topic<4096 {state.pending=topic;}}return Sh31Message{handled=true,value=0};
    }}
    if message==32 && design.dragging!=0 {sh31_split_cursor(host,design.dragging);return Sh31Message{handled=true,value=1};}
    if message==512 && design.dragging!=0 {
        if design.dragging==1 {usize side=second&65535;if side>=32768 {side=0;}side=side*96/gui.dpi;if side<180 {side=180;}if side>600 {side=600;}design.sidebar=side;}
        else {usize vertical=(second>>16)&65535;usize available=gui.height-state.body_top-30*gui.dpi/96;usize ratio=35;if vertical>state.body_top && vertical<32768 {ratio=(vertical-state.body_top)*100/available;}if ratio<35 {ratio=35;}if ratio>85 {ratio=85;}design.editor_ratio=ratio;}
        gui.width=0;sh32_layout(host,gui);return Sh31Message{handled=true,value=0};
    }
    if (message==514 || message==533 || message==31) && design.dragging!=0 {design.dragging=0;sh32_save_panes(host,gui);if sh28_os(host,192,0,0,0,0,0,0)==gui.window {sh28_os(host,152,0,0,0,0,0,0);}return Sh31Message{handled=true,value=0};}
    if message==36 && second!=0 {usize dpi=gui.dpi;if dpi==0 {dpi=96;}ptr byte limits=sh28_pointer(second);usize width=680*dpi/96;usize height=520*dpi/96;usize screen_width=sh28_os(host,177,0,0,0,0,0,0);usize screen_height=sh28_os(host,177,1,0,0,0,0,0);if screen_width>64 && width>screen_width-32 {width=screen_width-32;}if screen_height>120 && height>screen_height-80 {height=screen_height-80;}sh28_u32(limits,24,width);sh28_u32(limits,28,height);return Sh31Message{handled=true,value=0};}
    return Sh31Message{handled=false,value=0};
}
