import system.io;
void show(ref const i8 x){io.print(x);}i32 zero(){return 0;}i32 main(){i8 x=-7;scope show(x);i32 n=9;return n/zero();}

unsafe {i32 result=main();}

