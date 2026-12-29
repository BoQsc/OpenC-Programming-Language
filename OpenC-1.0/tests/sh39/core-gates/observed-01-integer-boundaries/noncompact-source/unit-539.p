import system.memory;
import system.text;

struct Sh32Reference {
    usize page_header;usize close;usize links_header;usize ready;usize source;
    usize title_font;usize body_font;usize pending;usize body_top;usize split_top;
    Sh28Bytes title;Sh28Bytes origin;
    Sh28Bytes request;bool request_pending;
    usize request_sender;usize request_sequence;
    Sh28Bytes catalog_text;ptr byte catalog;ptr byte catalog_hash;usize catalog_count;
    ptr byte color_spans;usize color_count;bool format_ready;bool presentation_shown;usize presentation_depth;bool presentation_full;
}
unsafe ref Sh32Reference sh32_state(ref Sh28Gui gui) {return *reinterpret(ptr Sh32Reference,(*reinterpret(ptr Sh31Design,gui.design)).reference_state);}
unsafe usize sh32_control(ref Sh28Host host,ref Sh28Gui gui,text kind,text caption,usize id,bool button) {
    usize style=1342177293;if button {style=1342242827;}return sh28_gui_create(host,kind,caption,style,gui.window,id);
}
unsafe bool sh32_init(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    sh28_gui_instance_api(host);sh31_api(host);sh28_host_bind(host,205,"user32.dll","EnableWindow");
    gui.design=memory.alloc(size_of(Sh31Design));sh28_workbench_zero(gui.design,size_of(Sh31Design));sh34_theme_register(host,gui);ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    design.reference_state=memory.alloc(size_of(Sh32Reference));sh28_workbench_zero(design.reference_state,size_of(Sh32Reference));ref Sh32Reference state=sh32_state(gui);
    state.title=sh28_bytes(4096);state.origin=sh28_bytes(4096);state.request=sh28_bytes(1024);state.pending=4096;design.settings_path=sh28_bytes(32768);design.font_size=15;
    if !sh34_catalog_init(gui) {return false;}state.color_spans=memory.alloc(4096*24);
    sh31_settings_load(host,design);design.sidebar=sh31_setting(host,design,"reference_sidebar",330);design.editor_ratio=sh31_setting(host,design,"reference_editor",72);
    if design.sidebar<180 || design.sidebar>600 {design.sidebar=330;}if design.editor_ratio<35 || design.editor_ratio>85 {design.editor_ratio=72;}
    design.blue=sh28_os(host,128,sh28_rgb_windows(556765),0,0,0,0,0);
    if !sh31_icons_init(host,design) {return false;}
    design.project_header=sh32_control(host,gui,"BUTTON","Topics",214,true);design.project_menu=sh32_control(host,gui,"BUTTON","Reference options",222,true);
    state.page_header=sh32_control(host,gui,"BUTTON","Full reference",207,true);state.close=sh32_control(host,gui,"BUTTON","Return to index",208,true);
    state.links_header=sh32_control(host,gui,"STATIC","Related links",227,false);state.ready=sh32_control(host,gui,"STATIC","",228,false);
    state.source=sh32_control(host,gui,"STATIC","OpenC docs",223,false);
    design.vertical_split=sh32_control(host,gui,"BUTTON","Resize topics pane",224,true);design.horizontal_split=sh32_control(host,gui,"BUTTON","Resize related links pane",225,true);
    usize index=0;while index<5 {usize action=index;if index==3 {action=5;}if index==4 {action=7;}usize button=memory.load_usize(gui.buttons+action*8);usize style=sh28_os(host,142,button,4294967280,0,0,0,0);sh28_os(host,140,button,4294967280,(style&~cast(usize,15))|cast(usize,11),0,0,0);sh31_subclass(host,gui,button,1);index=index+1;}
    sh31_subclass(host,gui,design.project_header,1);sh31_subclass(host,gui,design.project_menu,1);sh31_subclass(host,gui,state.page_header,1);sh31_subclass(host,gui,state.close,1);
    sh31_subclass(host,gui,design.vertical_split,1);sh31_subclass(host,gui,design.horizontal_split,1);sh31_subclass(host,gui,gui.editor,0);sh31_subclass(host,gui,gui.browser,5);sh31_subclass(host,gui,gui.terminal,6);
    index=0;while index<3 {usize control=gui.editor;if index==1 {control=gui.browser;}if index==2 {control=gui.terminal;}usize style=sh28_os(host,142,control,4294967280,0,0,0,0);sh28_os(host,140,control,4294967280,style&~cast(usize,8388608),0,0,0);usize extended=sh28_os(host,142,control,4294967276,0,0,0,0);sh28_os(host,140,control,4294967276,extended&~cast(usize,512),0,0,0);index=index+1;}
    Sh28Bytes cue=sh28_wide("Enter a topic or search term...");sh28_os(host,34,gui.command,5377,1,sh28_address(cue.data),0,0);sh28_free(cue);
    sh28_os(host,34,gui.editor,1096,0,0,0,0);sh28_os(host,34,gui.editor,1093,0,67108864,0,0);
    if !sh31_scrollbars_init(host,gui) {return false;}sh32_theme(host,workbench,gui);sh31_app_icon(host,gui);return true;
}
unsafe void sh32_free(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.design==null {return;}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ref Sh32Reference state=sh32_state(gui);
    sh34_free(host,gui);sh31_icons_free(host,design);sh28_free(state.title);sh28_free(state.origin);sh28_free(state.request);sh28_free(design.settings_path);sh28_free(state.catalog_text);if state.catalog!=null {memory.free(state.catalog);}if state.catalog_hash!=null {memory.free(state.catalog_hash);}if state.color_spans!=null {memory.free(state.color_spans);}
    usize index=0;while index<8 {usize object=design.ui_font;if index==1 {object=design.bold_font;}if index==2 {object=design.small_font;}if index==3 {object=design.background;}if index==4 {object=design.paper;}if index==5 {object=design.edge;}if index==6 {object=design.blue;}if index==7 {object=design.scroll_thumb;}if object!=0 {sh28_os(host,61,object,0,0,0,0,0);}index=index+1;}
    if state.title_font!=0 {sh28_os(host,61,state.title_font,0,0,0,0,0);}if state.body_font!=0 {sh28_os(host,61,state.body_font,0,0,0,0,0);}if design.app_icon!=0 {sh28_os(host,148,design.app_icon,0,0,0,0,0);}
    if design.scrollbars!=null {memory.free(design.scrollbars);}memory.free(design.reference_state);memory.free(gui.design);gui.design=null;
}
unsafe void sh32_layout(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.arranging || (gui.geometry_pending && !design.paint_committing) {return;}ref Sh32Reference state=sh32_state(gui);
    sh28_os(host,39,gui.window,sh28_address(host.scratch),0,0,0,0);usize width=sh28_read32(host.scratch,8);usize height=sh28_read32(host.scratch,12);usize dpi=sh28_os(host,48,gui.window,0,0,0,0,0);if dpi==0 {dpi=96;}
    if gui.width==width && gui.height==height && gui.dpi==dpi {return;}if width<400*dpi/96 || height<300*dpi/96 {return;}
    bool fonts=gui.dpi!=dpi;gui.width=width;gui.height=height;gui.dpi=dpi;design.arranging=true;if design.scene_host!=0 {sh31_move(host,gui,design.scene_host,0,0,width,height);}if design.paint_depth>0 {sh36_scene_begin(host,gui);}sh34_layout_begin(design);
    if fonts {
        usize font_index=0;while font_index<3 {usize previous=design.ui_font;usize size=13;bool bold=false;if font_index==1 {previous=design.bold_font;bold=true;}if font_index==2 {previous=design.small_font;size=12;}
            usize font=sh31_font(host,dpi,size,bold);if font_index==0 {design.ui_font=font;}if font_index==1 {design.bold_font=font;}if font_index==2 {design.small_font=font;}if previous!=0 {sh28_os(host,61,previous,0,0,0,0,0);}font_index=font_index+1;}
        if state.body_font!=0 {sh28_os(host,61,state.body_font,0,0,0,0,0);}state.body_font=sh31_font(host,dpi,15,false);
        gui.font=state.body_font;usize control=100;while control<=228 {usize window=sh28_os(host,188,gui.window,control,0,0,0,0);if window!=0 && window!=gui.editor {sh28_os(host,34,window,48,design.ui_font,0,0,0);}control=control+1;}
        sh28_os(host,34,gui.browser,416,0,23*dpi/96,0,0);sh28_os(host,34,gui.terminal,416,0,24*dpi/96,0,0);
    }
    usize pad=8*dpi/96;usize bar=44*dpi/96;usize search_height=34*dpi/96;usize hint=27*dpi/96;usize top=bar+search_height+hint;usize header=32*dpi/96;usize bottom=30*dpi/96;usize gap=6*dpi/96;
    usize side=design.sidebar*dpi/96;if side>width*45/100 {side=width*45/100;}if side<160*dpi/96 {side=160*dpi/96;}
    usize index=0;while index<5 {usize action=index;if index==3 {action=5;}if index==4 {action=7;}usize button_left=index*width/5;usize button_right=(index+1)*width/5;sh31_move(host,gui,memory.load_usize(gui.buttons+action*8),button_left+pad/2,2*dpi/96,button_right-button_left-pad,bar-4*dpi/96);index=index+1;}
    usize label=130*dpi/96;sh31_move(host,gui,gui.command_label,16*dpi/96,bar,label-16*dpi/96,search_height);
    sh31_move(host,gui,gui.command,label,bar+4*dpi/96,width-label-pad,search_height-8*dpi/96);
    sh31_move(host,gui,gui.guide,16*dpi/96,bar+search_height,width-32*dpi/96,hint);
    sh31_move(host,gui,design.project_header,pad,top,side-48*dpi/96,header);sh31_move(host,gui,design.project_menu,side-36*dpi/96,top,28*dpi/96,header);
    sh31_move(host,gui,gui.browser,pad/2,top+header,side-pad,height-top-header-bottom-pad/2);
    sh31_move(host,gui,design.vertical_split,side-pad/2,top,gap,height-top-bottom);
    usize left=side+gap;usize available=height-top-header-bottom;usize body=available*design.editor_ratio/100;state.body_top=top+header;state.split_top=state.body_top+body;
    usize tab=240*dpi/96;if tab>width-left-32*dpi/96 {tab=width-left-32*dpi/96;}
    sh31_move(host,gui,state.page_header,left,top,tab,header);sh31_move(host,gui,state.close,left+tab,top,28*dpi/96,header);
    sh31_move(host,gui,gui.editor,left,top+header,width-left-pad/2,body);
    sh31_move(host,gui,design.horizontal_split,left,state.split_top,width-left-pad/2,gap);
    sh31_move(host,gui,state.links_header,left,state.split_top+gap,width-left-pad/2,header);
    sh31_move(host,gui,gui.terminal,left,state.split_top+gap+header,width-left-pad/2,height-bottom-state.split_top-gap-header-pad/2);
    sh31_move(host,gui,state.ready,pad,height-bottom,24*dpi/96,bottom);sh31_move(host,gui,gui.status_window,36*dpi/96,height-bottom,width*60/100-36*dpi/96,bottom);
    sh31_move(host,gui,state.source,width*60/100,height-bottom,width*40/100-pad,bottom);
    sh34_layout_commit(host,design);sh28_os(host,39,gui.editor,sh28_address(host.scratch),0,0,0,0);usize page_width=sh28_read32(host.scratch,8);usize page_height=sh28_read32(host.scratch,12);
    if page_width>32*dpi/96 && page_height>24*dpi/96 {sh31_rect(host.scratch,18*dpi/96,12*dpi/96,page_width-32*dpi/96,page_height-24*dpi/96);sh28_os(host,34,gui.editor,180,0,sh28_address(host.scratch),0,0);}
    design.arranging=false;sh31_scrollbars_tick(host,gui);if design.paint_depth==0 {sh36_redraw(host,gui,133);}
}
unsafe void sh32_navigation(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    if gui.design==null {return;}ref Sh32Reference state=sh32_state(gui);
    usize topic=sh34_topic_find(gui,sh28_view(workbench.document.path));text entry=sh34_topic_row(gui,topic);
    sh28_set(state.title,sh29_field(entry,1));sh28_clear(state.origin);text contents=sh28_view(workbench.document.body);usize source_at=0;while source_at+8<text.byte_length(contents) {if (source_at==0 || sh28_byte(contents,source_at-1)==10) && sh28_prefix(project_slice(contents,source_at,text.byte_length(contents)-source_at),"Source: ") {usize finish=source_at+8;while finish<text.byte_length(contents) && sh28_byte(contents,finish)!=10 {finish=finish+1;}sh28_put(state.origin,project_slice(contents,source_at+8,finish-source_at-8));break;}source_at=source_at+1;}sh31_caption(host,state.page_header,sh28_view(state.title));
    if state.title.length==0 {sh28_set(state.title,"Search results");sh31_caption(host,state.page_header,sh28_view(state.title));}
    usize back=0;if gui.reference_at>0 {back=1;}usize forward=0;if gui.reference_at+1<gui.reference_count {forward=1;}usize example=0;if sh28_prefix(sh28_view(workbench.document.path),"example.") {example=1;}
    sh28_os(host,205,memory.load_usize(gui.buttons+8),back,0,0,0,0);sh28_os(host,205,memory.load_usize(gui.buttons+16),forward,0,0,0,0);sh28_os(host,205,memory.load_usize(gui.buttons+56),example,0,0,0,0);
    Sh28Bytes footer=sh28_bytes(4096);text origin=sh28_view(state.origin);usize begin=0;usize at=0;while at<text.byte_length(origin) {u8 character=sh28_byte(origin,at);if character==47 || character==92 {begin=at+1;}at=at+1;}sh28_put(footer,project_slice(origin,begin,text.byte_length(origin)-begin));sh28_put(footer,"  |  OpenC docs");sh31_caption(host,state.source,sh28_view(footer));sh28_free(footer);sh28_os(host,73,state.page_header,0,0,0,0,0);
}
unsafe void sh32_theme(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);design.theme_changing=true;sh34_reference_begin(host,gui);sh31_palette_apply(host,design);sh28_os(host,34,gui.editor,1091,0,sh28_rgb_windows(sh31_tone(design,16777215)),0,0);
    if workbench.document.body.length>0 {sh32_format(host,workbench,gui);}sh31_frame_theme(host,gui);sh34_reference_end(host,gui,true);design.theme_changing=false;
}
