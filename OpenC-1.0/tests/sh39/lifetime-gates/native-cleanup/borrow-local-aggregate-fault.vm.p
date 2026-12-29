import system.io;
struct P{i32 x;i32 y;}void show(ref const P p){io.print(p.x);io.print(p.y);}i32 zero(){return 0;}i32 main(){P p=P{x=4,y=2};scope show(p);i32 n=9;return n/zero();}

unsafe {i32 result=main();}

