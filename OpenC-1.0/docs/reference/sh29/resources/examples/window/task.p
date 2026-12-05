import system.io;
import system.memory;
import system.process;
import windows.foundation;

// Windows x64 scalar FFI in script mode. HWND/HMENU/HINSTANCE are pointer-sized;
// BOOL is a 32-bit integer. UTF-16 storage stays alive during every Win32 call.
external(c, "CreateWindowExW") unsafe usize create_window(
    u32 extended, ptr const byte class_name, ptr const byte title, u32 style,
    i32 x, i32 y, i32 width, i32 height,
    usize parent, usize menu, usize instance, ptr byte parameter);
external(c, "DestroyWindow") unsafe i32 destroy_window(usize window);
external(c, "IsWindow") unsafe i32 is_window(usize window);
external(c, "SetWindowTextW") unsafe i32 set_title(usize window, ptr const byte title);
external(c, "GetWindowTextLengthW") unsafe i32 title_length(usize window);
external(c, "ShowWindow") unsafe i32 show_window(usize window, i32 command);
external(c, "GetMessageW") unsafe i32 get_message(ptr byte message, usize window, u32 first, u32 last);
external(c, "TranslateMessage") unsafe i32 translate_message(ptr const byte message);
external(c, "DispatchMessageW") unsafe isize dispatch_message(ptr const byte message);

void close_window(usize handle) {
    unsafe { if is_window(handle) != 0 { destroy_window(handle); } }
}

i32 demonstrate_window(bool visible) {
    foundation.Utf16 class_name;
    status encoded_class = foundation.encode_utf16("STATIC", out class_name);
    if !encoded_class.ok { return 1; }
    scope foundation.utf16_destroy(class_name);
    foundation.Utf16 title;
    status encoded_title = foundation.encode_utf16("OpenC 世界🙂", out title);
    if !encoded_title.ok { return 2; }
    scope foundation.utf16_destroy(title);
    foundation.Utf16 updated;
    status encoded_updated = foundation.encode_utf16("Ready 世界🙂", out updated);
    if !encoded_updated.ok { return 3; }
    scope foundation.utf16_destroy(updated);
    // 64 aligned bytes cover the Windows x64 MSG record (48 bytes).
    memory.Bytes message;
    status allocated = memory.allocate(64, out message);
    if !allocated.ok { return 4; }
    scope memory.bytes_destroy(message);
    memory.clear(message);
    unsafe {
        // Create without WS_VISIBLE; show only for the interactive mode below.
        usize handle = create_window(0, class_name.data, title.data, 13565952,
            120, 120, 360, 120, 0, 0, 0, null);
        if handle == 0 { return 5; }
        scope close_window(handle);
        if is_window(handle) == 0 { return 6; }
        if set_title(handle, updated.data) == 0 { return 7; }
        if title_length(handle) != 10 { return 8; }
        if visible {
            show_window(handle, 4); // SW_SHOWNOACTIVATE; no focus/cursor changes.
            // Keep servicing the window until its Close button destroys it.
            while is_window(handle) != 0 {
                // Wait for input instead of spending evaluator steps polling.
                i32 received = get_message(message.data, 0, 0, 0);
                if received < 0 { return 11; }
                if received == 0 { break; } // WM_QUIT
                translate_message(message.data);
                dispatch_message(message.data);
            }
        }
        if is_window(handle) != 0 {
            if destroy_window(handle) == 0 { return 9; }
        }
        if is_window(handle) != 0 { return 10; }
    }
    return 0;
}

// Run/F5 opens a visible window. Only an explicit --hidden suppresses it.
bool visible = true;
if process.argument_count() == 1 && process.argument(0) == "--hidden" { visible = false; }
i32 result = demonstrate_window(visible);
io.print("window_result=");
io.print(result);
io.println("");
