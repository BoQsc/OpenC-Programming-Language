import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
Bytes buffer; status allocated = memory.allocate(16, out buffer); if !allocated.ok { return 1; } scope memory.bytes_destroy(buffer);
usize count; status read = io.read_chunk(buffer, out count); if !read.ok { return 2; }
status written = io.write_chunk(buffer, count, false); if !written.ok { return 3; }
return 0;
}
