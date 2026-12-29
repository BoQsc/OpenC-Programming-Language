import system.binary;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
i32 main() { Image image; status loaded = binary.load(process.argument(0), out image); if !loaded.ok { io.print(loaded.code); return 1; } scope binary.close(image); Header header = binary.header(image); if header.format != 2 || header.machine != 34404 || header.sections != @SECTIONS@ { return 2; } io.println("real-compiler-ok"); return 0; }
