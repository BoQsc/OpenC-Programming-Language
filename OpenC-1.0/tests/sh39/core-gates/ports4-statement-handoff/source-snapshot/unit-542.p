import system.memory;
import system.process;
import system.text;

unsafe bool sh32_reference_open(ref Sh28Host host,ref Sh28Gui gui,text query) {
    if gui.design==null || text.byte_length(query)>1024 {return false;}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if design.reference_process!=0 && sh28_os(host,81,design.reference_process,0,0,0,0,0)!=258 {
        sh28_close(host,design.reference_process);design.reference_process=0;design.reference_pid=0;design.reference_window=0;
    }
    if design.reference_process==0 {
        sh28_set(design.reference_query,query);if !design.reference_query.ok {return false;}Sh29Spawn child=sh29_spawn(host,"docs --gui",query);
        if !child.started {return false;}design.reference_process=child.child;design.reference_pid=child.identity;design.reference_retry=false;sh28_clear(design.reference_query);
    }else {design.reference_retry=true;if text.byte_length(query)>0 {sh28_set(design.reference_query,query);design.reference_sequence=design.reference_sequence+1;}}
    usize now=sh28_os(host,27,0,0,0,0,0,0);design.reference_raise=true;design.reference_due=now;design.reference_deadline=now+5000;return true;
}
unsafe bool sh32_reference_peer(ref Sh28Host host,ref Sh31Design design,usize window) {
    if window==0 || sh28_os(host,42,window,0,0,0,0,0)==0 || sh28_os(host,201,window,0,0,0,0,0)==0 {return false;}
    Sh28Bytes ready=sh28_wide("OpenC.Presentation.Ready.v1");bool prepared=sh28_os(host,100,window,sh28_address(ready.data),0,0,0,0)==1;sh28_free(ready);if !prepared {return false;}
    sh28_u32(host.scratch,0,0);sh28_os(host,104,window,sh28_address(host.scratch),0,0,0,0);
    return sh28_read32(host.scratch,0)==design.reference_pid && sh28_gui_peer(host,window,sh28_gui_file_id(host,process.executable_path()));
}
unsafe void sh32_reference_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if !design.reference_raise || design.reference_process==0 {return;}
    usize now=sh28_os(host,27,0,0,0,0,0,0);if now<design.reference_due {return;}design.reference_due=now+100;
    if sh28_os(host,81,design.reference_process,0,0,0,0,0)!=258 {
        bool reopen=design.reference_retry || design.reference_window!=0;Sh28Bytes query=sh28_bytes(1024);sh28_set(query,sh28_view(design.reference_query));
        sh28_close(host,design.reference_process);design.reference_process=0;design.reference_pid=0;design.reference_window=0;design.reference_raise=false;
        if reopen {if !sh32_reference_open(host,gui,sh28_view(query)) {sh28_status(workbench,"Could not reopen the offline reference");}}
        else {sh28_status(workbench,"The offline reference closed before its window was ready. Press F1 to retry.");}
        sh28_free(query);return;
    }
    usize window=design.reference_window;
    if !sh32_reference_peer(host,design,window) {
        Sh28Bytes kind=sh28_wide("OpenC.SH28.Workbench.v1");window=0;usize count=0;
        while count<256 {window=sh28_os(host,99,0,window,sh28_address(kind.data),0,0,0);if window==0 {break;}if sh32_reference_peer(host,design,window) {break;}count=count+1;}
        if count==256 {window=0;}sh28_free(kind);
    }
    if window==0 {
        if now>=design.reference_deadline {design.reference_raise=false;sh28_status(workbench,"The offline reference window is not ready. Press F1 to retry.");}return;
    }
    design.reference_window=window;
    if design.reference_query.length>0 {
        Sh28Bytes wide=sh28_wide(sh28_view(design.reference_query));ptr byte body=memory.alloc(wide.length+8);memory.store_usize(body,design.reference_sequence);sh28_workbench_copy(body+8,wide.data,wide.length);ptr byte packet=memory.alloc(24);sh28_workbench_zero(packet,24);
        memory.store_usize(packet,1330861107);sh28_u32(packet,8,wide.length+8);memory.store_usize(packet+16,sh28_address(body));usize answer=0;
        usize sent=sh28_os12(host,103,window,74,gui.window,sh28_address(packet),3,25,sh28_address(reinterpret(ptr byte,&answer)),0,0,0,0,0);
        memory.free(packet);memory.free(body);sh28_free(wide);
        if sent==0 {if now<design.reference_deadline {design.reference_due=now+16;return;}design.reference_raise=false;sh28_status(workbench,"The offline reference is not responding. Press F1 to retry.");return;}
        if answer!=1 {design.reference_raise=false;sh28_status(workbench,"The offline reference rejected the request. Press F1 to retry.");return;}
        sh28_clear(design.reference_query);
    }
    if !sh32_reference_peer(host,design,window) {return;}
    usize show=5;if sh28_os(host,109,window,0,0,0,0,0)!=0 {show=9;}
    sh28_os(host,113,design.reference_pid,0,0,0,0,0);sh28_os(host,209,window,show,0,0,0,0);sh28_os(host,112,window,0,0,0,0,0);design.reference_raise=false;
}
unsafe usize sh32_reference_receive(ref Sh28Host host,ref Sh28Gui gui,usize sender,usize packet) {
    if packet==0 || sender==0 || !sh28_gui_peer(host,sender,sh28_gui_file_id(host,process.executable_path())) {return 0;}
    ptr byte data=sh28_pointer(packet);if memory.load_usize(data)!=1330861107 {return 0;}usize count=sh28_read32(data,8);ptr byte body=sh28_pointer(memory.load_usize(data+16));
    if count<10 || count>4106 || count%2!=0 || body==null {return 0;}usize sequence=memory.load_usize(body);ptr byte value=body+8;count=count-8;
    if sequence==0 || sh28_read16(value,count-2)!=0 {return 0;}usize at=0;while at+2<count {if sh28_read16(value,at)==0 {return 0;}at=at+2;}
    ref Sh32Reference state=sh32_state(gui);if state.request_sender==sender && sequence<=state.request_sequence {return 1;}
    sh28_from_wide(state.request,value,count/2);if !state.request.ok {return 0;}state.request_sender=sender;state.request_sequence=sequence;
    if state.request.length>0 {state.request_pending=true;}return 1;
}
