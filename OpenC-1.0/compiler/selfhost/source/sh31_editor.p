import system.memory;
import system.text;

unsafe void sh31_format(ref Sh28Host host,ref Sh28Gui gui,usize begin,usize end,usize color,bool italic) {
    ptr byte range=memory.alloc(8);sh28_u32(range,0,begin);sh28_u32(range,4,end);sh28_os(host,34,gui.editor,1079,0,sh28_address(range),0,0);
    ptr byte format=memory.alloc(116);sh28_workbench_zero(format,116);sh28_u32(format,0,116);sh28_u32(format,4,1073741826);sh28_u32(format,20,sh28_rgb_windows(color));if italic {sh28_u32(format,8,2);}
    sh28_os(host,34,gui.editor,1092,1,sh28_address(format),0,0);memory.free(range);memory.free(format);
}
bool sh31_word(usize character) {return (character>=65 && character<=90) || (character>=97 && character<=122) || (character>=48 && character<=57) || character==95;}
bool sh31_keyword(text word) {
    return word=="import" || word=="export" || word=="external" || word=="unsafe" || word=="const" || word=="ref" || word=="out" || word=="own" || word=="scope" || word=="return" || word=="if" || word=="else" || word=="while" || word=="for" || word=="break" || word=="continue" || word=="struct" || word=="enum" || word=="true" || word=="false" || word=="null" || word=="cast" || word=="reinterpret";
}
bool sh31_type_word(text word) {return word=="void" || word=="bool" || word=="byte" || word=="text" || word=="status" || word=="ptr" || word=="usize" || word=="isize" || word=="i8" || word=="i16" || word=="i32" || word=="i64" || word=="u8" || word=="u16" || word=="u32" || word=="u64" || word=="f32" || word=="f64";}
unsafe void sh31_highlight(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);text source=sh28_view(workbench.document.body);
    ptr byte selection=memory.alloc(8);ptr byte scroll=memory.alloc(8);sh28_workbench_zero(selection,8);sh28_workbench_zero(scroll,8);
    sh28_os(host,34,gui.editor,1076,0,sh28_address(selection),0,0);sh28_os(host,34,gui.editor,1245,0,sh28_address(scroll),0,0);
    usize modified=sh28_os(host,34,gui.editor,184,0,0,0,0);sh28_os(host,34,gui.editor,11,0,0,0,0);
    usize first_line=sh28_os(host,34,gui.editor,206,0,0,0,0);usize visible_begin=sh28_os(host,34,gui.editor,187,first_line,0,0,0);usize visible_end=visible_begin+16384;
    sh31_format(host,gui,visible_begin,visible_end,1515561,false);
    usize at=0;usize units=0;usize ranges=0;
    while at<text.byte_length(source) && units<visible_end && ranges<8192 {
        usize begin=at;usize first=units;usize character=sh28_byte(source,at);usize color=1515561;bool italic=false;
        if character==47 && sh28_byte(source,at+1)==47 {
            at=at+2;while at<text.byte_length(source) && sh28_byte(source,at)!=10 {at=at+1;}color=2254369;italic=true;
        }else if character==47 && sh28_byte(source,at+1)==42 {
            at=at+2;while at<text.byte_length(source) && !(sh28_byte(source,at)==42 && sh28_byte(source,at+1)==47) {at=at+1;}if at<text.byte_length(source) {at=at+2;}color=2254369;italic=true;
        }else if character==34 || character==39 {
            usize quote=character;at=at+1;while at<text.byte_length(source) {usize next=sh28_byte(source,at);at=at+1;if next==92 && at<text.byte_length(source) {at=at+1;}else if next==quote {break;}}color=10687765;
        }else if sh31_word(character) {
            at=at+1;while at<text.byte_length(source) && sh31_word(sh28_byte(source,at)) {at=at+1;}
            text word=project_slice(source,begin,at-begin);if sh31_keyword(word) {color=7995573;}else if sh31_type_word(word) || (character>=48 && character<=57) {color=26316;}
        }else {at=sh28_next(source,at);}
        usize scan=begin;while scan<at {if sh28_byte(source,scan)>=240 {units=units+2;}else {units=units+1;}scan=sh28_next(source,scan);}
        if color!=1515561 && units>visible_begin {usize begin_unit=first;if begin_unit<visible_begin {begin_unit=visible_begin;}usize end_unit=units;if end_unit>visible_end {end_unit=visible_end;}sh31_format(host,gui,begin_unit,end_unit,color,italic);ranges=ranges+1;}
    }
    sh28_os(host,34,gui.editor,1079,0,sh28_address(selection),0,0);sh28_os(host,34,gui.editor,1246,0,sh28_address(scroll),0,0);sh28_os(host,34,gui.editor,185,modified,0,0,0);
    usize restored_line=sh28_os(host,34,gui.editor,206,0,0,0,0);if restored_line!=first_line {sh28_os(host,34,gui.editor,182,0,sh28_gui_scroll_delta(first_line,restored_line),0,0);}
    sh28_os(host,34,gui.editor,11,1,0,0,0);sh28_os(host,73,gui.editor,0,0,0,0,0);memory.free(selection);memory.free(scroll);sh28_set(design.highlighted,source);
}
unsafe void sh31_gutter(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize dc,usize width,usize height) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh31_fill(host,dc,design.background,0,0,width,height);
    usize stroke=gui.dpi/96;if stroke==0 {stroke=1;}sh31_fill(host,dc,design.edge,width-stroke,0,stroke,height);
    usize first=sh28_os(host,34,gui.editor,206,0,0,0,0);usize count=sh28_os(host,34,gui.editor,186,0,0,0,0);usize line=first;
    ptr byte point=memory.alloc(8);Sh28Bytes label=sh28_bytes(32);usize line_height=sh31_line_height(host,gui);
    while line<count && line<first+150 {
        usize index=sh28_os(host,34,gui.editor,187,line,0,0,0);sh28_workbench_zero(point,8);sh28_os(host,34,gui.editor,1062,sh28_address(point),index,0,0);
        usize top=sh28_read32(point,4);if top<height {sh28_clear(label);sh28_number(label,line+1);sh31_label(host,dc,sh28_view(label),0,top,width-10*gui.dpi/96,line_height,6452603,gui.font,34854);}line=line+1;
    }sh28_free(label);memory.free(point);
}
unsafe void sh31_editor_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize now=sh28_os(host,27,0,0,0,0,0,0);
    if workbench.revision!=design.syntax_revision {design.syntax_revision=workbench.revision;if !text.equal(sh28_view(design.highlighted),sh28_view(workbench.document.body)) {design.syntax_due=now+100;}}
    if design.syntax_due!=0 && now>=design.syntax_due {design.syntax_due=0;sh31_highlight(host,workbench,gui);}
    ptr byte range=memory.alloc(8);sh28_workbench_zero(range,8);sh28_os(host,34,gui.editor,1076,0,sh28_address(range),0,0);usize caret=sh28_read32(range,4);memory.free(range);
    usize first=sh28_os(host,34,gui.editor,206,0,0,0,0);
    if first!=design.first_line {design.syntax_due=now+50;}
    if caret!=design.caret || first!=design.first_line {
        design.caret=caret;design.first_line=first;usize line=sh28_os(host,34,gui.editor,1078,0,caret,0,0);usize start=sh28_os(host,34,gui.editor,187,line,0,0,0);
        usize cursor=sh28_gui_byte_at_unit(workbench.document,caret);usize begin=sh28_gui_byte_at_unit(workbench.document,start);usize column=1;
        while begin<cursor {column=column+1;begin=sh28_next(sh28_view(workbench.document.body),begin);}
        Sh28Bytes label=sh28_bytes(128);sh28_put(label,"Ln ");sh28_number(label,line+1);sh28_put(label,", Col ");sh28_number(label,column);sh28_put(label,"  |  UTF-8  |  Windows (x64)");sh28_gui_text(host,design.details,sh28_view(label));sh28_free(label);sh28_os(host,73,design.gutter,0,1,0,0,0);
    }
}
unsafe bool sh31_paste(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    if sh28_os(host,166,gui.window,0,0,0,0,0)==0 {return false;}
    usize handle=sh28_os(host,167,13,0,0,0,0,0);bool copied=false;
    if handle!=0 {usize pointer=sh28_os(host,168,handle,0,0,0,0,0);if pointer!=0 {usize capacity=sh28_os(host,82,handle,0,0,0,0,0)/2;usize units=0;ptr byte data=sh28_pointer(pointer);while units<capacity && units<=1048576 && sh28_read16(data,units*2)!=0 {units=units+1;}
        if units<capacity && units<=1048576 {sh28_os(host,34,gui.editor,194,1,pointer,0,0);copied=true;}sh28_os(host,169,handle,0,0,0,0,0);}}
    sh28_os(host,170,0,0,0,0,0,0);return copied;
}
