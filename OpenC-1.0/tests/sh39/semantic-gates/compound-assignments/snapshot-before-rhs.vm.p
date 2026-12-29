import system.io;
import system.io;i32 rhs(ref i32 x){io.print("rhs;");x=40;return 2;}i32 main(){i32 x=1;x+=rhs(x);return x;}
i32 value=main();io.print("RESULT=");io.print(value);

