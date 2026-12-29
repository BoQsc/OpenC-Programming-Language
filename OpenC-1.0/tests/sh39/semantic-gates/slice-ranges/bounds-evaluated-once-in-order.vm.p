import system.io;
import system.io;usize lo(){io.print("lo;");return 1;}usize hi(){io.print("hi;");return 3;}i32 main(){i32[4] a={1,2,3,4};i32[] s=a[lo()..hi()];return s[0]+s[1];}
i32 value=main();io.print("RESULT=");io.print(value);

