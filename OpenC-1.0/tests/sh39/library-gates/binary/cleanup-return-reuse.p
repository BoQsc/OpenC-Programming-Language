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
while index < 128 { i32 code = binary_cleanup_once(process.argument(0)); if code != 0 { return code; } index = index + 1; }
io.println("cleanup-ok");
return 0;
}
