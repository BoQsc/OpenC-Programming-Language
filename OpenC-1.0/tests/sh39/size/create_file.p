import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

external(c, "WriteFile") unsafe i32 write_chunk(ptr byte file, ptr const byte buffer, u32 count, ptr u32 written, ptr byte overlapped);

i32 main() {
    if process.argument_count() != 2 { return 64; }
    u64 remaining;
    status parsed = text.parse_u64(process.argument(1), out remaining);
    if !parsed.ok { return 2; }
    if remaining > 22020096 { return 2; }
    File output;
    status opened = file.open_write(process.argument(0), true, out output);
    if !opened.ok { return 3; }
    scope file.close(output);
    Bytes buffer;
    status allocated = memory.allocate(65536, out buffer);
    if !allocated.ok { return 4; }
    scope memory.bytes_destroy(buffer);
    memory.clear(buffer);
    while remaining != 0 {
        usize count = 65536;
        if remaining < 65536 { count = cast(usize, remaining); }
        u32 written = 0;
        unsafe {
            if write_chunk(output.handle, buffer.data, cast(u32, count), &written, null) == 0 { return 5; }
        }
        if written != count { return 6; }
        remaining = remaining - count;
    }
    return 0;
}
