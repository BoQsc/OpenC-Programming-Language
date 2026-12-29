import system.memory;

external(c, "GetCurrentProcessId") unsafe u32 actual_process_identifier();
external(c, "GetStdHandle") unsafe usize actual_standard_handle(i32 identifier);
external(c, "WriteFile") unsafe i32 actual_write(usize handle, ptr const byte data, u32 count, ptr u32 written, ptr byte overlapped);
