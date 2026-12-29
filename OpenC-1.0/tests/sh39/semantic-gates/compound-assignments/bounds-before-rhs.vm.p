import system.io;
import system.io;usize index(){return 2;}i32 rhs(){io.print("rhs;");return 1;}i32 main(){i32[1] a={1};a[index()]+=rhs();return a[0];}
i32 value=main();io.print("RESULT=");io.print(value);

