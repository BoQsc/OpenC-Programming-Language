import system.memory;
import system.text;

unsafe usize sh32_units(text value) {
    usize at=0;usize units=0;while at<text.byte_length(value) {u8 character=sh28_byte(value,at);if character<128 || character>=192 {units=units+1;if character>=240 {units=units+1;}}at=at+1;}return units;
}
unsafe void sh32_span(ref Sh28Host host,ref Sh28Gui gui,usize begin,usize end,usize size,usize color,usize effects,bool code) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ref Sh32Reference state=sh32_state(gui);usize logical=0;if color==sh31_tone(design,6452603) {logical=6452603;}if color==556765 || color==7774975 {logical=556765;}
    if logical!=0 && state.color_spans!=null {if state.color_count<4096 {ptr byte entry=state.color_spans+state.color_count*24;memory.store_usize(entry,begin);memory.store_usize(entry+8,end);memory.store_usize(entry+16,logical);}state.color_count=state.color_count+1;}
    ptr byte format=memory.alloc(116);sh28_workbench_zero(format,116);sh28_u32(format,0,116);sh28_u32(format,4,3758096679);sh28_u32(format,8,effects);sh28_u32(format,12,size*15);sh28_u32(format,20,sh28_rgb_windows(color));
    text face="Segoe UI";if code {face="Consolas";}Sh28Bytes wide=sh28_wide(face);sh28_workbench_copy(format+26,wide.data,wide.length);sh28_free(wide);
    sh28_os(host,34,gui.editor,177,begin,end,0,0);sh28_os(host,34,gui.editor,1092,1,sh28_address(format),0,0);memory.free(format);
}
unsafe void sh32_format(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);text contents=sh28_view(workbench.document.body);if text.byte_length(contents)==0 {return;}
    ref Sh32Reference state=sh32_state(gui);if state.format_ready {sh34_recolor(host,gui);return;}state.color_count=0;
    ptr byte selection=memory.alloc(8);ptr byte scroll=memory.alloc(8);sh28_os(host,34,gui.editor,1076,0,sh28_address(selection),0,0);sh28_os(host,34,gui.editor,1245,0,sh28_address(scroll),0,0);
    sh28_os(host,34,gui.editor,11,0,0,0,0);usize ink=sh31_tone(design,1515561);sh32_span(host,gui,0,~cast(usize,0),15,ink,0,false);
    usize at=0;usize unit=0;usize line=0;bool fenced=false;bool run=false;usize run_begin=0;usize run_end=0;usize run_size=0;usize run_color=0;usize run_effects=0;bool run_code=false;
    while at<text.byte_length(contents) {
        usize start=at;while at<text.byte_length(contents) && sh28_byte(contents,at)!=10 {at=at+1;}text value=project_slice(contents,start,at-start);usize length=sh32_units(value);
        usize size=15;usize effects=0;usize color=ink;bool code=fenced;
        if line==0 {size=24;effects=1;}else if sh28_prefix(value,"Source:") {size=12;color=sh31_tone(design,6452603);}
        else if sh28_prefix(value,"====") || sh28_prefix(value,"----") {effects=256;size=2;}
        else if sh28_prefix(value,"###") || sh28_prefix(value,"##") {size=18;effects=1;}
        if sh28_prefix(value,"```") {fenced=!fenced;effects=256;size=2;code=false;}else if fenced || sh28_prefix(value,"    ") {code=true;size=14;}
        bool styled=line==0 || size!=15 || code || effects!=0;bool extend=run && styled && code && run_code && size==run_size && color==run_color && effects==run_effects;
        if run && !extend {sh32_span(host,gui,run_begin,run_end,run_size,run_color,run_effects,run_code);run=false;}
        if styled {if !run {run=true;run_begin=unit;run_size=size;run_color=color;run_effects=effects;run_code=code;}run_end=unit+length;}
        unit=unit+length;if at<text.byte_length(contents) {unit=unit+1;at=at+1;}line=line+1;
    }
    if run {sh32_span(host,gui,run_begin,run_end,run_size,run_color,run_effects,run_code);}
    usize cursor=0;usize link_unit=0;while cursor<text.byte_length(contents) {
        if cursor+3<text.byte_length(contents) && sh28_byte(contents,cursor)==91 && sh28_byte(contents,cursor+1)==91 {usize finish=cursor+2;while finish+1<text.byte_length(contents) && sh28_byte(contents,finish)!=93 && sh28_byte(contents,finish)!=10 {finish=finish+1;}
            if finish+1<text.byte_length(contents) && sh28_byte(contents,finish)==93 && sh28_byte(contents,finish+1)==93 {usize units=sh32_units(project_slice(contents,cursor,finish+2-cursor));usize target=sh34_topic_find(gui,project_slice(contents,cursor+2,finish-cursor-2));if target<4096 {usize blue=556765;if design.night {blue=7774975;}sh32_span(host,gui,link_unit,link_unit+units,15,blue,36,false);}link_unit=link_unit+units;cursor=finish+2;continue;}
        }
        u8 character=sh28_byte(contents,cursor);if character<128 || character>=192 {link_unit=link_unit+1;if character>=240 {link_unit=link_unit+1;}}cursor=cursor+1;
    }
    sh28_os(host,34,gui.editor,1079,0,sh28_address(selection),0,0);sh28_os(host,34,gui.editor,1246,0,sh28_address(scroll),0,0);if !design.arranging {sh28_os(host,34,gui.editor,11,1,0,0,0);sh28_os(host,73,gui.editor,0,0,0,0,0);}memory.free(selection);memory.free(scroll);state.format_ready=state.color_spans!=null && state.color_count<=4096;
}
text sh32_icon(usize control) {
    if control==100 {return "ref-index";}if control==101 {return "ref-back";}if control==102 {return "ref-forward";}if control==105 {return "ref-search";}if control==107 {return "ref-open";}
    if control==214 {return "ref-topics";}if control==222 {return "ref-more";}if control==207 || control==223 {return "ref-page";}if control==208 {return "ref-close";}if control==227 {return "ref-link";}if control==228 {return "ref-ready";}if control==225 {return "ref-grip";}return "";
}
unsafe bool sh32_draw(ref Sh28Host host,ref Sh28Gui gui,usize address) {
    if address==0 {return false;}ptr byte item=sh28_pointer(address);usize control=sh28_read32(item,4);usize dc=memory.load_usize(item+32);usize left=sh28_read32(item,40);usize top=sh28_read32(item,44);usize width=sh28_read32(item,48)-left;usize height=sh28_read32(item,52)-top;
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if width==0 || height==0 {return true;}usize dpi=gui.dpi;if dpi==0 {dpi=96;}usize pad=9*dpi/96;usize icon=17*dpi/96;
    usize state=sh28_read32(item,16);usize brush=design.background;usize color=sh31_tone(design,1515561);if control==200 || control==201 || control==203 || control==207 || control==208 {brush=design.paper;}
    if control==201 || control==203 {
        if (state&1)!=0 {usize selection=13429247;if design.night {selection=2909800;}usize selected=sh28_os(host,128,sh28_rgb_windows(selection),0,0,0,0,0);sh31_fill(host,dc,selected,left,top,width,height);sh28_os(host,61,selected,0,0,0,0,0);}else {sh31_fill(host,dc,brush,left,top,width,height);}
        usize row=sh28_read32(item,8);if row==4294967295 {return true;}usize window=memory.load_usize(item+24);usize length=sh28_os(host,34,window,394,row,0,0,0);if length>4096 {return true;}
        ptr byte wide=memory.alloc((length+1)*2);sh28_os(host,34,window,393,row,sh28_address(wide),0,0);Sh28Bytes label=sh28_bytes(length*3+4);sh28_from_wide(label,wide,length);memory.free(wide);text caption=sh28_view(label);text name="ref-page";if control==201 {name="ref-open";if sh28_prefix(caption,"Go to: ") {caption=project_slice(caption,7,text.byte_length(caption)-7);}color=556765;if design.night {color=7774975;}}
        sh31_icon_draw(host,design,dc,name,left+pad,top+(height-icon)/2,icon);usize text_left=left+pad+icon+pad;
        if control==203 {usize split=0;while split+1<text.byte_length(caption) && !(sh28_byte(caption,split)==32 && sh28_byte(caption,split+1)==32) {split=split+1;}
            text identity=project_slice(caption,0,split);Sh28Bytes native=sh28_wide(identity);ptr byte measure=memory.alloc(8);usize previous=sh28_os(host,116,dc,design.bold_font,0,0,0,0);sh28_os(host,118,dc,sh28_address(native.data),(native.length-2)/2,sh28_address(measure),0,0);usize id_width=sh28_read32(measure,0)+pad;sh28_os(host,116,dc,previous,0,0,0,0);memory.free(measure);sh28_free(native);if id_width>width/2 {id_width=width/2;}
            sh31_label(host,dc,identity,text_left,top,id_width,height,color,design.bold_font,34852);text_left=text_left+id_width;if split+2<=text.byte_length(caption) {caption=project_slice(caption,split+2,text.byte_length(caption)-split-2);}
        }if left+width>text_left+pad {sh31_label(host,dc,caption,text_left,top,left+width-text_left-pad,height,color,design.ui_font,34852);}sh28_free(label);return true;
    }
    sh31_fill(host,dc,brush,left,top,width,height);if control>=236 && control<=238 {return true;}
    if control==224 {sh31_fill(host,dc,design.edge,left+width/2,top,1,height);return true;}
    if control==225 {sh31_fill(host,dc,design.edge,left,top+height/2,width,1);usize grip=6*dpi/96;if width>grip {sh31_fill(host,dc,design.background,left+(width-grip)/2,top,grip,height);sh31_icon_draw(host,design,dc,"ref-grip",left+(width-grip)/2,top,grip);}return true;}
    if (control>=100 && control<=107) || control==207 || control==208 || control==222 {
        usize previous_brush=sh28_os(host,116,dc,brush,0,0,0,0);usize edge=sh31_tone(design,13161441);if (state&17)!=0 || design.hover==memory.load_usize(item+24) {edge=556765;}
        usize pen=sh28_os(host,139,0,1,sh28_rgb_windows(edge),0,0,0);usize previous_pen=sh28_os(host,116,dc,pen,0,0,0,0);
        sh28_os12(host,138,dc,left+2,top+2,left+width-2,top+height-2,8*dpi/96,8*dpi/96,0,0,0,0,0);sh28_os(host,116,dc,previous_pen,0,0,0,0);sh28_os(host,116,dc,previous_brush,0,0,0,0);sh28_os(host,61,pen,0,0,0,0,0);
        if control==100 || control==207 || control==208 || (state&17)!=0 {sh31_fill(host,dc,design.blue,left+3,top+height-3,width-6,2);}
    }
    text action_name=sh32_icon(control);if text.byte_length(action_name)>0 {usize glyph=icon;usize glyph_left=left+pad;if control==208 {glyph=8*dpi/96;glyph_left=left+(width-glyph)/2;}if control==222 || control==228 {glyph_left=left+(width-glyph)/2;}sh31_icon_draw(host,design,dc,action_name,glyph_left,top+(height-glyph)/2,glyph);}
    if control==208 || control==222 || control==228 {return true;}Sh28Bytes button_label=sh28_bytes(4096);sh28_gui_get_text(host,memory.load_usize(item+24),button_label);
    if (state&4)!=0 {color=sh31_tone(design,7831945);}usize font=design.ui_font;if control==214 || control==227 || control==207 {font=design.bold_font;}
    usize button_text_left=left+pad+icon+pad;if left+width>button_text_left+pad {sh31_label(host,dc,sh28_view(button_label),button_text_left,top,left+width-button_text_left-pad,height,color,font,34852);}sh28_free(button_label);return true;
}
unsafe void sh32_chrome(ref Sh28Host host,ref Sh28Gui gui,usize dc) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if gui.width==0 || gui.dpi==0 {return;}
    usize dpi=gui.dpi;sh31_fill(host,dc,design.edge,0,44*dpi/96,gui.width,1);sh31_fill(host,dc,design.edge,0,gui.height-30*dpi/96,gui.width,1);
    ptr byte bounds=memory.alloc(16);usize index=0;while index<4 {usize target=gui.command;if index==1 {target=gui.editor;}if index==2 {target=gui.browser;}if index==3 {target=gui.terminal;}
        if sh28_os(host,154,target,sh28_address(bounds),0,0,0,0)!=0 {sh28_os(host,186,0,gui.window,sh28_address(bounds),2,0,0);usize left=sh28_read32(bounds,0);usize top=sh28_read32(bounds,4);usize right=sh28_read32(bounds,8);usize bottom=sh28_read32(bounds,12);if left>0 && top>0 && left<=gui.width && top<=gui.height && right>=left && bottom>=top {sh31_border(host,design,dc,left-1,top-1,right-left+2,bottom-top+2,1);}}index=index+1;}memory.free(bounds);
}
