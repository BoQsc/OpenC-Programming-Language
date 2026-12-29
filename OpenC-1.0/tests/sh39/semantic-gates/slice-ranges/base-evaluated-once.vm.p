import system.io;
import system.io;i32[] view(i32[] a){io.print("base;");return a;}i32 main(){i32[3] a={1,2,3};i32[] s=view(a)[1..];return s[0]+cast(i32,s.length);}
i32 value=main();io.print("RESULT=");io.print(value);

