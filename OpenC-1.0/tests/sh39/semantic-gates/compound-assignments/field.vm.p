import system.io;
struct S{i32 x;i32 neighbor;}i32 main(){S s=S{x=1,neighbor=40};s.x+=2;return s.x+s.neighbor;}
i32 value=main();io.print("RESULT=");io.print(value);

