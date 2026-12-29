import system.io;
struct P{i32 x;i32 y;}void show(P p){io.print(p.x);io.print(p.y);}i32 zero(){return 0;}i32 read(ref P p){scope show(p);i32 n=9;return n/zero();}i32 main(){P p=P{x=4,y=2};return read(p);}

unsafe {i32 result=main();}

