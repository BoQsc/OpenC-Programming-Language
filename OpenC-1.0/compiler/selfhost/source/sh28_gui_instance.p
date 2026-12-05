import system.io;
import system.memory;
import system.process;
import system.text;

// System-only IPC. No source is evaluated by an open request, and the receiving
// callback copies bounded data before returning to the sender.
struct Sh28GuiFileId { usize volume; usize high; usize low; bool valid; }
struct Sh28GuiStart { usize gate; usize profile; i32 result; }
unsafe void sh28_gui_instance_api(ref Sh28Host h) {
    sh28_host_bind(h,96,"comctl32.dll","InitCommonControlsEx");
    sh28_host_bind(h,97,"kernel32.dll","CreateMutexW");
    sh28_host_bind(h,98,"kernel32.dll","ReleaseMutex");
    sh28_host_bind(h,99,"user32.dll","FindWindowExW");
    sh28_host_bind(h,100,"user32.dll","GetPropW");
    sh28_host_bind(h,101,"user32.dll","SetPropW");
    sh28_host_bind(h,102,"user32.dll","RemovePropW");
    sh28_host_bind(h,103,"user32.dll","SendMessageTimeoutW");
    sh28_host_bind(h,104,"user32.dll","GetWindowThreadProcessId");
    sh28_host_bind(h,105,"kernel32.dll","OpenProcess");
    sh28_host_bind(h,106,"kernel32.dll","QueryFullProcessImageNameW");
    sh28_host_bind(h,107,"kernel32.dll","CompareStringOrdinal");
    sh28_host_bind(h,108,"kernel32.dll","GetEnvironmentVariableW");
    sh28_host_bind(h,109,"user32.dll","IsIconic");
    sh28_host_bind(h,110,"user32.dll","PostMessageW");
    sh28_host_bind(h,111,"user32.dll","GetScrollPos");
    sh28_host_bind(h,112,"user32.dll","SetForegroundWindow");
    sh28_host_bind(h,113,"user32.dll","AllowSetForegroundWindow");
    sh28_host_bind(h,114,"user32.dll","GetDC");
    sh28_host_bind(h,115,"user32.dll","ReleaseDC");
    sh28_host_bind(h,116,"gdi32.dll","SelectObject");
    sh28_host_bind(h,117,"gdi32.dll","GetTextMetricsW");
    sh28_host_bind(h,118,"gdi32.dll","GetTextExtentPoint32W");
    sh28_u32(h.scratch,0,8);sh28_u32(h.scratch,4,10);sh28_os(h,96,sh28_address(h.scratch),0,0,0,0,0);
}
unsafe Sh28GuiFileId sh28_gui_file_id(ref Sh28Host h,text path) {
    Sh28GuiFileId id=Sh28GuiFileId{volume=0,high=0,low=0,valid=false};
    if text.byte_length(path)==0 || sh28_prefix(path,"@openc/") {return id;}
    Sh28Bytes wide=sh28_wide(path);
    if !wide.ok {sh28_free(wide);return id;}
    usize file=sh28_os12(h,11,sh28_address(wide.data),0,7,0,3,128,0,0,0,0,0,0);sh28_free(wide);
    if file==0 || file==~cast(usize,0) {return id;}
    if sh28_os(h,88,file,sh28_address(h.scratch),0,0,0,0)!=0 {
        id.volume=sh28_read32(h.scratch,28);id.high=sh28_read32(h.scratch,44);id.low=sh28_read32(h.scratch,48);id.valid=true;
    }
    sh28_close(h,file);return id;
}
bool sh28_gui_same_id(Sh28GuiFileId left,Sh28GuiFileId right) {
    return left.valid && right.valid && (left.high!=0 || left.low!=0) && left.volume==right.volume && left.high==right.high && left.low==right.low;
}
unsafe bool sh28_gui_same_path(ref Sh28Host h,text left,text right) {
    if text.equal(left,right) {return true;}
    Sh28Bytes a=sh28_wide(left);Sh28Bytes b=sh28_wide(right);
    bool same=a.ok && b.ok && sh28_os(h,107,sh28_address(a.data),(a.length-2)/2,sh28_address(b.data),(b.length-2)/2,1,0)==2;
    sh28_free(a);sh28_free(b);return same;
}
unsafe usize sh28_gui_profile(ref Sh28Host h) {
    Sh28Bytes key=sh28_wide("LOCALAPPDATA");ptr byte value=memory.alloc(65536);
    usize n=sh28_os(h,108,sh28_address(key.data),sh28_address(value),32768,0,0,0);sh28_free(key);
    if n>=32768 {n=0;}
    usize first=2166136261;usize second=2246822519;usize at=0;
    while at<n {
        usize unit=sh28_read16(value,at*2);if unit>=65 && unit<=90 {unit=unit+32;}if unit==47 {unit=92;}
        first=((first^unit)*16777619)&4294967295;second=((second^unit)*3266489917)&4294967295;at=at+1;
    }
    memory.free(value);usize token=(first<<32)|second;if token==0 {token=1;}return token;
}
unsafe bool sh28_gui_peer(ref Sh28Host h,usize window,Sh28GuiFileId expected) {
    sh28_u32(h.scratch,0,0);sh28_os(h,104,window,sh28_address(h.scratch),0,0,0,0);
    usize process=sh28_os(h,105,4096,0,sh28_read32(h.scratch,0),0,0,0);if process==0 {return false;}
    ptr byte data=memory.alloc(65536);usize units=32768;
    bool okay=sh28_os(h,106,process,0,sh28_address(data),sh28_address(reinterpret(ptr byte,&units)),0,0)!=0;
    sh28_close(h,process);Sh28Bytes name=sh28_bytes(32768);
    if okay && units<32768 {sh28_from_wide(name,data,units);}else {okay=false;}
    if okay {okay=sh28_gui_same_id(expected,sh28_gui_file_id(h,sh28_view(name))) || sh28_gui_same_path(h,process.executable_path(),sh28_view(name));}
    sh28_free(name);memory.free(data);return okay;
}
unsafe void sh28_gui_gate_release(ref Sh28Host h,usize gate) {
    if gate!=0 {sh28_os(h,98,gate,0,0,0,0,0);sh28_close(h,gate);}
}
// 1: forwarded, 0: caller owns startup gate, -1: failed without opening a file.
unsafe Sh28GuiStart sh28_gui_gate(ref Sh28Host h,text path,bool fresh) {
    usize gate=0;usize profile=sh28_gui_profile(h);Sh28GuiFileId self_id=sh28_gui_file_id(h,process.executable_path());
    Sh28Bytes name=sh28_bytes(256);sh28_put(name,"Local\\OpenC.Editor.Tabs.v1.");
    sh28_number(name,self_id.volume);sh28_put(name,".");sh28_number(name,self_id.high);sh28_put(name,".");sh28_number(name,self_id.low);sh28_put(name,".");sh28_number(name,profile);
    Sh28Bytes wide=sh28_wide(sh28_view(name));sh28_free(name);
    gate=sh28_os(h,97,0,0,sh28_address(wide.data),0,0,0);sh28_free(wide);if gate==0 {return Sh28GuiStart{gate=0,profile=profile,result=-1};}
    usize waited=sh28_os(h,81,gate,10000,0,0,0,0);
    if waited!=0 && waited!=128 {sh28_close(h,gate);return Sh28GuiStart{gate=0,profile=profile,result=-1};}
    if fresh {return Sh28GuiStart{gate=gate,profile=profile,result=0};}
    Sh28Bytes kind=sh28_wide("OpenC.SH28.Workbench.v1");Sh28Bytes property=sh28_wide("OpenC.Editor.Tabs.v1");
    Sh28Bytes file=sh28_wide(path);ptr byte packet=memory.alloc(24);sh28_workbench_zero(packet,24);
    memory.store_usize(packet,1330861105);sh28_u32(packet,8,file.length);memory.store_usize(packet+16,sh28_address(file.data));
    usize window=0;usize count=0;bool forwarded=false;
    while count<256 {
        window=sh28_os(h,99,0,window,sh28_address(kind.data),0,0,0);if window==0 {break;}
        if sh28_os(h,100,window,sh28_address(property.data),0,0,0,0)==profile && sh28_gui_peer(h,window,self_id) {
            usize answer=0;sh28_u32(h.scratch,0,0);sh28_os(h,104,window,sh28_address(h.scratch),0,0,0,0);
            sh28_os(h,113,sh28_read32(h.scratch,0),0,0,0,0,0);
            usize sent=sh28_os12(h,103,window,74,0,sh28_address(packet),3,2000,sh28_address(reinterpret(ptr byte,&answer)),0,0,0,0,0);
            if sent!=0 && answer==1 {
                sh28_os(h,40,window,4,0,0,0,0);sh28_os(h,112,window,0,0,0,0,0);forwarded=true;break;
            }
        }
        count=count+1;
    }
    memory.free(packet);sh28_free(file);sh28_free(property);sh28_free(kind);
    if forwarded {sh28_gui_gate_release(h,gate);return Sh28GuiStart{gate=0,profile=profile,result=1};}
    return Sh28GuiStart{gate=gate,profile=profile,result=0};
}
unsafe usize sh28_gui_receive(ref Sh28Gui g,usize packet) {
    if g.reference || g.closing || packet==0 {return 0;}
    ptr byte data=sh28_pointer(packet);
    if memory.load_usize(data)!=1330861105 {return 0;}
    usize n=sh28_read32(data,8);ptr byte path=sh28_pointer(memory.load_usize(data+16));
    if n<2 || n>65536 || n%2!=0 || path==null || sh28_read16(path,n-2)!=0 {return 0;}
    usize at=0;while at+2<n {if sh28_read16(path,at)==0 {return 0;}at=at+2;}
    Sh28Bytes value=sh28_bytes(32768);sh28_from_wide(value,path,n/2);
    bool valid=value.ok && (value.length==0 || sh28_shell_absolute(sh28_view(value)) || sh28_prefix(sh28_view(value),"@openc/"));
    if valid && value.length+4<=g.open_requests.capacity-g.open_requests.length {
        usize begin=g.open_requests.length;sh28_u32(g.open_requests.data,begin,value.length);g.open_requests.length=begin+4;
        sh28_put(g.open_requests,sh28_view(value));sh28_free(value);return 1;
    }
    sh28_free(value);return 0;
}
