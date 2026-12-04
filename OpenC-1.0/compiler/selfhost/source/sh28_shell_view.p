import system.memory;
import system.text;

// A bounded GUI tick, using the system Shell automation interfaces. No worker,
// script host, clipboard, registry write or process-global COM owner is needed.
struct Sh28ShellViewApi { usize clear; usize length; usize string; usize compare; }

unsafe ptr byte sh28_shell_view_variant() {
    ptr byte value = memory.alloc(24); // Win64 VARIANT, including BRECORD.
    memory.store_usize(value,0); memory.store_usize(value+8,0); memory.store_usize(value+16,0);
    return value;
}
unsafe void sh28_shell_view_drop(usize clear, ptr byte value) {
    if value != null {
        sh28_shell_call(clear,1,sh28_platform_word(value),0,0,0,0,0,0,0,0,0,0);
        memory.free(value);
    }
}
unsafe usize sh28_shell_view_dispatch(ptr byte variant) {
    if (memory.load_usize(variant)&65535) != 9 { return 0; }
    return memory.load_usize(variant+8);
}
unsafe bool sh28_shell_view_invoke(usize object,text name,usize flags,
    ptr byte arguments,usize count,ptr byte result) {
    if object == 0 { return false; }
    ptr byte table = sh28_platform_pointer(memory.load_usize(sh28_platform_pointer(object)));
    usize ids = memory.load_usize(table+40);
    usize invoke = memory.load_usize(table+48);
    if ids == 0 || invoke == 0 { return false; }
    ptr byte wide = sh28_platform_utf16(name); if wide == null { return false; }
    scope memory.free(wide);
    ptr byte names = memory.alloc(8); scope memory.free(names);
    ptr byte iid = memory.alloc(16); scope memory.free(iid);
    ptr byte id = memory.alloc(8); scope memory.free(id);
    ptr byte params = memory.alloc(24); scope memory.free(params);
    memory.store_usize(names,sh28_platform_word(wide));
    memory.store_usize(iid,0); memory.store_usize(iid+8,0); memory.store_usize(id,0);
    memory.store_usize(params,sh28_platform_word(arguments));
    memory.store_usize(params+8,0); memory.store_usize(params+16,count);
    usize found = sh28_shell_call(ids,6,object,sh28_platform_word(iid),
        sh28_platform_word(names),1,1024,sh28_platform_word(id),0,0,0,0,0)&4294967295;
    if found >= 2147483648 { return false; }
    usize called = sh28_shell_call(invoke,9,object,memory.load_usize(id),
        sh28_platform_word(iid),1024,flags,sh28_platform_word(params),
        sh28_platform_word(result),0,0,0,0)&4294967295;
    return called < 2147483648;
}
unsafe usize sh28_shell_view_unit(ptr byte wide,usize index) {
    return cast(usize,cast(u8,*(wide+index*2))) |
        (cast(usize,cast(u8,*(wide+index*2+1)))<<8);
}
unsafe bool sh28_shell_view_same(ref Sh28ShellViewApi api,ptr byte expected,
    usize expected_length,ptr byte variant) {
    if (memory.load_usize(variant)&65535) != 8 { return false; }
    usize actual = memory.load_usize(variant+8); if actual == 0 { return false; }
    usize length = sh28_shell_call(api.length,1,actual,0,0,0,0,0,0,0,0,0,0)&4294967295;
    ptr byte actual_wide = sh28_platform_pointer(actual);
    while length > 0 && (sh28_shell_view_unit(actual_wide,length-1)==92 || sh28_shell_view_unit(actual_wide,length-1)==47) { length=length-1; }
    while expected_length > 0 && (sh28_shell_view_unit(expected,expected_length-1)==92 || sh28_shell_view_unit(expected,expected_length-1)==47) { expected_length=expected_length-1; }
    return sh28_shell_call(api.compare,5,sh28_platform_word(expected),expected_length,
        actual,length,1,0,0,0,0,0,0) == 2;
}
unsafe bool sh28_shell_view_selected(ref Sh28ShellViewApi api,usize view,
    ptr byte expected,usize length) {
    usize clear=api.clear;
    ptr byte items = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,items);
    if !sh28_shell_view_invoke(view,"SelectedItems",1,null,0,items) { return false; }
    usize collection = sh28_shell_view_dispatch(items); if collection == 0 { return false; }
    ptr byte count = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,count);
    if !sh28_shell_view_invoke(collection,"Count",2,null,0,count) { return false; }
    if (memory.load_usize(count)&65535) != 3 || (memory.load_usize(count+8)&4294967295) != 1 { return false; }
    ptr byte index = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,index);
    memory.store_usize(index,3); // VT_I4, index zero.
    ptr byte item = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,item);
    if !sh28_shell_view_invoke(collection,"Item",1,index,1,item) { return false; }
    usize selected = sh28_shell_view_dispatch(item); if selected == 0 { return false; }
    ptr byte path = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,path);
    return sh28_shell_view_invoke(selected,"Path",2,null,0,path) &&
        sh28_shell_view_same(api,expected,length,path);
}
unsafe bool sh28_shell_view_window(ref Sh28ShellViewApi api,usize window,
    ptr byte expected,usize length,usize parent_length) {
    usize clear=api.clear;
    ptr byte executable=sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,executable);
    if !sh28_shell_view_invoke(window,"FullName",2,null,0,executable) ||
        (memory.load_usize(executable)&65535)!=8 { return false; }
    usize image=memory.load_usize(executable+8); if image==0 { return false; }
    usize image_length=sh28_shell_call(api.length,1,image,0,0,0,0,0,0,0,0,0,0)&4294967295;
    if image_length<12 { return false; }
    ptr byte image_wide=sh28_platform_pointer(image);
    if image_length>12 && sh28_shell_view_unit(image_wide,image_length-13)!=92 && sh28_shell_view_unit(image_wide,image_length-13)!=47 { return false; }
    ptr byte explorer_name=sh28_platform_utf16("explorer.exe"); scope memory.free(explorer_name);
    if sh28_shell_call(api.compare,5,sh28_platform_word(image_wide+(image_length-12)*2),12,
        sh28_platform_word(explorer_name),12,1,0,0,0,0,0,0)!=2 { return false; }
    ptr byte visible=sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,visible);
    if !sh28_shell_view_invoke(window,"Visible",2,null,0,visible) ||
        (memory.load_usize(visible)&65535)!=11 || (memory.load_usize(visible+8)&65535)==0 { return false; }
    ptr byte busy=sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,busy);
    if !sh28_shell_view_invoke(window,"Busy",2,null,0,busy) ||
        (memory.load_usize(busy)&65535)!=11 || (memory.load_usize(busy+8)&65535)!=0 { return false; }
    ptr byte ready=sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,ready);
    if !sh28_shell_view_invoke(window,"ReadyState",2,null,0,ready) ||
        (memory.load_usize(ready)&65535)!=3 || (memory.load_usize(ready+8)&4294967295)!=4 { return false; }
    ptr byte document = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,document);
    if !sh28_shell_view_invoke(window,"Document",2,null,0,document) { return false; }
    usize view = sh28_shell_view_dispatch(document); if view == 0 { return false; }
    ptr byte folder = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,folder);
    if !sh28_shell_view_invoke(view,"Folder",2,null,0,folder) { return false; }
    usize directory = sh28_shell_view_dispatch(folder); if directory == 0 { return false; }
    ptr byte self = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,self);
    if !sh28_shell_view_invoke(directory,"Self",2,null,0,self) { return false; }
    usize parent = sh28_shell_view_dispatch(self); if parent == 0 { return false; }
    ptr byte path = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,path);
    if !sh28_shell_view_invoke(parent,"Path",2,null,0,path) ||
        !sh28_shell_view_same(api,expected,parent_length,path) { return false; }
    if sh28_shell_view_selected(api,view,expected,length) { return true; }
    ptr byte name = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,name);
    usize bstr = sh28_shell_call(api.string,2,
        sh28_platform_word(expected+(parent_length+1)*2),length-parent_length-1,0,0,0,0,0,0,0,0,0);
    memory.store_usize(name,8); memory.store_usize(name+8,bstr);
    if bstr == 0 { return false; }
    ptr byte target = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,target);
    if !sh28_shell_view_invoke(directory,"ParseName",1,name,1,target) ||
        sh28_shell_view_dispatch(target) == 0 { return false; }
    ptr byte arguments = memory.alloc(48); scope memory.free(arguments);
    // Automation arguments are reversed. The FolderItem pointer is borrowed
    // from target; do not VariantClear this copied argument array.
    memory.store_usize(arguments,3); memory.store_usize(arguments+8,29); memory.store_usize(arguments+16,0);
    memory.store_usize(arguments+24,memory.load_usize(target));
    memory.store_usize(arguments+32,memory.load_usize(target+8));
    memory.store_usize(arguments+40,memory.load_usize(target+16));
    ptr byte result = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,result);
    if !sh28_shell_view_invoke(view,"SelectItem",1,arguments,2,result) { return false; }
    // Verify on a later GUI tick. This pass requested selection; it must not
    // count as a stable observation of an already selected, ready view.
    return false;
}
unsafe bool sh28_shell_view_select(text full_path) {
    if !sh28_shell_absolute(full_path) { return false; }
    usize ole; status opened_ole = sh28_platform_library_open("ole32.dll",out ole);
    if !opened_ole.ok { return false; } scope sh28_platform_library_close(ole);
    usize initialized = sh28_shell_com_begin(ole); if initialized == 0 { return false; }
    bool owns_com=initialized==1; scope sh28_shell_com_end(ole,owns_com);
    usize automation; status opened_automation = sh28_platform_library_open("oleaut32.dll",out automation);
    if !opened_automation.ok { return false; } scope sh28_platform_library_close(automation);
    usize kernel; status opened_kernel = sh28_platform_library_open("kernel32.dll",out kernel);
    if !opened_kernel.ok { return false; } scope sh28_platform_library_close(kernel);
    Sh28ShellViewApi api = Sh28ShellViewApi{
        clear=sh28_shell_symbol(automation,"VariantClear"),length=sh28_shell_symbol(automation,"SysStringLen"),
        string=sh28_shell_symbol(automation,"SysAllocStringLen"),compare=sh28_shell_symbol(kernel,"CompareStringOrdinal")};
    usize clear=api.clear;
    usize create = sh28_shell_symbol(ole,"CoCreateInstance");
    if api.clear==0 || api.length==0 || api.string==0 || api.compare==0 || create==0 { return false; }
    ptr byte wide = sh28_platform_utf16(full_path); if wide==null { return false; } scope memory.free(wide);
    ptr byte expanded = null;
    bool short_name=false; usize octet=0;
    while octet<text.byte_length(full_path) { if text.byte_at_unchecked(full_path,octet)==126 { short_name=true; } octet=octet+1; }
    if short_name {
        usize expand=sh28_shell_symbol(kernel,"GetLongPathNameW");
        if expand!=0 {
            expanded=memory.alloc(65536);
            usize expanded_length=sh28_shell_call(expand,3,sh28_platform_word(wide),sh28_platform_word(expanded),32768,0,0,0,0,0,0,0,0)&4294967295;
            if expanded_length==0 || expanded_length>=32768 { memory.free(expanded); expanded=null; }
        }
    }
    scope memory.free(expanded);
    ptr byte expected=wide; if expanded!=null { expected=expanded; }
    usize length=0; while length<32768 && sh28_shell_view_unit(expected,length)!=0 { length=length+1; }
    usize parent_length=length; while parent_length>0 {
        parent_length=parent_length-1;
        if sh28_shell_view_unit(expected,parent_length)==92 || sh28_shell_view_unit(expected,parent_length)==47 { break; }
    }
    if parent_length==0 || parent_length+1>=length { return false; }
    ptr byte clsid = memory.alloc(16); scope memory.free(clsid);
    ptr byte iid = memory.alloc(16); scope memory.free(iid);
    memory.store_usize(clsid,1283176769120146976); memory.store_usize(clsid+8,92716621143716);
    memory.store_usize(iid,132096); memory.store_usize(iid+8,5044031582654955712);
    ptr byte shell = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,shell);
    memory.store_usize(shell,9);
    usize made = sh28_shell_call(create,5,sh28_platform_word(clsid),0,5,
        sh28_platform_word(iid),sh28_platform_word(shell+8),0,0,0,0,0,0)&4294967295;
    if made>=2147483648 { return false; }
    usize application = sh28_shell_view_dispatch(shell); if application==0 { return false; }
    ptr byte windows = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,windows);
    if !sh28_shell_view_invoke(application,"Windows",1,null,0,windows) { return false; }
    usize collection = sh28_shell_view_dispatch(windows); if collection==0 { return false; }
    ptr byte count = sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,count);
    if !sh28_shell_view_invoke(collection,"Count",2,null,0,count) ||
        (memory.load_usize(count)&65535)!=3 { return false; }
    usize total=memory.load_usize(count+8)&4294967295; if total>1024 { return false; }
    usize index=0;
    while index<total {
        ptr byte argument=sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,argument);
        memory.store_usize(argument,3); memory.store_usize(argument+8,index);
        ptr byte window=sh28_shell_view_variant(); scope sh28_shell_view_drop(clear,window);
        if sh28_shell_view_invoke(collection,"Item",1,argument,1,window) {
            usize browser=sh28_shell_view_dispatch(window);
            if browser!=0 && sh28_shell_view_window(api,browser,expected,length,parent_length) { return true; }
        }
        index=index+1;
    }
    return false;
}
