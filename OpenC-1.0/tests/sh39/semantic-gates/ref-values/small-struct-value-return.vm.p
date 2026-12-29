import system.io;
struct P{i32 x;i32 y;}P copy(ref const P p){return p;}i32 main(){P p=P{x=20,y=30};P q=copy(p);p.x=1;return q.x+q.y;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

