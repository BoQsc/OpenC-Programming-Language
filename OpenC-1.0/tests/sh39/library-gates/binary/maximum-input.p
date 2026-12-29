import system.binary;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
i32 main() { Image image; status loaded = binary.load(process.argument(0), out image); if !loaded.ok { return 1; } scope binary.close(image); Header header = binary.header(image); if header.format != 2 || header.sections != 1 { return 2; } io.println("maximum-input-ok"); return 0; }
