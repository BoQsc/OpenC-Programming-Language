import system.io;
import system.io;unsafe ptr i32 target(ptr i32 p){io.print("target;");return p;}i32 rhs(){io.print("rhs;");return 2;}unsafe i32 main(){i32 x=1;ptr i32 p=&x;*target(p)+=rhs();return x;}
unsafe {i32 value=main();io.print("RESULT=");io.print(value);}

