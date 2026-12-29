import system.io;
struct P{i32 x;}i32 read(i32 a,i32 b,i32 c,i32 d,P[] e){return e[0].x;}i32 main(){P[1] a={P{x=3}};return read(0,0,0,0,a);}
i32 value=main();io.print("RESULT=");io.print(value);

