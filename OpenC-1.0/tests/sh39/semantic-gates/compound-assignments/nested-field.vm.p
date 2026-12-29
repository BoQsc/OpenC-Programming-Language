import system.io;
struct S{i32 x;}struct T{S s;}i32 main(){T t=T{s=S{x=1}};t.s.x+=2;return t.s.x;}
i32 value=main();io.print("RESULT=");io.print(value);

