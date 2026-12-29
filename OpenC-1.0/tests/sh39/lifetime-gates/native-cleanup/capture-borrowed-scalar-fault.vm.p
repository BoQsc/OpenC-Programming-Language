import system.io;
i32 zero(){return 0;}void show(i32 x){io.print(x);}i32 read(ref i32 x){scope show(x);x=99;i32 n=9;return n/zero();}i32 main(){i32 x=42;return read(x);}

unsafe {i32 result=main();}

