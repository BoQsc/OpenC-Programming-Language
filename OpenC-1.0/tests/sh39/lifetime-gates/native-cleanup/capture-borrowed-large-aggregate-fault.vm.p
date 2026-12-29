import system.io;
i32 zero(){return 0;}struct P{i64 x;i64 y;}void show(P x){io.print(x.x);io.print(x.y);}i32 read(ref P x){scope show(x);x.x=9;i32 n=9;return n/zero();}i32 main(){P x=P{x=4,y=2};return read(x);}

unsafe {i32 result=main();}

