import system.io;
struct Pair { i32 x; i32 y; }
void set(ref Pair p){p.x=9;}
i32 main(){ Pair p=Pair{x=2,y=3}; ref Pair q=p; set(q); io.print(p.x); io.print(":"); io.print(q.x); io.println(""); return p.x; }
