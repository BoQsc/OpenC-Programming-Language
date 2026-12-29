import system.io;
void show(ref const bool x){io.print(x);}i32 zero(){return 0;}i32 main(){bool x=true;scope show(x);return 0;}

unsafe {i32 result=main();}

