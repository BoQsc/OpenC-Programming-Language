import system.memory;
import system.text;

struct Sh34Topic {text row;text identity;text resource_name;}
unsafe void sh34_reference_begin(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh32Reference state=sh32_state(gui);state.presentation_depth=state.presentation_depth+1;if state.presentation_depth>1 {return;}state.presentation_full=false;(*reinterpret(ptr Sh31Design,gui.design)).arranging=true;state.presentation_shown=(sh28_os(host,142,gui.window,4294967280,0,0,0,0)&268435456)!=0;if state.presentation_shown {sh28_os(host,34,gui.window,11,0,0,0,0);}sh28_os(host,34,gui.editor,11,0,0,0,0);sh28_os(host,34,gui.browser,11,0,0,0,0);sh28_os(host,34,gui.terminal,11,0,0,0,0);
}
unsafe void sh34_reference_end(ref Sh28Host host,ref Sh28Gui gui,bool full) {
    ref Sh32Reference state=sh32_state(gui);if state.presentation_depth==0 {return;}if full {state.presentation_full=true;}state.presentation_depth=state.presentation_depth-1;if state.presentation_depth>0 {return;}
    sh28_os(host,34,gui.editor,11,1,0,0,0);sh28_os(host,34,gui.browser,11,1,0,0,0);sh28_os(host,34,gui.terminal,11,1,0,0,0);if sh32_state(gui).presentation_shown {sh28_os(host,34,gui.window,11,1,0,0,0);}(*reinterpret(ptr Sh31Design,gui.design)).arranging=false;sh31_scrollbars_tick(host,gui);
    if state.presentation_full {sh28_os(host,187,gui.window,0,0,389,0,0);}else {sh28_os(host,73,gui.editor,0,0,0,0,0);sh28_os(host,73,gui.browser,0,0,0,0,0);sh28_os(host,73,gui.terminal,0,0,0,0,0);sh28_os(host,187,gui.window,0,0,384,0,0);}
}
unsafe usize sh34_topic_hash(text value) {
    usize hash=2166136261;usize at=0;while at<text.byte_length(value) {hash=((hash^cast(usize,sh28_byte(value,at)))*16777619)&4294967295;at=at+1;}return hash%8192;
}
unsafe void sh34_catalog_key(ref Sh32Reference state,text key,usize row) {
    usize slot=sh34_topic_hash(key);usize probes=0;while probes<8192 {usize stored=memory.load_usize(state.catalog_hash+slot*8);if stored==0 {memory.store_usize(state.catalog_hash+slot*8,row+1);return;}ref Sh34Topic entry=*reinterpret(ptr Sh34Topic,state.catalog+(stored-1)*size_of(Sh34Topic));if text.equal(entry.identity,key) || text.equal(entry.resource_name,key) {return;}slot=(slot+1)%8192;probes=probes+1;}
}
unsafe bool sh34_catalog_init(ref Sh28Gui gui) {
    ref Sh32Reference state=sh32_state(gui);text index=sh29_index();state.catalog_text=sh28_bytes(text.byte_length(index));sh28_put(state.catalog_text,index);
    state.catalog=memory.alloc(4096*size_of(Sh34Topic));state.catalog_hash=memory.alloc(8192*8);if state.catalog==null || state.catalog_hash==null || !state.catalog_text.ok {return false;}sh28_workbench_zero(state.catalog_hash,65536);
    usize at=0;while at<state.catalog_text.length && state.catalog_count<4096 {text row=sh29_next_line(sh28_view(state.catalog_text),at);if text.byte_length(row)==0 {break;}ref Sh34Topic entry=*reinterpret(ptr Sh34Topic,state.catalog+state.catalog_count*size_of(Sh34Topic));entry.row=row;entry.identity=sh29_field(row,0);entry.resource_name=sh29_field(row,2);sh34_catalog_key(state,entry.identity,state.catalog_count);sh34_catalog_key(state,entry.resource_name,state.catalog_count);state.catalog_count=state.catalog_count+1;}
    return state.catalog_count>0;
}
unsafe usize sh34_topic_find(ref Sh28Gui gui,text key) {
    ref Sh32Reference state=sh32_state(gui);usize slot=sh34_topic_hash(key);usize probes=0;while probes<8192 {usize stored=memory.load_usize(state.catalog_hash+slot*8);if stored==0 {return 4096;}ref Sh34Topic entry=*reinterpret(ptr Sh34Topic,state.catalog+(stored-1)*size_of(Sh34Topic));if text.equal(entry.identity,key) || text.equal(entry.resource_name,key) {return stored-1;}slot=(slot+1)%8192;probes=probes+1;}return 4096;
}
unsafe text sh34_topic_row(ref Sh28Gui gui,usize row) {
    ref Sh32Reference state=sh32_state(gui);if row>=state.catalog_count {return "";}return (*reinterpret(ptr Sh34Topic,state.catalog+row*size_of(Sh34Topic))).row;
}
unsafe void sh34_color(ref Sh28Host host,ref Sh28Gui gui,ptr byte format,usize begin,usize end,usize color) {
    sh28_u32(format,20,sh28_rgb_windows(color));sh28_os(host,34,gui.editor,177,begin,end,0,0);sh28_os(host,34,gui.editor,1092,1,sh28_address(format),0,0);
}
unsafe void sh34_recolor(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ref Sh32Reference state=sh32_state(gui);ptr byte selection=memory.alloc(8);ptr byte scroll=memory.alloc(8);ptr byte format=memory.alloc(116);sh28_workbench_zero(format,116);sh28_u32(format,0,116);sh28_u32(format,4,1073741824);
    sh28_os(host,34,gui.editor,1076,0,sh28_address(selection),0,0);sh28_os(host,34,gui.editor,1245,0,sh28_address(scroll),0,0);sh28_os(host,34,gui.editor,11,0,0,0,0);sh34_color(host,gui,format,0,~cast(usize,0),sh31_tone(design,1515561));
    usize at=0;while at<state.color_count {ptr byte entry=state.color_spans+at*24;usize color=memory.load_usize(entry+16);if color==556765 && design.night {color=7774975;}else {color=sh31_tone(design,color);}sh34_color(host,gui,format,memory.load_usize(entry),memory.load_usize(entry+8),color);at=at+1;}
    sh28_os(host,34,gui.editor,1079,0,sh28_address(selection),0,0);sh28_os(host,34,gui.editor,1246,0,sh28_address(scroll),0,0);if !design.arranging {sh28_os(host,34,gui.editor,11,1,0,0,0);sh28_os(host,73,gui.editor,0,0,0,0,0);}memory.free(selection);memory.free(scroll);memory.free(format);
}
