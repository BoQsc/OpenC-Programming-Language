import system.io;
import system.memory;unsafe i32 main(){ptr byte base=memory.alloc(1);scope memory.free(base);ptr byte p=base;p=p+2;return 0;}
unsafe {i32 value=main();io.print("RESULT=");io.print(value);}

