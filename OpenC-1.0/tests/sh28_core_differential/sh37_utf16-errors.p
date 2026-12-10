import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
Bytes bytes; status allocated = memory.allocate(2, out bytes); if !allocated.ok { return 1; } scope memory.bytes_destroy(bytes);
status first = memory.set_byte(bytes, 0, 0); status second = memory.set_byte(bytes, 1, 216); if !first.ok || !second.ok { return 2; }
text malformed; status rejected = text.decode_utf16(bytes, false, out malformed); io.print(rejected.code); io.println("");
bytes.length = 1; text odd; status odd_length = text.decode_utf16(bytes, false, out odd); io.print(odd_length.code); io.println("");
return 0;
}
