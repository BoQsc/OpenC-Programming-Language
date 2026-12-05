import system.memory;
import system.text;

struct Sh31Icon { usize bitmap; usize dc; usize previous; ptr byte pixels;ptr byte palettes; }
unsafe usize sh31_hex(text value,usize offset) {
    usize digit=sh28_byte(value,offset);if digit>=97 {return digit-87;}return digit-48;
}
unsafe usize sh31_octet(text value,usize offset) {return sh31_hex(value,offset)*16+sh31_hex(value,offset+1);}
usize sh31_icon_find(text name) {
    usize index=0;while index<sh31_icon_count() {if text.equal(name,sh31_icon_name(index)) {return index;}index=index+1;}return sh31_icon_count();
}
unsafe bool sh31_icon_unpack(text data,ptr byte pixels) {
    usize at=0;usize written=0;usize length=text.byte_length(data);if length%2!=0 {return false;}
    while at<length {usize token=sh31_octet(data,at);at=at+2;usize count=token+1;if token>=128 {count=token-128+3;}if count>9216-written {return false;}
        if token<128 {if count>(length-at)/2 {return false;}usize end=written+count;while written<end {*(pixels+written)=cast(byte,sh31_octet(data,at));written=written+1;at=at+2;}}
        else {if length-at<4 {return false;}usize distance=sh31_octet(data,at)+sh31_octet(data,at+2)*256;at=at+4;if distance==0 || distance>written {return false;}usize end=written+count;while written<end {*(pixels+written)=*(pixels+written-distance);written=written+1;}}
    }return written==9216;
}
unsafe bool sh31_icons_init(ref Sh28Host host,ref Sh31Design design) {
    design.icons=memory.alloc(sh31_icon_count()*size_of(Sh31Icon));sh28_workbench_zero(design.icons,sh31_icon_count()*size_of(Sh31Icon));
    usize index=0;
    while index<sh31_icon_count() {
        ref Sh31Icon icon=*reinterpret(ptr Sh31Icon,design.icons+index*size_of(Sh31Icon));
        ptr byte info=memory.alloc(40);sh28_workbench_zero(info,40);sh28_u32(info,0,40);sh28_u32(info,4,48);sh28_u32(info,8,4294967248);sh28_u32(info,12,2097153);
        ptr byte output=memory.alloc(8);sh28_workbench_zero(output,8);
        icon.bitmap=sh28_os(host,135,0,sh28_address(info),0,sh28_address(output),0,0);
        ptr byte pixels=sh28_pointer(memory.load_usize(output));icon.pixels=pixels;memory.free(info);memory.free(output);
        if icon.bitmap==0 || pixels==null {return false;}
        if !sh31_icon_unpack(sh31_icon_data(index),pixels) {return false;}
        icon.palettes=memory.alloc(18432);if icon.palettes==null {return false;}sh28_workbench_copy(icon.palettes,pixels,9216);sh28_workbench_copy(icon.palettes+9216,pixels,9216);
        if sh31_icon_name(index)!="app" {usize at=0;while at<9216 {ptr byte pixel=icon.palettes+9216+at;usize alpha=cast(usize,cast(u8,*(pixel+3)));if alpha>0 && cast(usize,cast(u8,*pixel))*2<alpha && cast(usize,cast(u8,*(pixel+1)))*2<alpha && cast(usize,cast(u8,*(pixel+2)))*2<alpha {*(pixel)=cast(byte,240*alpha/255);*(pixel+1)=cast(byte,232*alpha/255);*(pixel+2)=cast(byte,227*alpha/255);}at=at+4;}}
        icon.dc=sh28_os(host,134,0,0,0,0,0,0);if icon.dc==0 {return false;}
        icon.previous=sh28_os(host,116,icon.dc,icon.bitmap,0,0,0,0);index=index+1;
    }return true;
}
unsafe void sh31_icon_draw(ref Sh28Host host,ref Sh31Design design,usize dc,text name,usize left,usize top,usize size) {
    usize index=sh31_icon_find(name);if index>=sh31_icon_count() {return;}
    ref Sh31Icon icon=*reinterpret(ptr Sh31Icon,design.icons+index*size_of(Sh31Icon));if icon.dc==0 {return;}
    usize width=sh31_icon_bound(index,2);usize height=sh31_icon_bound(index,3);usize target_width=size;usize target_height=size;
    if width>height {target_height=size*height/width;}else {target_width=size*width/height;}
    sh28_os12(host,137,dc,left+(size-target_width)/2,top+(size-target_height)/2,target_width,target_height,icon.dc,sh31_icon_bound(index,0),sh31_icon_bound(index,1),width,height,33488896,0);
}
unsafe void sh31_icons_theme(ref Sh31Design design) {
    usize index=0;while index<sh31_icon_count() {ref Sh31Icon icon=*reinterpret(ptr Sh31Icon,design.icons+index*size_of(Sh31Icon));if icon.pixels!=null && icon.palettes!=null {usize offset=0;if design.night {offset=9216;}sh28_workbench_copy(icon.pixels,icon.palettes+offset,9216);}index=index+1;}
}
unsafe void sh31_icons_free(ref Sh28Host host,ref Sh31Design design) {
    if design.icons==null {return;}usize index=0;
    while index<sh31_icon_count() {
        ref Sh31Icon icon=*reinterpret(ptr Sh31Icon,design.icons+index*size_of(Sh31Icon));
        if icon.dc!=0 {if icon.previous!=0 {sh28_os(host,116,icon.dc,icon.previous,0,0,0,0);}sh28_os(host,136,icon.dc,0,0,0,0,0);}
        if icon.bitmap!=0 {sh28_os(host,61,icon.bitmap,0,0,0,0,0);}if icon.palettes!=null {memory.free(icon.palettes);}index=index+1;
    }memory.free(design.icons);design.icons=null;
}
