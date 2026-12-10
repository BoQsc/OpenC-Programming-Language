import system.io;
import system.memory;
import system.process;

i32 main() {
    bool upper = false;
    if process.argument_count() > 1 { io.error("usage: text-filter [--upper]\n"); return 2; }
    if process.argument_count() == 1 {
        if process.argument(0) != "--upper" { io.error("usage: text-filter [--upper]\n"); return 2; }
        upper = true;
    }
    Bytes buffer;
    status allocated = memory.allocate(65536, out buffer);
    if !allocated.ok { io.error("Could not allocate input buffer\n"); return 3; }
    scope memory.bytes_destroy(buffer);
    while true {
        usize received;
        status read = io.read_chunk(buffer, out received);
        if !read.ok { io.error("Could not read redirected input\n"); return 3; }
        if received == 0 { break; }
        if upper {
            usize index = 0;
            while index < received {
                u8 character; status found = memory.byte_at(buffer, index, out character);
                if !found.ok { return 4; }
                if character >= 97 && character <= 122 {
                    status changed = memory.set_byte(buffer, index, character - 32);
                    if !changed.ok { return 4; }
                }
                index = index + 1;
            }
        }
        status written = io.write_chunk(buffer, received, false);
        if !written.ok { io.error("Could not write redirected output\n"); return 3; }
    }
    return 0;
}
