import system.io;
struct P{i32 x;}i32 read(P[] a){return a[0].x;}i32 main(){P[1] a={P{x=3}};return read(a);}
i32 value=main();io.print("RESULT=");io.print(value);

