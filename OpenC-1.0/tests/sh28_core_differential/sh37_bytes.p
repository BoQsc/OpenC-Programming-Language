import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
Bytes buffer; status allocated = memory.allocate(2, out buffer); if !allocated.ok { return 1; } scope memory.bytes_destroy(buffer);
status stored = memory.set_byte(buffer, 1, 65); if !stored.ok { return 2; }
u8 value; status read = memory.byte_at(buffer, 1, out value); if !read.ok { return 3; } io.print(value); io.println("");
status rejected = memory.set_byte(buffer, 2, 66); io.print(rejected.code); io.println("");
u8 unavailable; status missing = memory.byte_at(buffer, 2, out unavailable); io.print(missing.code); io.println("");
return 0;
}
