import system.memory;
import system.io;
unsafe i32 main(){ptr byte p=memory.alloc(8);scope memory.free(p);memory.store_usize(p,42);io.print(memory.load_usize(p));io.println("");return 0;}
