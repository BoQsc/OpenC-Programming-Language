import system.binary;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
i32 main() { io.print("child:"); io.println(process.argument(0)); io.error("child-error\n"); return 7; }
