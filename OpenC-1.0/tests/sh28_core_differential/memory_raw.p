import system.memory;
import system.io;
unsafe i32 main() { ptr byte p=memory.alloc(8); scope memory.free(p); *p=cast(byte,65); io.print(cast(u8,*p)); io.println(""); return 0; }
