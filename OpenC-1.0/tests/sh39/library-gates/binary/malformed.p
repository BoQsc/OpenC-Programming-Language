import system.binary;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
i32 binary_cleanup_once(text path) {
Image image; status loaded = binary.load(path, out image); if !loaded.ok { return 1; } scope binary.close(image);
Header header = binary.header(image); if header.sections != 1 { return 2; }
return 0;
}

i32 main() {
usize index = 0;
while index < process.argument_count() {
Image absent; status rejected = binary.load(process.argument(index), out absent);
if rejected.ok { binary.close(absent); return 1; }
io.print(rejected.code); io.println(""); index = index + 1;
}
return 0;
}
