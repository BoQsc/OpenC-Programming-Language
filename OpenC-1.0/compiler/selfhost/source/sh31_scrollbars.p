import system.memory;
import system.text;

struct Sh31Scroll {usize window;usize target;usize axis;usize minimum;usize maximum;usize page;usize position;usize length;usize breadth;usize thumb;usize start;usize pressed;usize offset;usize hot;usize next;usize point;bool visible;}
unsafe ptr Sh31Scroll sh31_scroll_at(ref Sh31Design design,usize index) {return reinterpret(ptr Sh31Scroll,design.scrollbars+index*size_of(Sh31Scroll));}
usize sh31_scroll_last(ref Sh31Scroll bar) {usize last=bar.maximum;if bar.page>0 {if bar.page-1>last-bar.minimum {return bar.minimum;}last=last-(bar.page-1);}return last;}
unsafe bool sh31_scrollbars_init(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);design.scrollbars=memory.alloc(6*size_of(Sh31Scroll));sh28_workbench_zero(design.scrollbars,6*size_of(Sh31Scroll));
    usize index=0;while index<6 {ref Sh31Scroll bar=*sh31_scroll_at(design,index);bar.axis=index%2;bar.target=gui.editor;if index>=2 {bar.target=gui.terminal;}if index>=4 {bar.target=gui.browser;}
        text name="Editor scroll bar";if index>=2 {name="Output scroll bar";}if index>=4 {name="Project scroll bar";}
        bar.window=sh28_gui_create(host,"SCROLLBAR",name,1342242816+bar.axis,gui.window,230+index);if bar.window==0 {return false;}sh31_subclass(host,gui,bar.window,4);sh31_visible(host,bar.window,false);index=index+1;
    }index=0;while index<3 {usize corner=sh28_gui_create(host,"STATIC","",1342177293,gui.window,236+index);if corner==0 {return false;}sh31_visible(host,corner,false);index=index+1;}return true;
}
unsafe void sh31_scroll_apply(ref Sh28Host host,ref Sh28Gui gui,ref Sh31Scroll bar,usize position) {
    usize last=sh31_scroll_last(bar);if position<bar.minimum {position=bar.minimum;}if position>last {position=last;}
    if bar.target==gui.browser || (gui.reference && bar.target==gui.terminal) {usize message=276;if bar.axis==1 {message=277;}sh28_os(host,34,bar.target,message,cast(usize,4)|((position&65535)<<16),0,0,0);}
    else {ptr byte point=memory.alloc(8);sh28_workbench_zero(point,8);sh28_os(host,34,bar.target,1245,0,sh28_address(point),0,0);sh28_u32(point,bar.axis*4,position);sh28_os(host,34,bar.target,1246,0,sh28_address(point),0,0);memory.free(point);}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);design.scroll_due=sh28_os(host,27,0,0,0,0,0,0)+150;if design.gutter!=0 {sh28_os(host,73,design.gutter,0,0,0,0,0);}
}
unsafe void sh31_scroll_step(ref Sh28Host host,ref Sh28Gui gui,ref Sh31Scroll bar,usize action) {
    usize unit=1;if bar.target!=gui.browser && !(gui.reference && bar.target==gui.terminal) {unit=sh28_gui_character_width(host,gui);if bar.axis==1 {unit=sh31_line_height(host,gui);}}
    usize step=unit;if action==3 || action==4 {step=bar.page;if step>unit {step=step-unit;}if step==0 {step=unit;}}
    usize wanted=bar.position;if action==1 || action==3 {if step>wanted-bar.minimum {wanted=bar.minimum;}else {wanted=wanted-step;}}else {wanted=wanted+step;}sh31_scroll_apply(host,gui,bar,wanted);
}
unsafe void sh31_scroll_geometry(ref Sh31Scroll bar) {
    if bar.length<=bar.breadth*2 || bar.maximum<bar.minimum {bar.thumb=0;bar.start=bar.breadth;return;}
    usize track=bar.length-bar.breadth*2;usize total=bar.maximum-bar.minimum+1;usize size=track;if bar.page<total {size=track*bar.page/total;}
    if size<8 {size=8;}if size>track {size=track;}bar.thumb=size;bar.start=bar.breadth;usize last=sh31_scroll_last(bar);
    if last>bar.minimum {bar.start=bar.start+(bar.position-bar.minimum)*(track-size)/(last-bar.minimum);}
}
unsafe void sh31_scrollbars_tick(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.scrollbars==null || design.scroll_sync {return;}design.scroll_sync=true;ptr byte info=memory.alloc(60);ptr byte state=memory.alloc(28);usize now=sh28_os(host,27,0,0,0,0,0,0);usize index=0;
    while index<6 {ref Sh31Scroll bar=*sh31_scroll_at(design,index);sh28_workbench_zero(info,60);sh28_u32(info,0,60);usize object=4294967290+bar.axis;
        usize style=sh28_os(host,142,bar.target,4294967280,0,0,0,0);usize mask=1048576;if bar.axis==1 {mask=2097152;}
        if (style&268435456)==0 && (design.redraw_mask&(cast(usize,1)<<(index/2)))!=0 {index=index+1;continue;}
        bool visible=design.night && gui.dpi!=0 && (style&268435456)!=0 && (style&mask)!=0 && sh28_os(host,200,bar.target,object,sh28_address(info),0,0,0)!=0;
        if visible {sh28_os(host,186,0,gui.window,sh28_address(info+4),2,0,0);if sh28_read32(info,12)<=sh28_read32(info,4) || sh28_read32(info,16)<=sh28_read32(info,8) {visible=false;}}
        bool previous=bar.visible;bar.visible=visible;sh31_visible(host,bar.window,visible);if visible && !previous {sh28_os12(host,72,bar.window,0,0,0,0,0,19,0,0,0,0,0);}if !visible && sh28_os(host,44,0,0,0,0,0,0)==bar.window {sh28_os(host,43,gui.editor,0,0,0,0,0);}
        if visible {usize left=sh28_read32(info,4);usize top=sh28_read32(info,8);usize width=sh28_read32(info,12)-left;usize height=sh28_read32(info,16)-top;
            sh31_move(host,gui,bar.window,left,top,width,height);bar.length=width;bar.breadth=height;if bar.axis==1 {bar.length=height;bar.breadth=width;}
            sh28_workbench_zero(state,28);sh28_u32(state,0,28);sh28_u32(state,4,7);sh28_os(host,193,bar.target,bar.axis,sh28_address(state),0,0,0);
            usize minimum=sh28_read32(state,8);usize maximum=sh28_read32(state,12);usize page=sh28_read32(state,16);usize position=sh28_read32(state,20);bool changed=minimum!=bar.minimum || maximum!=bar.maximum || page!=bar.page || position!=bar.position;
            bar.minimum=minimum;bar.maximum=maximum;bar.page=page;bar.position=position;sh31_scroll_geometry(bar);sh28_u32(state,4,15);sh28_os(host,199,bar.window,2,sh28_address(state),0,0,0);
            if changed {sh28_os(host,73,bar.window,0,0,0,0,0);}
            if (bar.pressed==3 && bar.point>=bar.start) || (bar.pressed==4 && bar.point<bar.start+bar.thumb) {bar.hot=0;}
            if bar.pressed>0 && bar.pressed<5 && now>=bar.next && bar.hot==bar.pressed && sh28_os(host,192,0,0,0,0,0,0)==bar.window {sh31_scroll_step(host,gui,bar,bar.pressed);bar.next=now+60;}
        }else if bar.pressed!=0 {bar.pressed=0;if sh28_os(host,192,0,0,0,0,0,0)==bar.window {sh28_os(host,152,0,0,0,0,0,0);}}index=index+1;
    }
    index=0;while index<3 {ref Sh31Scroll horizontal=*sh31_scroll_at(design,index*2);ref Sh31Scroll vertical=*sh31_scroll_at(design,index*2+1);usize corner=sh28_os(host,188,gui.window,236+index,0,0,0,0);bool previous=(sh28_os(host,142,corner,4294967280,0,0,0,0)&268435456)!=0;bool visible=horizontal.visible && vertical.visible;sh31_visible(host,corner,visible);if visible {sh28_os(host,154,vertical.window,sh28_address(info),0,0,0,0);sh28_os(host,186,0,gui.window,sh28_address(info),2,0,0);usize left=sh28_read32(info,0);usize width=sh28_read32(info,8)-left;sh28_os(host,154,horizontal.window,sh28_address(info),0,0,0,0);sh28_os(host,186,0,gui.window,sh28_address(info),2,0,0);sh31_move(host,gui,corner,left,sh28_read32(info,4),width,horizontal.breadth);if !previous {sh28_os12(host,72,corner,0,0,0,0,0,19,0,0,0,0,0);}}index=index+1;}
    memory.free(info);memory.free(state);design.scroll_sync=false;
}
unsafe void sh31_scroll_paint(ref Sh28Host host,ref Sh28Gui gui,ref Sh31Scroll bar,usize dc) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize width=bar.length;usize height=bar.breadth;if bar.axis==1 {width=bar.breadth;height=bar.length;}sh31_fill(host,dc,design.background,0,0,width,height);
    if bar.length<=bar.breadth*2 {return;}usize end=bar.length-bar.breadth;usize color=sh31_tone(design,1515561);if sh31_scroll_last(bar)==bar.minimum {color=sh31_tone(design,7831945);}
    text first="‹";text last="›";if bar.axis==1 {first="⌃";last="⌄";}
    usize left=end;usize top=0;if bar.axis==1 {left=0;top=end;}sh31_label(host,dc,first,0,0,bar.breadth,bar.breadth,color,design.ui_font,37);sh31_label(host,dc,last,left,top,bar.breadth,bar.breadth,color,design.ui_font,37);
    if sh31_scroll_last(bar)>bar.minimum && bar.thumb>0 {usize brush=design.scroll_thumb;if bar.hot==5 || bar.pressed==5 {brush=design.blue;}if bar.axis==0 {sh31_fill(host,dc,brush,bar.start,3,bar.thumb,bar.breadth-6);}else {sh31_fill(host,dc,brush,3,bar.start,bar.breadth-6,bar.thumb);}}
}
unsafe Sh31Message sh31_scroll_message(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize index,usize message,usize first,usize second) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.scrollbars==null {return Sh31Message{handled=true,value=0};}ref Sh31Scroll bar=*sh31_scroll_at(design,index);
    if message==20 {return Sh31Message{handled=true,value=1};}
    if message==15 || message==791 || message==792 {ptr byte paint=memory.alloc(72);sh28_workbench_zero(paint,72);usize dc=first;if message==15 {dc=sh28_os(host,197,bar.window,sh28_address(paint),0,0,0,0);}if dc!=0 {sh31_scroll_paint(host,gui,bar,dc);}if message==15 {sh28_os(host,198,bar.window,sh28_address(paint),0,0,0,0);}memory.free(paint);return Sh31Message{handled=true,value=0};}
    if message==513 || message==515 || message==512 {
        usize horizontal=second&65535;usize vertical=(second>>16)&65535;usize point=horizontal;usize cross=vertical;if bar.axis==1 {point=vertical;cross=horizontal;}bool inside=point<bar.length && cross<bar.breadth;usize part=0;
        bar.point=point;if message==512 && bar.hot==0 && inside {ptr byte track=memory.alloc(24);sh28_workbench_zero(track,24);sh28_u32(track,0,24);sh28_u32(track,4,2);memory.store_usize(track+8,bar.window);sh28_os(host,202,sh28_address(track),0,0,0,0,0);memory.free(track);}
        if inside {part=5;if point<bar.breadth {part=1;}else if point>=bar.length-bar.breadth {part=2;}else if point<bar.start {part=3;}else if point>=bar.start+bar.thumb {part=4;}}
        if part!=bar.hot {bar.hot=part;sh28_os(host,73,bar.window,0,0,0,0,0);}
        if message==513 || message==515 {bar.pressed=part;if part!=0 {sh28_os(host,151,bar.window,0,0,0,0,0);sh28_os(host,43,bar.window,0,0,0,0,0);bar.next=sh28_os(host,27,0,0,0,0,0,0)+400;if part==5 {bar.offset=point-bar.start;}else {sh31_scroll_step(host,gui,bar,part);}}}
        else if bar.pressed==5 && sh28_os(host,192,0,0,0,0,0,0)==bar.window && bar.length>bar.breadth*2+bar.thumb {if point>=32768 {point=0;}usize origin=bar.breadth+bar.offset;usize travel=bar.length-bar.breadth*2-bar.thumb;usize moved=0;if point>origin {moved=point-origin;}if moved>travel {moved=travel;}sh31_scroll_apply(host,gui,bar,bar.minimum+moved*(sh31_scroll_last(bar)-bar.minimum)/travel);}
        return Sh31Message{handled=true,value=0};
    }
    if message==514 || message==533 || message==31 {bar.pressed=0;if sh28_os(host,192,0,0,0,0,0,0)==bar.window {sh28_os(host,152,0,0,0,0,0,0);}sh28_os(host,73,bar.window,0,0,0,0,0);return Sh31Message{handled=true,value=0};}
    if message==675 {bar.hot=0;sh28_os(host,73,bar.window,0,0,0,0,0);return Sh31Message{handled=true,value=0};}
    if message==256 {usize action=0;if first==37 || first==38 {action=1;}if first==39 || first==40 {action=2;}if first==33 {action=3;}if first==34 {action=4;}if action!=0 {sh31_scroll_step(host,gui,bar,action);return Sh31Message{handled=true,value=0};}if first==35 || first==36 {usize wanted=bar.minimum;if first==35 {wanted=sh31_scroll_last(bar);}sh31_scroll_apply(host,gui,bar,wanted);return Sh31Message{handled=true,value=0};}}
    if message==522 || message==526 {if !gui.reference && bar.target==gui.terminal && message==522 && (first&12)==0 && !(design.panel==0 && gui.showing_diagnostics) {sh31_panel_wheel(host,workbench,gui,first);}else {sh28_os(host,34,bar.target,message,first,second,0,0);}return Sh31Message{handled=true,value=0};}
    usize result=sh28_os(host,171,design.scroll_proc,bar.window,message,first,second,0);return Sh31Message{handled=true,value=result};
}
unsafe void sh31_tabs_paint(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize message,usize supplied) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ptr byte paint=memory.alloc(72);sh28_workbench_zero(paint,72);usize dc=supplied;if message==15 {dc=sh28_os(host,197,gui.tabs,sh28_address(paint),0,0,0,0);}
    if dc!=0 {ptr byte item=memory.alloc(64);sh28_workbench_zero(item,64);sh28_os(host,39,gui.tabs,sh28_address(item+40),0,0,0,0);usize width=sh28_read32(item,48);usize height=sh28_read32(item,52);sh31_fill(host,dc,design.background,0,0,width,height);memory.store_usize(item+32,dc);usize index=0;
        while index<gui.tab_count {if sh28_os(host,34,gui.tabs,4874,index,sh28_address(item+40),0,0)!=0 {usize left=sh28_read32(item,40);usize right=sh28_read32(item,48);if left>=2147483648 {left=0;sh28_u32(item,40,0);}if right>left && right<2147483648 && left<width {sh28_u32(item,8,index);sh31_draw_tab(host,workbench,gui,item);usize top=sh28_read32(item,44);usize bottom=sh28_read32(item,52);if bottom>top {sh31_border(host,design,dc,left,top,right-left,bottom-top,1);}}}index=index+1;}memory.free(item);
    }if message==15 {sh28_os(host,198,gui.tabs,sh28_address(paint),0,0,0,0);}memory.free(paint);
}
