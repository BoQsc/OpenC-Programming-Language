import system.memory;
import system.text;

// Integration: sh28_platform.p supplies secure library_open/symbol/close and
// sh28_platform_call(address, packed_usize_arguments, count). No new module
// imports, runtime DLL, callback thunk or resource extraction are required.
struct Sh28Host { ptr byte api; ptr byte libraries; ptr byte args; ptr byte scratch; usize pipe_serial; }
unsafe usize sh28_address(ptr byte value) { return memory.load_usize(reinterpret(ptr byte, &value)); }
unsafe ptr byte sh28_pointer(usize value) { ptr byte result = null; memory.store_usize(reinterpret(ptr byte, &result), value); return result; }
unsafe void sh28_u32(ptr byte value, usize offset, usize n) {
    usize i = 0; while i < 4 { *(value + offset + i) = cast(byte, n % 256); n = n / 256; i = i + 1; }
}
unsafe usize sh28_read32(ptr byte value, usize offset) {
    usize n = 0; usize i = 4; while i > 0 { i = i - 1; n = n * 256 + cast(usize, *(value + offset + i)); } return n;
}
unsafe usize sh28_read16(ptr byte value, usize offset) { return cast(usize, *(value + offset)) + cast(usize, *(value + offset + 1)) * 256; }
unsafe void sh28_u16(ref Sh28Bytes output, usize cp) { sh28_octet(output, cast(u8, cp % 256)); sh28_octet(output, cast(u8, cp / 256)); }
unsafe Sh28Bytes sh28_wide(text value) {
    ptr byte validated = sh28_platform_utf16(value);
    if validated == null { Sh28Bytes invalid = sh28_bytes(2); invalid.ok = false; return invalid; }
    usize units = 0; while sh28_read16(validated, units * 2) != 0 { units = units + 1; }
    Sh28Bytes encoded = Sh28Bytes{data = validated, length = units * 2 + 2, capacity = units * 2 + 2, ok = true};
    return encoded;
}
// UTF-8 conversion for terminal and native edit control text lives in the
// platform validator above; keep decoding of native UTF-16 in one place.
unsafe void sh28_from_wide(ref Sh28Bytes output, ptr byte input, usize units) {
    sh28_clear(output); usize i = 0; while i < units {
        usize cp = sh28_read16(input, i * 2); i = i + 1; if cp == 0 { break; }
        if cp >= 55296 && cp <= 56319 && i < units {
            usize low = sh28_read16(input, i * 2);
            if low >= 56320 && low <= 57343 { cp = 65536 + (cp - 55296) * 1024 + low - 56320; i = i + 1; }
            else { cp = 65533; }
        } else if cp >= 55296 && cp <= 57343 { cp = 65533; }
        sh28_utf8(output, cp);
    }
}
unsafe void sh28_host_bind(ref Sh28Host host, usize id, text dll, text name) {
    usize slot = 0;
    if dll == "user32.dll" { slot = 1; } if dll == "gdi32.dll" { slot = 2; }
    if dll == "comdlg32.dll" { slot = 3; } if dll == "msftedit.dll" { slot = 4; }
    if dll == "comctl32.dll" { slot = 5; }
    if dll == "msimg32.dll" { slot = 6; }
    if dll == "shell32.dll" { slot = 7; }if dll == "ole32.dll" { slot = 8; }
    if dll == "dwmapi.dll" {slot=9;}
    if dll == "msvcrt.dll" {slot=10;}
    usize library = memory.load_usize(host.libraries + slot * 8); usize address;
    if library == 0 {
        usize opened; status loaded = sh28_platform_library_open(dll, out opened); if !loaded.ok { return; }
        library = opened; memory.store_usize(host.libraries + slot * 8, library);
    }
    status resolved = sh28_platform_symbol(library, name, out address);
    if resolved.ok { memory.store_usize(host.api + id * 8, address); }
}
unsafe Sh28Host sh28_host() {
    Sh28Host h = Sh28Host{api = memory.alloc(2048), libraries = memory.alloc(768), args = memory.alloc(128), scratch = memory.alloc(4096), pipe_serial = 0};
    sh28_workbench_zero(h.api, 2048); sh28_workbench_zero(h.libraries, 768); sh28_workbench_zero(h.scratch, 4096);
    // Stable API indices shared by both hosts and the process controller.
    sh28_host_bind(h, 0, "kernel32.dll", "CloseHandle");
    sh28_host_bind(h, 1, "kernel32.dll", "GetStdHandle");
    sh28_host_bind(h, 2, "kernel32.dll", "GetConsoleMode");
    sh28_host_bind(h, 3, "kernel32.dll", "SetConsoleMode");
    sh28_host_bind(h, 4, "kernel32.dll", "ReadFile");
    sh28_host_bind(h, 5, "kernel32.dll", "WriteFile");
    sh28_host_bind(h, 6, "kernel32.dll", "PeekNamedPipe");
    sh28_host_bind(h, 7, "kernel32.dll", "GetConsoleScreenBufferInfo");
    sh28_host_bind(h, 8, "kernel32.dll", "GetNumberOfConsoleInputEvents");
    sh28_host_bind(h, 9, "kernel32.dll", "Sleep");
    sh28_host_bind(h, 10, "kernel32.dll", "CreateNamedPipeW");
    sh28_host_bind(h, 11, "kernel32.dll", "CreateFileW");
    sh28_host_bind(h, 12, "kernel32.dll", "ConnectNamedPipe");
    sh28_host_bind(h, 13, "kernel32.dll", "CreateProcessW");
    sh28_host_bind(h, 14, "kernel32.dll", "InitializeProcThreadAttributeList");
    sh28_host_bind(h, 15, "kernel32.dll", "UpdateProcThreadAttribute");
    sh28_host_bind(h, 16, "kernel32.dll", "DeleteProcThreadAttributeList");
    sh28_host_bind(h, 17, "kernel32.dll", "CreatePseudoConsole");
    sh28_host_bind(h, 18, "kernel32.dll", "ResizePseudoConsole");
    sh28_host_bind(h, 19, "kernel32.dll", "ClosePseudoConsole");
    sh28_host_bind(h, 20, "kernel32.dll", "CreateJobObjectW");
    sh28_host_bind(h, 21, "kernel32.dll", "SetInformationJobObject");
    sh28_host_bind(h, 22, "kernel32.dll", "AssignProcessToJobObject");
    sh28_host_bind(h, 23, "kernel32.dll", "TerminateJobObject");
    sh28_host_bind(h, 24, "kernel32.dll", "ResumeThread");
    sh28_host_bind(h, 25, "kernel32.dll", "GetExitCodeProcess");
    sh28_host_bind(h, 26, "kernel32.dll", "GetCurrentProcessId");
    sh28_host_bind(h, 27, "kernel32.dll", "GetTickCount64");
    sh28_host_bind(h, 28, "kernel32.dll", "SetConsoleCP");
    sh28_host_bind(h, 29, "kernel32.dll", "SetConsoleOutputCP");
    sh28_host_bind(h, 30, "user32.dll", "CreateWindowExW");
    sh28_host_bind(h, 31, "user32.dll", "PeekMessageW");
    sh28_host_bind(h, 32, "user32.dll", "TranslateMessage");
    sh28_host_bind(h, 33, "user32.dll", "DispatchMessageW");
    sh28_host_bind(h, 34, "user32.dll", "SendMessageW");
    sh28_host_bind(h, 35, "user32.dll", "SetWindowTextW");
    sh28_host_bind(h, 36, "user32.dll", "GetWindowTextW");
    sh28_host_bind(h, 37, "user32.dll", "GetWindowTextLengthW");
    sh28_host_bind(h, 38, "user32.dll", "MoveWindow");
    sh28_host_bind(h, 39, "user32.dll", "GetClientRect");
    sh28_host_bind(h, 40, "user32.dll", "ShowWindow");
    sh28_host_bind(h, 41, "user32.dll", "DestroyWindow");
    sh28_host_bind(h, 42, "user32.dll", "IsWindow");
    sh28_host_bind(h, 43, "user32.dll", "SetFocus");
    sh28_host_bind(h, 44, "user32.dll", "GetFocus");
    sh28_host_bind(h, 45, "user32.dll", "GetKeyState");
    sh28_host_bind(h, 46, "user32.dll", "MessageBoxW");
    sh28_host_bind(h, 47, "user32.dll", "SetProcessDpiAwarenessContext");
    sh28_host_bind(h, 48, "user32.dll", "GetDpiForWindow");
    sh28_host_bind(h, 49, "gdi32.dll", "GetStockObject");
    sh28_host_bind(h, 50, "comdlg32.dll", "GetOpenFileNameW");
    sh28_host_bind(h, 51, "comdlg32.dll", "GetSaveFileNameW");
    sh28_host_bind(h, 52, "kernel32.dll", "FindFirstFileW");
    sh28_host_bind(h, 53, "kernel32.dll", "FindNextFileW");
    sh28_host_bind(h, 54, "kernel32.dll", "FindClose");
    sh28_host_bind(h, 55, "kernel32.dll", "GetConsoleCP");
    sh28_host_bind(h, 56, "kernel32.dll", "GetConsoleOutputCP");
    sh28_host_bind(h, 57, "kernel32.dll", "TerminateProcess");
    sh28_host_bind(h, 58, "kernel32.dll", "ReadConsoleInputW");
    sh28_host_bind(h, 59, "msftedit.dll", "CreateTextServices");
    sh28_host_bind(h, 60, "gdi32.dll", "CreateFontW");
    sh28_host_bind(h, 61, "gdi32.dll", "DeleteObject");
    sh28_host_bind(h, 62, "user32.dll", "OpenClipboard");
    sh28_host_bind(h, 63, "user32.dll", "GetClipboardData");
    sh28_host_bind(h, 64, "user32.dll", "CloseClipboard");
    sh28_host_bind(h, 65, "kernel32.dll", "GlobalLock");
    sh28_host_bind(h, 66, "kernel32.dll", "GlobalUnlock");
    sh28_host_bind(h, 67, "user32.dll", "RegisterClassExW");
    sh28_host_bind(h, 68, "kernel32.dll", "GetModuleHandleW");
    sh28_host_bind(h, 69, "user32.dll", "GetWindowLongPtrW");
    sh28_host_bind(h, 70, "user32.dll", "SetWindowLongPtrW");
    sh28_host_bind(h, 71, "user32.dll", "DefWindowProcW");
    sh28_host_bind(h, 72, "user32.dll", "SetWindowPos");
    sh28_host_bind(h, 73, "user32.dll", "InvalidateRect");
    // 74..77 are reserved by sh28_driver.p for synchronous CLI operations.
    sh28_host_bind(h, 80, "kernel32.dll", "CreateThread");
    sh28_host_bind(h, 81, "kernel32.dll", "WaitForSingleObject");
    sh28_host_bind(h, 82, "kernel32.dll", "GlobalSize");
    sh28_host_bind(h, 83, "kernel32.dll", "ReadConsoleW");
    sh28_host_bind(h, 84, "kernel32.dll", "GetFileSizeEx");
    sh28_host_bind(h, 85, "kernel32.dll", "GetFileType");
    sh28_host_bind(h, 86, "kernel32.dll", "GetFullPathNameW");
    sh28_host_bind(h, 87, "kernel32.dll", "GetFileAttributesW");
    sh28_host_bind(h, 88, "kernel32.dll", "GetFileInformationByHandle");
    sh28_host_bind(h, 90, "user32.dll", "MsgWaitForMultipleObjectsEx");
    sh28_host_bind(h, 203, "kernel32.dll", "WideCharToMultiByte");
    sh28_host_bind(h, 204, "kernel32.dll", "MultiByteToWideChar");
    return h;
}
unsafe void sh28_host_free(ref Sh28Host h) {
    usize i = 0; while i < 11 { usize library = memory.load_usize(h.libraries + i * 8); if library != 0 { sh28_platform_library_close(library); } i = i + 1; }
    memory.free(h.api); memory.free(h.libraries); memory.free(h.args); memory.free(h.scratch);
}
unsafe void sh28_host_free_owner(ptr byte owner) {
    ref Sh28Host host = *(reinterpret(ptr Sh28Host, owner));
    sh28_host_free(host);
}
unsafe void sh28_close_owner(ptr byte owner, usize handle) {
    ref Sh28Host host = *(reinterpret(ptr Sh28Host, owner));
    sh28_close(host, handle);
}
unsafe usize sh28_os(ref Sh28Host h, usize id, usize a, usize b, usize c, usize d, usize e, usize f) {
    usize address = memory.load_usize(h.api + id * 8); if address == 0 { return 0; }
    memory.store_usize(h.args, a); memory.store_usize(h.args + 8, b); memory.store_usize(h.args + 16, c);
    memory.store_usize(h.args + 24, d); memory.store_usize(h.args + 32, e); memory.store_usize(h.args + 40, f);
    usize result=sh28_platform_call(address,h.args,6);if id==188 && result==0 && b!=299 {memory.store_usize(h.args,a);memory.store_usize(h.args+8,299);usize scene=sh28_platform_call(address,h.args,2);if scene!=0 {memory.store_usize(h.args,scene);memory.store_usize(h.args+8,b);result=sh28_platform_call(address,h.args,2);}}return result;
}
unsafe usize sh28_os12(ref Sh28Host h, usize id, usize a, usize b, usize c, usize d, usize e, usize f, usize g, usize j, usize k, usize l, usize m, usize n) {
    usize address = memory.load_usize(h.api + id * 8); if address == 0 { return 0; }
    memory.store_usize(h.args, a); memory.store_usize(h.args + 8, b); memory.store_usize(h.args + 16, c); memory.store_usize(h.args + 24, d);
    memory.store_usize(h.args + 32, e); memory.store_usize(h.args + 40, f); memory.store_usize(h.args + 48, g); memory.store_usize(h.args + 56, j);
    memory.store_usize(h.args + 64, k); memory.store_usize(h.args + 72, l); memory.store_usize(h.args + 80, m); memory.store_usize(h.args + 88, n);
    return sh28_platform_call(address, h.args, 12);
}
unsafe void sh28_close(ref Sh28Host h, usize handle) { if handle != 0 && handle != ~cast(usize, 0) { sh28_os(h, 0, handle, 0, 0, 0, 0, 0); } }
unsafe void sh28_host_write(ref Sh28Host h, usize handle, text value) {
    Sh28Bytes bytes = sh28_bytes(text.byte_length(value)); sh28_put(bytes, value);
    sh28_os(h, 5, handle, sh28_address(bytes.data), bytes.length, sh28_address(h.scratch), 0, 0); sh28_free(bytes);
}
unsafe bool sh28_open_bounded(ref Sh28Host h, ref Sh28Document doc, text path) {
    Sh28Bytes wide = sh28_wide(path); if !wide.ok { sh28_free(wide); return false; }
    usize handle = sh28_os12(h, 11, sh28_address(wide.data), 2147483648, 7, 0, 3, 128, 0, 0, 0, 0, 0, 0); sh28_free(wide);
    if handle == 0 || handle == ~cast(usize,0) { return false; }
    // Reject console/device/pipe handles before reading; preflight disk size,
    // then enforce the limit again while reading to cover concurrent growth.
    if sh28_os(h,85,handle,0,0,0,0,0)!=1 || sh28_os(h,84,handle,sh28_address(h.scratch),0,0,0,0)==0 {
        sh28_close(h,handle); return false;
    }
    if memory.load_usize(h.scratch)>doc.body.capacity { sh28_close(h,handle);return false; }
    Sh28Bytes source=sh28_bytes(doc.body.capacity+1); bool okay=true;
    while source.length<source.capacity {
        usize count=source.capacity-source.length;if count>65536 {count=65536;}
        sh28_workbench_zero(h.scratch,8);
        if sh28_os(h,4,handle,sh28_address(source.data+source.length),count,sh28_address(h.scratch),0,0)==0 {okay=false;break;}
        usize got=sh28_read32(h.scratch,0);if got==0 {break;}source.length=source.length+got;
    }
    sh28_close(h,handle);
    if source.length>doc.body.capacity {okay=false;}
    if okay {okay=sh28_document_load(doc,path,sh28_view(source));}
    sh28_free(source);return okay;
}
