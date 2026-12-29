import system.io;
import system.memory;unsafe i32 main(){ptr byte p=memory.alloc(1);scope memory.free(p);*p=cast(byte,40);*p+=cast(byte,2);return cast(i32,*p);}
unsafe {i32 value=main();io.print("RESULT=");io.print(value);}

