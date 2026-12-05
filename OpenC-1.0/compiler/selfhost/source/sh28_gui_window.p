import system.memory;
import system.text;

// Small callback bootstrap: userdata gives access to the shared model/host.
// The system loader's reference is released before returning on every path.
// No mutable global or process-wide singleton prevents multiple windows.
unsafe usize sh28_gui_window_proc(usize window, usize message, usize wparam, usize lparam) {
    message=message&4294967295; // Win32 UINT occupies the low 32 ABI bits.
    usize library; status opened = sh28_platform_library_open("user32.dll", out library); if !opened.ok { return 0; }
    usize get; usize set; usize def;
    status got = sh28_platform_symbol(library, "GetWindowLongPtrW", out get);
    status setter = sh28_platform_symbol(library, "SetWindowLongPtrW", out set);
    status defaulted = sh28_platform_symbol(library, "DefWindowProcW", out def);
    if !got.ok || !setter.ok || !defaulted.ok { sh28_platform_library_close(library); return 0; }
    ptr byte args = memory.alloc(32); scope memory.free(args);
    usize context_window=window;usize parent_api;status parent_found=sh28_platform_symbol(library,"GetParent",out parent_api);
    if parent_found.ok {memory.store_usize(args,window);usize parent=sh28_platform_call(parent_api,args,1);if parent!=0 {context_window=parent;}}
    memory.store_usize(args, context_window); memory.store_usize(args + 8, 4294967275);
    usize address = sh28_platform_call(get, args, 2);
    if message == 129 && lparam != 0 {
        address = memory.load_usize(sh28_pointer(lparam));memory.store_usize(args,window);memory.store_usize(args+16,address);sh28_platform_call(set,args,3);
    }
    if address != 0 {
        ptr byte context = sh28_pointer(address);
        ptr Sh28Host host = reinterpret(ptr Sh28Host, sh28_pointer(memory.load_usize(context)));
        ptr Sh28Workbench workbench = reinterpret(ptr Sh28Workbench, sh28_pointer(memory.load_usize(context + 8)));
        ptr Sh28Gui gui = reinterpret(ptr Sh28Gui, sh28_pointer(memory.load_usize(context + 16)));
        if message==5 || message==16 {sh31_tooltips_event(*host,*gui,message);}
        if (*gui).design!=null {Sh31Message design_result=sh31_message(*host,*workbench,*gui,window,message,wparam,lparam);if design_result.handled {sh28_platform_library_close(library);return design_result.value;}}
        if message==74 {
            usize accepted=sh28_gui_receive(*gui,lparam);sh28_platform_library_close(library);return accepted;
        }
        if !(*gui).reference && message==78 && lparam!=0 {
            ptr byte notify=sh28_pointer(lparam);
            if memory.load_usize(notify)==(*gui).tabs && sh28_read32(notify,16)==4294966745 {
                (*gui).pending_tab=sh28_os(*host,34,(*gui).tabs,4875,0,0,0,0);
                sh28_platform_library_close(library);return 0;
            }
        }
        if !(*gui).reference && message==273 && (wparam&65535)==208 {
            (*gui).pending_close=true;sh28_platform_library_close(library);return 0;
        }
        if message == 16 {
            if (*gui).reference { (*workbench).quit = true; sh28_platform_library_close(library); return 0; }
            sh28_gui_sync_editor(*host, *workbench, *gui);
            if sh28_gui_discard(*host, *workbench, *gui) { (*workbench).quit = true; }
            sh28_platform_library_close(library); return 0;
        }
        if message == 273 && (wparam >> 16) == 0 && (wparam & 65535) >= 100 && (wparam & 65535) < 117 {
            usize action = (wparam & 65535) - 100;
            if !(*gui).reference && (action == 11 || action == 15) {
                // Leave the button notification callback before entering the
                // Shell's COM/message-pumping path. The owned GUI loop handles
                // this private posted command after the notification returns.
                usize post;
                status found_post = sh28_platform_symbol(library, "PostMessageW", out post);
                if found_post.ok {
                    memory.store_usize(args, window); memory.store_usize(args + 8, 32796);
                    memory.store_usize(args + 16, action); memory.store_usize(args + 24, 0);
                    sh28_platform_call(post, args, 4);
                }
                sh28_platform_library_close(library); return 0;
            }
            sh28_gui_action(*host, *workbench, *gui, (wparam & 65535) - 100); sh28_platform_library_close(library); return 0;
        }
        if message == 736 && lparam != 0 {
            ptr byte rect = sh28_pointer(lparam); usize x = sh28_read32(rect, 0); usize y = sh28_read32(rect, 4);
            sh28_os(*host, 38, window, x, y, sh28_read32(rect, 8) - x, sh28_read32(rect, 12) - y, 1);
            sh28_platform_library_close(library); return 0;
        }
    }
    memory.store_usize(args, window); memory.store_usize(args + 8, message); memory.store_usize(args + 16, wparam); memory.store_usize(args + 24, lparam);
    usize result = sh28_platform_call(def, args, 4); sh28_platform_library_close(library); return result;
}
unsafe usize sh28_gui_top(ref Sh28Host h, ptr byte context) {
    ptr byte window_class = memory.alloc(80); scope memory.free(window_class); sh28_workbench_zero(window_class, 80);
    Sh28Bytes name = sh28_wide("OpenC.SH28.Workbench.v1"); scope sh28_free(name);
    Sh28Bytes title = sh28_wide("OpenC Editor"); scope sh28_free(title);
    sh28_u32(window_class, 0, 80); sh28_u32(window_class, 4, 0);
    memory.store_usize(window_class + 8, sh28_gui_callback_address());
    memory.store_usize(window_class + 24, sh28_os(h, 68, 0, 0, 0, 0, 0, 0));
    memory.store_usize(window_class + 48, 0); memory.store_usize(window_class + 64, sh28_address(name.data));
    if sh28_os(h, 67, sh28_address(window_class), 0, 0, 0, 0, 0) == 0 { return 0; }
    return sh28_os12(h, 30, 0, sh28_address(name.data), sh28_address(title.data), 47120384,
        40, 40, 1100, 760, 0, 0, memory.load_usize(window_class + 24), sh28_address(context));
}
