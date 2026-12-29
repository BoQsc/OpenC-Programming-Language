import system.io;
import system.io;i32 rhs(){io.print("rhs;");return 2;}unsafe i32 main(){ptr i32 p=null;*p+=rhs();return 0;}
unsafe {i32 value=main();io.print("RESULT=");io.print(value);}

