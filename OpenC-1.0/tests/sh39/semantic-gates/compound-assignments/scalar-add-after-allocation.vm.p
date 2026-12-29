import system.io;
import system.memory;unsafe i32 main(){ptr byte p=memory.alloc(1);scope memory.free(p);i32 x=1;x+=2;return x;}
unsafe {i32 value=main();io.print("RESULT=");io.print(value);}

