import system.memory;

// Bootstrap body; the SH28 platform backend must root/address the named
// sh28_terminal_control_proc exactly as it does sh28_gui_window_proc.
unsafe usize sh28_terminal_callback_address() { return 0; }

// One private control thread per active pseudoconsole. It never uses the UI's
// shared argument scratch. Aligned Win64 machine-word state accesses are
// single loads/stores; only this thread calls Resize/ClosePseudoConsole.
// Context: pty, wake, latest COORD, close requested, Resize, Close, Sleep.
unsafe usize sh28_terminal_control_proc(usize address) {
    ptr byte data = sh28_pointer(address); ptr byte args = memory.alloc(48);
    usize resize = memory.load_usize(data + 32); usize close = memory.load_usize(data + 40); usize sleep = memory.load_usize(data + 48);
    usize applied = 0;
    while true {
        if memory.load_usize(data + 24) != 0 {
            memory.store_usize(args, memory.load_usize(data)); sh28_platform_call(close, args, 1);
            memory.free(args); return 0;
        }
        usize size = memory.load_usize(data + 16);
        if size != 0 && size != applied {
            memory.store_usize(args, memory.load_usize(data)); memory.store_usize(args + 8, size); sh28_platform_call(resize, args, 2);
            applied = size;
        }
        memory.store_usize(args, 2); sh28_platform_call(sleep, args, 1);
    }
    return 0;
}
unsafe bool sh28_terminal_control_start(ref Sh28Host h, ref Sh28Child child) {
    usize callback = sh28_terminal_callback_address(); if callback == 0 { return false; }
    child.control_data = memory.alloc(56); sh28_workbench_zero(child.control_data, 56);
    memory.store_usize(child.control_data, child.pty);
    memory.store_usize(child.control_data + 32, memory.load_usize(h.api + 18 * 8));
    memory.store_usize(child.control_data + 40, memory.load_usize(h.api + 19 * 8));
    memory.store_usize(child.control_data + 48, memory.load_usize(h.api + 9 * 8));
    child.control_thread = sh28_os(h, 80, 0, 0, callback, sh28_address(child.control_data), 0, 0);
    if child.control_thread == 0 { memory.free(child.control_data); child.control_data = null; return false; }
    return true;
}
unsafe void sh28_terminal_control_reap(ref Sh28Host h, ref Sh28Child child) {
    if child.control_thread == 0 { return; }
    if sh28_os(h, 81, child.control_thread, 0, 0, 0, 0, 0) == 0 {
        sh28_close(h, child.control_thread); child.control_thread = 0;
        memory.free(child.control_data); child.control_data = null;
    }
}
