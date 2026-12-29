import system.io;
void show(ref const i32 x){i32 n=x;io.print(n);}i32 zero(){return 0;}i32 main(){i32 x=42;ref i32 q=x;scope show(q);i32 n=9;return n/zero();}

unsafe {i32 result=main();}

