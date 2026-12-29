import system.io;
struct P{i32 x;i32 y;}i32 value(P p){p.x=9;return p.y;}i32 read(ref P p){return value(p);}i32 main(){P p=P{x=3,y=49};i32 n=read(p);if p.x!=3{return 1;}return n;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

