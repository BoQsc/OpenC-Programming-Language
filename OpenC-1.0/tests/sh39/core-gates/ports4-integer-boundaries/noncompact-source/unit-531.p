import system.memory;
import system.text;

unsafe usize sh31_wheel_setting(ref Sh28Host host,usize action) {
    ptr byte setting=memory.alloc(4);sh28_u32(setting,0,3);sh28_os(host,191,action,0,sh28_address(setting),0,0,0);usize count=sh28_read32(setting,0);memory.free(setting);return count;
}
isize sh31_wheel_delta(usize key) {usize raw=(key>>16)&65535;isize delta=cast(isize,raw);if raw>=32768 {delta=delta-65536;}return delta;}
usize sh31_scroll_word(isize value) {if value>=0 {return cast(usize,value);}return ~cast(usize,-value)+1;}
unsafe void sh31_horizontal_scroll(ref Sh28Host host,ref Sh28Gui gui,isize steps) {
    ptr byte point=memory.alloc(8);sh28_workbench_zero(point,8);sh28_os(host,34,gui.editor,1245,0,sh28_address(point),0,0);
    ptr byte info=memory.alloc(28);usize axis=0;while axis<2 {sh28_workbench_zero(info,28);sh28_u32(info,0,28);sh28_u32(info,4,4);if sh28_os(host,193,gui.editor,axis,sh28_address(info),0,0,0)!=0 {sh28_u32(point,axis*4,sh28_read32(info,20));}axis=axis+1;}memory.free(info);
    isize wanted=cast(isize,sh28_read32(point,0))+steps*cast(isize,sh28_gui_character_width(host,gui));if wanted<0 {wanted=0;}sh28_u32(point,0,cast(usize,wanted));sh28_os(host,34,gui.editor,1246,0,sh28_address(point),0,0);memory.free(point);
}
unsafe bool sh31_editor_wheel(ref Sh28Host host,ref Sh28Gui gui,usize message,usize key) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize action=104;if message==526 {action=108;}usize count=sh31_wheel_setting(host,action);if count==4294967295 {return false;}if count>100 {count=100;}
    isize delta=sh31_wheel_delta(key);if delta==0 || count==0 {return true;}
    isize remainder=design.editor_wheel;if message==526 {remainder=design.horizontal_wheel;}isize total=remainder+delta*cast(isize,count);isize steps=total/120;
    if message==526 {design.horizontal_wheel=total%120;if steps!=0 {sh31_horizontal_scroll(host,gui,steps);}}
    else {design.editor_wheel=total%120;if steps!=0 {sh28_os(host,34,gui.editor,182,0,sh31_scroll_word(-steps),0,0);}}
    if steps!=0 {sh28_os(host,73,design.gutter,0,0,0,0,0);}return true;
}

unsafe void sh31_format(ref Sh28Host host,ref Sh28Gui gui,ptr byte range,ptr byte format,ptr byte current,usize begin,usize end,usize color,bool italic) {
    sh28_u32(range,0,begin);sh28_u32(range,4,end);sh28_os(host,34,gui.editor,1079,0,sh28_address(range),0,0);
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh28_u32(format,20,sh28_rgb_windows(sh31_tone(design,color)));usize effects=0;if italic {effects=2;}sh28_u32(format,8,effects);
    sh28_u32(current,0,116);usize mask=sh28_os(host,34,gui.editor,1082,1,sh28_address(current),0,0);
    if (mask&1073741826)==1073741826 && sh28_read32(current,20)==sh28_read32(format,20) && (sh28_read32(current,8)&1073741826)==effects {return;}
    sh28_os(host,34,gui.editor,1092,1,sh28_address(format),0,0);
}
bool sh31_word(usize character) {return (character>=65 && character<=90) || (character>=97 && character<=122) || (character>=48 && character<=57) || character==95;}
bool sh31_syntax_delimiter(usize character) {return character==47 || character==42 || character==34 || character==39 || character==92;}
unsafe bool sh31_edit_safe(text previous,text current,usize begin,usize old_end,usize new_end) {
    if begin>0 && sh31_syntax_delimiter(sh28_byte(previous,begin-1)) {return false;}
    if sh31_syntax_delimiter(sh28_byte(previous,old_end)) || sh31_syntax_delimiter(sh28_byte(current,new_end)) {return false;}
    usize offset=begin;while offset<old_end {usize character=sh28_byte(previous,offset);if sh31_syntax_delimiter(character) || character==10 || character==13 {return false;}offset=offset+1;}
    offset=begin;while offset<new_end {usize character=sh28_byte(current,offset);if sh31_syntax_delimiter(character) || character==10 || character==13 {return false;}offset=offset+1;}return true;
}
unsafe void sh31_select_identifier(ref Sh28Host host,ref Sh28Gui gui,usize position) {
    ptr byte point=memory.alloc(8);scope memory.free(point);usize horizontal=position&65535;usize vertical=(position>>16)&65535;
    if horizontal>=32768 {horizontal=horizontal+4294901760;}if vertical>=32768 {vertical=vertical+4294901760;}sh28_u32(point,0,horizontal);sh28_u32(point,4,vertical);
    usize clicked=sh28_os(host,34,gui.editor,215,0,sh28_address(point),0,0);usize total=sh28_os(host,37,gui.editor,0,0,0,0,0);if clicked>total {return;}
    sh28_os(host,34,gui.editor,1062,sh28_address(point),clicked,0,0);isize origin_x=cast(isize,sh28_read32(point,0));isize origin_y=cast(isize,sh28_read32(point,4));isize click_x=cast(isize,horizontal);isize click_y=cast(isize,vertical);
    if origin_x>=2147483648 {origin_x=origin_x-4294967296;}if origin_y>=2147483648 {origin_y=origin_y-4294967296;}if click_x>=2147483648 {click_x=click_x-4294967296;}if click_y>=2147483648 {click_y=click_y-4294967296;}
    if clicked>0 && click_x<origin_x && click_y>=origin_y {clicked=clicked-1;}if clicked>=total {return;}
    usize line=sh28_os(host,34,gui.editor,1078,0,clicked,0,0);usize begin=sh28_os(host,34,gui.editor,187,line,0,0,0);usize length=sh28_os(host,34,gui.editor,193,clicked,0,0,0);
    if begin>clicked || length==0 || length>total || clicked-begin>=length {return;}ptr byte body=memory.alloc((length+1)*2);scope memory.free(body);
    ptr byte range=memory.alloc(16);scope memory.free(range);sh28_u32(range,0,begin);sh28_u32(range,4,begin+length);memory.store_usize(range+8,sh28_address(body));
    usize copied=sh28_os(host,34,gui.editor,1099,0,sh28_address(range),0,0);usize offset=clicked-begin;if offset>=copied || !sh31_word(sh28_read16(body,offset*2)) {return;}
    usize left=offset;usize right=offset+1;while left>0 && sh31_word(sh28_read16(body,(left-1)*2)) {left=left-1;}while right<copied && sh31_word(sh28_read16(body,right*2)) {right=right+1;}
    sh28_u32(range,0,begin+left);sh28_u32(range,4,begin+right);sh28_os(host,34,gui.editor,1079,0,sh28_address(range),0,0);
}
bool sh31_keyword(text word) {
    return word=="import" || word=="export" || word=="external" || word=="unsafe" || word=="const" || word=="ref" || word=="out" || word=="own" || word=="scope" || word=="return" || word=="if" || word=="else" || word=="while" || word=="for" || word=="break" || word=="continue" || word=="struct" || word=="enum" || word=="true" || word=="false" || word=="null" || word=="cast" || word=="reinterpret";
}
bool sh31_type_word(text word) {return word=="void" || word=="bool" || word=="byte" || word=="text" || word=="status" || word=="ptr" || word=="usize" || word=="isize" || word=="i8" || word=="i16" || word=="i32" || word=="i64" || word=="u8" || word=="u16" || word=="u32" || word=="u64" || word=="f32" || word=="f64";}
unsafe void sh31_editor_base(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);design.syntax_checkpoint_valid=false;design.syntax_local=false;design.syntax_full=true;usize modified=sh28_os(host,34,gui.editor,184,0,0,0,0);ptr byte format=memory.alloc(116);sh28_workbench_zero(format,116);sh28_u32(format,0,116);sh28_u32(format,4,1073741824);sh28_u32(format,20,sh28_rgb_windows(sh31_tone(design,1515561)));
    sh28_os(host,34,gui.editor,1092,0,sh28_address(format),0,0);sh28_os(host,34,gui.editor,1092,4,sh28_address(format),0,0);memory.free(format);sh28_os(host,34,gui.editor,185,modified,0,0,0);design.syntax_due=1;
}
unsafe void sh31_highlight(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);text source=sh28_view(workbench.document.body);
    ptr byte selection=memory.alloc(8);ptr byte scroll=memory.alloc(8);sh28_workbench_zero(selection,8);sh28_workbench_zero(scroll,8);
    sh28_os(host,34,gui.editor,1076,0,sh28_address(selection),0,0);sh28_os(host,34,gui.editor,1245,0,sh28_address(scroll),0,0);
    usize modified=sh28_os(host,34,gui.editor,184,0,0,0,0);sh28_os(host,34,gui.editor,11,0,0,0,0);
    usize first_line=sh28_os(host,34,gui.editor,206,0,0,0,0);usize visible_begin=sh28_os(host,34,gui.editor,187,first_line,0,0,0);if visible_begin>1024 {visible_begin=visible_begin-1024;}else {visible_begin=0;}sh28_os(host,39,gui.editor,sh28_address(host.scratch),0,0,0,0);usize rows=sh28_read32(host.scratch,12)/sh31_line_height(host,gui)+2;usize total=sh28_os(host,37,gui.editor,0,0,0,0,0);usize visible_end=sh28_os(host,34,gui.editor,187,first_line+rows,0,0,0);if visible_end>total {visible_end=total;}if visible_end<visible_begin+4096 && total>visible_end {visible_end=visible_begin+4096;if visible_end>total {visible_end=total;}}if visible_end>visible_begin+131072 {visible_end=visible_begin+131072;}
    ptr byte range=memory.alloc(8);ptr byte format=memory.alloc(116);sh28_workbench_zero(format,116);sh28_u32(format,0,116);sh28_u32(format,4,1073741826);
    ptr byte current=memory.alloc(116);sh28_workbench_zero(current,116);if visible_begin==visible_end {sh31_format(host,gui,range,format,current,visible_begin,visible_end,1515561,false);}
    usize at=0;usize units=0;usize ranges=0;usize started=sh28_os(host,27,0,0,0,0,0,0);bool incomplete=false;if design.syntax_checkpoint_valid && design.syntax_checkpoint_units<=visible_begin {at=design.syntax_checkpoint_byte;units=design.syntax_checkpoint_units;}
    usize checkpoint_byte=at;usize checkpoint_units=units;
    usize run_begin=visible_begin;usize run_end=visible_begin;usize run_color=1515561;bool run_italic=false;
    bool local=design.syntax_local && design.syntax_edit && !design.syntax_full;bool run_dirty=false;usize dirty_begin=design.syntax_edit_begin;if dirty_begin>0 {dirty_begin=dirty_begin-1;}
    while at<text.byte_length(source) && units<visible_end && ranges<8192 {
        if units<=visible_begin {checkpoint_byte=at;checkpoint_units=units;}
        usize begin=at;usize first=units;usize character=sh28_byte(source,at);usize color=1515561;bool italic=false;
        if character==47 && sh28_byte(source,at+1)==47 {
            at=at+2;if memory.load_usize(host.api+225*8)!=0 {usize found=sh28_os(host,225,sh28_address(workbench.document.body.data+at),10,text.byte_length(source)-at,0,0,0);if found==0 {at=text.byte_length(source);}else {at=found-sh28_address(workbench.document.body.data);}}else {while at<text.byte_length(source) && sh28_byte(source,at)!=10 {at=at+1;}}color=2254369;italic=true;
        }else if character==47 && sh28_byte(source,at+1)==42 {
            at=at+2;while at<text.byte_length(source) && !(sh28_byte(source,at)==42 && sh28_byte(source,at+1)==47) {at=at+1;}if at<text.byte_length(source) {at=at+2;}color=2254369;italic=true;
        }else if character==34 || character==39 {
            usize quote=character;at=at+1;while at<text.byte_length(source) {usize next=sh28_byte(source,at);at=at+1;if next==92 && at<text.byte_length(source) {at=at+1;}else if next==quote {break;}}color=10687765;
        }else if sh31_word(character) {
            at=at+1;while at<text.byte_length(source) && sh31_word(sh28_byte(source,at)) {at=at+1;}
            text word=project_slice(source,begin,at-begin);if sh31_keyword(word) {color=7995573;}else if sh31_type_word(word) || (character>=48 && character<=57) {color=26316;}
        }else {at=sh28_next(source,at);}
        usize token_units=at-begin;if character>=128 || character==47 || character==34 || character==39 {token_units=sh28_os(host,204,65001,8,sh28_address(workbench.document.body.data+begin),at-begin,0,0);if token_units==0 {usize scan=begin;while scan<at {if sh28_byte(source,scan)>=240 {token_units=token_units+2;}else {token_units=token_units+1;}scan=sh28_next(source,scan);}}}units=units+token_units;
        if units<=visible_begin && sh28_os(host,27,0,0,0,0,0,0)-started>=8 {checkpoint_byte=at;checkpoint_units=units;incomplete=true;break;}
        if units>visible_begin {usize begin_unit=first;if begin_unit<visible_begin {begin_unit=visible_begin;}usize end_unit=units;if end_unit>visible_end {end_unit=visible_end;}
            bool dirty=!local || (at>=dirty_begin && begin<=design.syntax_edit_end+1);
            if run_end>run_begin && color==run_color && italic==run_italic && begin_unit==run_end {run_end=end_unit;run_dirty=run_dirty || dirty;}
            else {if run_end>run_begin {if run_dirty {sh31_format(host,gui,range,format,current,run_begin,run_end,run_color,run_italic);}ranges=ranges+1;}run_begin=begin_unit;run_end=end_unit;run_color=color;run_italic=italic;run_dirty=dirty;}
        }
    }
    if run_end>run_begin && run_dirty {sh31_format(host,gui,range,format,current,run_begin,run_end,run_color,run_italic);}
    memory.free(current);
    sh28_os(host,34,gui.editor,1079,0,sh28_address(selection),0,0);sh28_os(host,34,gui.editor,1246,0,sh28_address(scroll),0,0);sh28_os(host,34,gui.editor,185,modified,0,0,0);
    usize restored_line=sh28_os(host,34,gui.editor,206,0,0,0,0);if restored_line!=first_line {sh28_os(host,34,gui.editor,182,0,sh28_gui_scroll_delta(first_line,restored_line),0,0);}
    sh28_os(host,34,gui.editor,11,1,0,0,0);sh28_os(host,73,gui.editor,0,0,0,0,0);memory.free(selection);memory.free(scroll);memory.free(range);memory.free(format);design.syntax_checkpoint_byte=checkpoint_byte;design.syntax_checkpoint_units=checkpoint_units;design.syntax_checkpoint_valid=true;if incomplete {design.syntax_due=sh28_os(host,27,0,0,0,0,0,0)+1;return;}design.syntax_edit=false;design.syntax_local=false;design.syntax_full=false;sh28_set(design.highlighted,source);design.highlight_begin=visible_begin;design.highlight_end=visible_end;
}
unsafe void sh31_gutter(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize dc,usize width,usize height) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh31_fill(host,dc,design.background,0,0,width,height);
    usize stroke=gui.dpi/96;if stroke==0 {stroke=1;}sh31_fill(host,dc,design.edge,width-stroke,0,stroke,height);
    usize first=sh28_os(host,34,gui.editor,206,0,0,0,0);usize count=sh28_os(host,34,gui.editor,186,0,0,0,0);usize line=first;
    ptr byte point=memory.alloc(8);Sh28Bytes label=sh28_bytes(32);usize line_height=sh31_line_height_dc(host,gui,dc);
    usize visible_rows=height/line_height+2;if visible_rows>150 {visible_rows=150;}while line<count && line<first+visible_rows {
        usize index=sh28_os(host,34,gui.editor,187,line,0,0,0);sh28_workbench_zero(point,8);sh28_os(host,34,gui.editor,1062,sh28_address(point),index,0,0);
        usize top=sh28_read32(point,4);if top<height {sh28_clear(label);sh28_number(label,line+1);sh31_label(host,dc,sh28_view(label),0,top,width-10*gui.dpi/96,line_height,sh31_tone(design,6452603),gui.font,34854);}line=line+1;
    }sh28_free(label);memory.free(point);
}
unsafe void sh31_editor_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize now=sh28_os(host,27,0,0,0,0,0,0);
    if workbench.revision!=design.syntax_revision {design.syntax_revision=workbench.revision;if !text.equal(sh28_view(design.highlighted),sh28_view(workbench.document.body)) {design.syntax_due=now+100;}}
    ptr byte range=memory.alloc(8);sh28_workbench_zero(range,8);sh28_os(host,34,gui.editor,1076,0,sh28_address(range),0,0);usize caret=sh28_read32(range,4);memory.free(range);
    usize first=sh28_os(host,34,gui.editor,206,0,0,0,0);
    if first!=design.first_line {
        design.syntax_local=false;design.syntax_full=true;
        design.scroll_due=now+150;usize begin_unit=sh28_os(host,34,gui.editor,187,first,0,0,0);
        sh28_os(host,39,gui.editor,sh28_address(host.scratch),0,0,0,0);usize rows=sh28_read32(host.scratch,12)/sh31_line_height(host,gui)+2;
        usize end_unit=sh28_os(host,34,gui.editor,187,first+rows,0,0,0);usize total=sh28_os(host,37,gui.editor,0,0,0,0,0);if end_unit>total {end_unit=total;}if end_unit>begin_unit+2048 {end_unit=begin_unit+2048;}
        if begin_unit<design.highlight_begin || end_unit>design.highlight_end {design.syntax_due=now+150;}
    }
    if gui.editor_input_due==0 && design.syntax_due!=0 && now>=design.syntax_due && now>=design.scroll_due && sh28_os(host,192,0,0,0,0,0,0)!=gui.editor {design.syntax_due=0;sh31_highlight(host,workbench,gui);}
    usize line_count=sh28_os(host,34,gui.editor,186,0,0,0,0);bool gutter_changed=first!=design.first_line || line_count!=design.gutter_lines;
    if caret!=design.caret || first!=design.first_line {
        design.caret=caret;design.first_line=first;usize line=sh28_os(host,34,gui.editor,1078,0,caret,0,0);usize start=sh28_os(host,34,gui.editor,187,line,0,0,0);
        usize column=sh31_column(host,gui,start,caret);
        Sh28Bytes label=sh28_bytes(128);sh28_put(label,"Ln ");sh28_number(label,line+1);sh28_put(label,", Col ");sh28_number(label,column);sh28_put(label,"  |  UTF-8  |  Windows (x64)");sh28_gui_text(host,design.details,sh28_view(label));sh28_free(label);
    }
    if gutter_changed {design.gutter_lines=line_count;sh28_os(host,73,design.gutter,0,0,0,0,0);}
}
unsafe usize sh31_column(ref Sh28Host host,ref Sh28Gui gui,usize begin,usize end) {
    if end<begin || end-begin>2097152 {return 1;}ptr byte body=memory.alloc((end-begin+1)*2);scope memory.free(body);ptr byte range=memory.alloc(16);scope memory.free(range);
    sh28_u32(range,0,begin);sh28_u32(range,4,end);memory.store_usize(range+8,sh28_address(body));usize copied=sh28_os(host,34,gui.editor,1099,0,sh28_address(range),0,0);usize at=0;usize column=1;
    while at<copied {usize character=sh28_read16(body,at*2);at=at+1;if character>=55296 && character<=56319 && at<copied {usize next=sh28_read16(body,at*2);if next>=56320 && next<=57343 {at=at+1;}}column=column+1;}return column;
}
unsafe bool sh31_paste(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    if sh28_os(host,166,gui.window,0,0,0,0,0)==0 {return false;}
    usize handle=sh28_os(host,167,13,0,0,0,0,0);bool copied=false;
    if handle!=0 {usize pointer=sh28_os(host,168,handle,0,0,0,0,0);if pointer!=0 {usize capacity=sh28_os(host,82,handle,0,0,0,0,0)/2;usize units=0;ptr byte data=sh28_pointer(pointer);while units<capacity && units<=1048576 && sh28_read16(data,units*2)!=0 {units=units+1;}
        if units<capacity && units<=1048576 {sh28_os(host,34,gui.editor,194,1,pointer,0,0);copied=true;}sh28_os(host,169,handle,0,0,0,0,0);}}
    sh28_os(host,170,0,0,0,0,0,0);return copied;
}
