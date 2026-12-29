import system.io;
void show(ref const bool x){io.print(x);}i32 zero(){return 0;}i32 main(){bool x=true;scope show(x);i32 n=9;return n/zero();}

unsafe {i32 result=main();}

