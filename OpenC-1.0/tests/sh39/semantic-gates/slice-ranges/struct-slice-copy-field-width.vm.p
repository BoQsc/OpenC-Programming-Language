import system.io;
struct P{i32 x;i32 y;}i32 main(){P[1] a={P{x=3,y=99}};P[] s=a;return s[0].x+s[0].y;}
i32 value=main();io.print("RESULT=");io.print(value);

