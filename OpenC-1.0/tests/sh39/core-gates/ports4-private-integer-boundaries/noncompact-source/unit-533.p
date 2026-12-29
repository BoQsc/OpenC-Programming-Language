import system.memory;
import system.text;

unsafe void sh31_move(ref Sh28Host host,ref Sh28Gui gui,usize window,usize left,usize top,usize width,usize height) {
    ptr byte bounds=memory.alloc(16);sh28_workbench_zero(bounds,16);
    bool measured=sh28_os(host,154,window,sh28_address(bounds),0,0,0,0)!=0;
    if measured {sh28_os(host,186,0,gui.window,sh28_address(bounds),2,0,0);}
    bool same=measured && sh28_read32(bounds,0)==left && sh28_read32(bounds,4)==top && sh28_read32(bounds,8)==left+width && sh28_read32(bounds,12)==top+height;
    memory.free(bounds);if same {return;}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if design.layout_queue {ptr Sh34Placement entry=sh34_placement(design,window);if entry!=null {(*entry).left=left;(*entry).top=top;(*entry).width=width;(*entry).height=height;(*entry).move=true;return;}}
    usize flags=276;if design.arranging {flags=284;}sh28_os12(host,72,window,0,left,top,width,height,flags,0,0,0,0,0);
}
unsafe void sh31_visible(ref Sh28Host host,usize window,bool shown) {bool visible=(sh28_os(host,142,window,4294967280,0,0,0,0)&268435456)!=0;if visible==shown {return;}usize command=0;if shown {command=4;}sh28_os(host,40,window,command,0,0,0,0);}
unsafe void sh31_caption(ref Sh28Host host,usize window,text value) {
    usize units=sh28_os(host,37,window,0,0,0,0,0);Sh28Bytes previous=sh28_bytes(units*3+4);sh28_gui_get_text(host,window,previous);bool same=previous.ok && text.equal(sh28_view(previous),value);sh28_free(previous);if !same {sh28_gui_text(host,window,value);}
}
unsafe usize sh31_line_height(ref Sh28Host host,ref Sh28Gui gui) {
    usize dc=sh28_os(host,114,gui.editor,0,0,0,0,0);if dc==0 {return 19*gui.dpi/96;}usize height=sh31_line_height_dc(host,gui,dc);sh28_os(host,115,gui.editor,dc,0,0,0,0);return height;
}
unsafe usize sh31_line_height_dc(ref Sh28Host host,ref Sh28Gui gui,usize dc) {
    usize previous=sh28_os(host,116,dc,gui.font,0,0,0,0);
    ptr byte metrics=memory.alloc(64);sh28_workbench_zero(metrics,64);usize height=19*gui.dpi/96;if sh28_os(host,117,dc,sh28_address(metrics),0,0,0,0)!=0 {height=sh28_read32(metrics,0)+sh28_read32(metrics,16);}
    memory.free(metrics);if previous!=0 {sh28_os(host,116,dc,previous,0,0,0,0);}if height==0 {height=1;}return height;
}
unsafe void sh31_status_layout(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    if gui.design==null {sh28_gui_status_layout(host,workbench,gui);return;}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize width=gui.width;usize detail_width=sh31_density_value(design,270,300)*gui.dpi/96;usize icon_width=sh31_density_value(design,26,32)*gui.dpi/96;usize bottom=sh31_density_value(design,22,26)*gui.dpi/96;
    usize stroke=gui.dpi/96;if stroke==0 {stroke=1;}usize top=gui.height-bottom+stroke;usize height=bottom-stroke;
    usize text_height=height-3*gui.dpi/96;
    if detail_width>width/3 {detail_width=width/3;}usize available=width-detail_width-icon_width*2;
    usize notice_width=sh28_gui_status_width(host,workbench,gui)+8*gui.dpi/96;if notice_width>available/2 {notice_width=available/2;}usize guide_left=icon_width+notice_width+10*gui.dpi/96;usize right=width-detail_width-icon_width;
    sh31_move(host,gui,design.status_icon,0,top,icon_width,height);sh31_move(host,gui,gui.status_window,icon_width,top,notice_width,text_height);
    sh31_move(host,gui,gui.status_separator,icon_width+notice_width,gui.height-bottom+4*gui.dpi/96,2*gui.dpi/96,bottom-8*gui.dpi/96);
    usize guide_right=right-10*gui.dpi/96;if guide_right>guide_left {sh31_move(host,gui,gui.guide,guide_left,top,guide_right-guide_left,text_height);}
    sh31_move(host,gui,design.details,right,top,detail_width,text_height);sh31_move(host,gui,design.notification,width-icon_width,top,icon_width,height);
}
unsafe void sh31_close_position(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.tab_count==0 || gui.dpi==0 {return;}
    ptr byte bounds=memory.alloc(16);sh28_workbench_zero(bounds,16);
    if sh28_os(host,34,gui.tabs,4874,gui.tab_active,sh28_address(bounds),0,0)!=0 {
        ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize sidebar=design.sidebar*gui.dpi/96;
        usize right=sh28_read32(bounds,8);usize top=sh28_read32(bounds,4);usize height=sh28_read32(bounds,12)-top;
        usize close=sh31_close_width(design)*gui.dpi/96;sh31_move(host,gui,gui.close_tab,sidebar+right-close,sh31_tab_top(design,gui.dpi)+top,close,height);
    }memory.free(bounds);
}
unsafe void sh31_layout(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {

    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.arranging || (gui.geometry_pending && !design.paint_committing) {return;}
    sh28_os(host,39,gui.window,sh28_address(host.scratch),0,0,0,0);usize width=sh28_read32(host.scratch,8);usize height=sh28_read32(host.scratch,12);
    usize dpi=sh28_os(host,48,gui.window,0,0,0,0,0);if dpi==0 {dpi=96;}
    if width==gui.width && height==gui.height && dpi==gui.dpi {return;}
    if width<400*dpi/96 || height<360*dpi/96 {return;}
    gui.width=width;gui.height=height;design.arranging=true;if design.scene_host!=0 {sh31_move(host,gui,design.scene_host,0,0,width,height);}if design.paint_depth>0 {sh36_scene_begin(host,gui);}sh34_layout_begin(design);design.syntax_local=false;design.syntax_full=true;
    usize stroke=dpi/96;if stroke==0 {stroke=1;}
    if dpi!=gui.dpi {

        usize old=gui.font;gui.font=sh31_code_font(host,dpi,design.font_size);gui.dpi=dpi;
        if design.ui_font!=0 {sh28_os(host,61,design.ui_font,0,0,0,0,0);sh28_os(host,61,design.bold_font,0,0,0,0,0);sh28_os(host,61,design.small_font,0,0,0,0,0);}
        usize ui_size=sh31_density_value(design,13,16);design.ui_font=sh31_font(host,dpi,ui_size,false);design.bold_font=sh31_font(host,dpi,ui_size,true);design.small_font=sh31_font(host,dpi,sh31_density_value(design,12,13),false);
        usize index=0;while index<17 {sh28_os(host,34,memory.load_usize(gui.buttons+index*8),48,design.ui_font,1,0,0);index=index+1;}
        sh28_os(host,34,gui.editor,48,gui.font,1,0,0);sh28_os(host,34,gui.terminal,48,gui.font,1,0,0);sh28_os(host,34,gui.command,48,gui.font,1,0,0);
        sh28_os(host,34,gui.browser,48,design.ui_font,1,0,0);sh28_os(host,34,gui.tabs,48,design.bold_font,1,0,0);sh28_os(host,34,design.search,48,design.ui_font,1,0,0);
        sh28_os(host,34,gui.guide,48,design.small_font,1,0,0);sh28_os(host,34,gui.status_window,48,design.small_font,1,0,0);sh28_os(host,34,design.details,48,design.small_font,1,0,0);
        sh28_os(host,34,gui.command_label,48,design.small_font,1,0,0);sh28_os(host,34,design.session_close,48,design.ui_font,1,0,0);if old!=0 {sh28_os(host,61,old,0,0,0,0,0);}
        sh28_os(host,34,gui.tabs,4905,0,(sh31_density_value(design,140,160)*dpi/96)|((sh31_density_value(design,26,34)*dpi/96)<<16),0,0);
        design.syntax_due=1;
        sh31_tree_images(host,gui);
    }
    usize toolbar=sh31_density_value(design,40,56)*dpi/96;usize integration=sh31_density_value(design,30,42)*dpi/96;usize tab_height=sh31_density_value(design,30,42)*dpi/96;usize bottom=sh31_density_value(design,22,26)*dpi/96;

    usize source_top=toolbar+integration+tab_height;usize sidebar=design.sidebar*dpi/96;
    if sidebar>width/2 {sidebar=width/2;}if sidebar<150*dpi/96 {sidebar=150*dpi/96;}design.sidebar=sidebar*96/dpi;
    usize available=width-24*dpi/96-44*dpi/96-160*dpi/96-56*dpi/96;usize used=0;usize left=sh31_density_value(design,10,12)*dpi/96;usize slot=0;
    while slot<6 {
        usize action=7;usize logical_width=sh31_density_value(design,94,116);
        if slot==1 {action=2;logical_width=sh31_density_value(design,86,104);}if slot==2 {action=1;logical_width=sh31_density_value(design,86,104);}if slot==3 {action=0;logical_width=sh31_density_value(design,86,104);}if slot==4 {action=6;logical_width=sh31_density_value(design,78,94);}if slot==5 {action=8;logical_width=sh31_density_value(design,92,110);}
        usize nominal_total=sh31_density_value(design,522,632);usize button_width=logical_width*dpi/96;if available<nominal_total*dpi/96 {button_width=logical_width*available/nominal_total;}
        sh31_move(host,gui,memory.load_usize(gui.buttons+action*8),left,sh31_density_value(design,4,6)*dpi/96,button_width,toolbar-sh31_density_value(design,8,12)*dpi/96);left=left+button_width+sh31_density_value(design,6,8)*dpi/96;used=left;slot=slot+1;
    }
    usize settings_width=sh31_density_value(design,30,36)*dpi/96;usize search_right=width-settings_width-20*dpi/96;usize search_left=used;usize search_limit=sh31_density_value(design,320,400)*dpi/96;if search_right>search_left+search_limit {search_left=search_right-search_limit;}usize search_height=sh31_density_value(design,28,32)*dpi/96;usize search_top=(toolbar-search_height)/2;
    usize search_inset=3*dpi/96;if search_right>search_left+search_inset*2 {sh31_move(host,gui,design.search,search_left+search_inset,search_top+search_inset,search_right-search_left-search_inset*2,search_height-search_inset*2);sh31_move(host,gui,design.search_hint,search_left+search_inset,search_top+search_inset,search_right-search_left-search_inset*2,search_height-search_inset*2);}
    sh31_move(host,gui,design.settings,width-settings_width-8*dpi/96,4*dpi/96,settings_width,toolbar-8*dpi/96);
    usize shell_width=width-16*dpi/96;usize shell_limit=sh31_density_value(design,500,640)*dpi/96;if shell_width>shell_limit {shell_width=shell_limit;}usize shell=0;while shell<2 {usize action=13;if shell==1 {action=16;}sh31_move(host,gui,memory.load_usize(gui.buttons+action*8),8*dpi/96+shell*shell_width/2,toolbar,shell_width/2,integration-stroke);shell=shell+1;}
    sh34_visible(host,gui,memory.load_usize(gui.buttons+88),false);sh34_visible(host,gui,memory.load_usize(gui.buttons+96),false);
    sh34_visible(host,gui,memory.load_usize(gui.buttons+24),false);sh34_visible(host,gui,memory.load_usize(gui.buttons+32),false);sh34_visible(host,gui,memory.load_usize(gui.buttons+40),false);sh34_visible(host,gui,memory.load_usize(gui.buttons+80),false);
    sh34_visible(host,gui,memory.load_usize(gui.buttons+72),false);
    sh31_move(host,gui,design.project_header,8*dpi/96,toolbar+integration+stroke,sidebar-84*dpi/96,tab_height-stroke*2);
    sh31_move(host,gui,design.add_button,sidebar-72*dpi/96,toolbar+integration+stroke,32*dpi/96,tab_height-stroke*2);sh31_move(host,gui,design.project_menu,sidebar-38*dpi/96,toolbar+integration+stroke,32*dpi/96-stroke,tab_height-stroke*2);
    sh31_move(host,gui,memory.load_usize(gui.buttons+120),8*dpi/96,source_top,sidebar-16*dpi/96,sh31_density_value(design,20,24)*dpi/96);
    sh31_move(host,gui,gui.browser,8*dpi/96,source_top+sh31_density_value(design,22,26)*dpi/96,sidebar-16*dpi/96,height-source_top-bottom-sh31_density_value(design,30,34)*dpi/96);
    sh31_move(host,gui,gui.tabs,sidebar,toolbar+integration,width-sidebar,tab_height);
    sh31_move(host,gui,design.vertical_split,sidebar-8*dpi/96,toolbar+integration,8*dpi/96,height-toolbar-integration-bottom);
    usize working_height=height-source_top-bottom;usize editor_height=(working_height-6*dpi/96)*design.editor_ratio/100;
    usize required_panel=sh31_density_value(design,36,46)*dpi/96+sh31_line_height(host,gui)*6;if design.panel==1 {required_panel=required_panel+32*dpi/96;}
    if working_height>required_panel+120*dpi/96 && editor_height>working_height-required_panel {editor_height=working_height-required_panel;}
    usize panel_top=source_top+editor_height+6*dpi/96;usize header=sh31_density_value(design,30,40)*dpi/96;usize command_height=0;if design.panel==1 {command_height=32*dpi/96;}
    sh31_move(host,gui,design.horizontal_split,sidebar,source_top+editor_height,width-sidebar,6*dpi/96);
    usize gutter=sh31_density_value(design,40,48)*dpi/96;sh31_move(host,gui,design.gutter,sidebar+stroke,source_top+stroke,gutter-stroke,editor_height-stroke*2);
    sh31_move(host,gui,gui.editor,sidebar+gutter,source_top+stroke,width-sidebar-gutter-8*dpi/96-stroke,editor_height-stroke*2);
    usize panel_width=width-sidebar-16*dpi/96-stroke*2;usize panel_used=0;usize panel_index=0;
    usize panel_total=224;if design.session_open {panel_total=408;}if design.panel==1 {panel_total=548;}
    while panel_index<6 {
        usize nominal=80;usize button=design.output_button;bool visible=true;
        if panel_index==1 {nominal=156;button=design.repl_button;visible=design.session_open;}
        if panel_index==2 {nominal=112;button=design.program_button;visible=design.panel==1;}
        if panel_index==3 {nominal=28;button=design.session_close;visible=design.panel==1;}
        if panel_index==4 {nominal=72;button=design.clear_button;}if panel_index==5 {nominal=72;button=design.copy_button;}
        sh34_visible(host,gui,button,visible);
        if visible {usize button_width=nominal*dpi/96;if panel_width<panel_total*dpi/96 {button_width=nominal*panel_width/panel_total;}
            usize button_left=sidebar+8*dpi/96+stroke+panel_used;if panel_index>=4 && panel_width>=panel_total*dpi/96 {button_left=width-(8+(6-panel_index)*72)*dpi/96-stroke;}
            sh31_move(host,gui,button,button_left,panel_top+stroke,button_width,header-stroke*2);panel_used=panel_used+button_width;
        }panel_index=panel_index+1;
    }
    sh31_move(host,gui,gui.terminal,sidebar+8*dpi/96+stroke,panel_top+header,width-sidebar-16*dpi/96-stroke*2,height-bottom-panel_top-header-command_height-6*dpi/96-stroke);
    sh34_visible(host,gui,gui.output_label,false);sh34_visible(host,gui,gui.command,design.panel==1);sh34_visible(host,gui,gui.command_label,design.panel==1);
    if design.panel==1 {sh31_move(host,gui,gui.command_label,sidebar+8*dpi/96+stroke,height-bottom-command_height-6*dpi/96,110*dpi/96,command_height-stroke);sh31_move(host,gui,gui.command,sidebar+118*dpi/96,height-bottom-command_height-6*dpi/96,width-sidebar-126*dpi/96-stroke,command_height-stroke);}
    sh31_status_layout(host,workbench,gui);sh31_close_position(host,gui);
    sh34_layout_commit(host,design);
    ptr byte format_rectangle=memory.alloc(16);sh31_rect(format_rectangle,8*dpi/96,4*dpi/96,width-sidebar-gutter-24*dpi/96,editor_height-8*dpi/96);sh28_os(host,34,gui.editor,180,0,sh28_address(format_rectangle),0,0);memory.free(format_rectangle);

    usize columns=(width-sidebar-16*dpi/96)/sh28_gui_character_width(host,gui);usize rows=(height-bottom-panel_top-header-command_height)/sh31_line_height(host,gui);
    if columns>240 {columns=240;}if columns<1 {columns=1;}if rows>100 {rows=100;}if rows<1 {rows=1;}
    sh28_terminal_resize(workbench.terminal,columns,rows);sh28_terminal_resize(design.repl_terminal,columns,rows);sh28_child_resize(host,workbench.program,columns,rows);
    gui.terminal_generation=0;design.panel_generation=~cast(usize,0);sh31_scrollbars_tick(host,gui);design.arranging=false;sh31_panel_tick(host,workbench,gui);if !design.theme_changing && design.paint_depth==0 {sh36_redraw(host,gui,389);}
}
unsafe bool sh31_draw_tab(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,ptr byte item) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize index=sh28_read32(item,8);if index>=gui.tab_count {return true;}
    usize dc=memory.load_usize(item+32);usize left=sh28_read32(item,40);usize top=sh28_read32(item,44);usize width=sh28_read32(item,48)-left;usize height=sh28_read32(item,52)-top;
    usize brush=design.background;if index==gui.tab_active {brush=design.paper;}sh31_fill(host,dc,brush,left,top,width,height);
    usize size=sh31_density_value(design,14,18)*gui.dpi/96;sh31_icon_draw(host,design,dc,"code",left+sh31_density_value(design,8,12)*gui.dpi/96,top+(height-size)/2,size);
    ref Sh28GuiTab tab=*sh28_gui_tab_at(gui,index);usize offset=sh31_density_value(design,30,40)*gui.dpi/96;usize close=sh31_close_width(design)*gui.dpi/96;
    if width>offset+close {sh31_label(host,dc,sh28_view(tab.label),left+offset,top,width-offset-close,height,sh31_tone(design,1515561),design.bold_font,34852);}
    if index==gui.tab_active {sh31_fill(host,dc,design.blue,left,top+height-3,width,3);}else {usize close_size=sh31_close_icon_size(design)*gui.dpi/96;sh31_icon_draw(host,design,dc,"close",left+width-close+(close-close_size)/2,top+(height-close_size)/2,close_size);}
    return true;
}
