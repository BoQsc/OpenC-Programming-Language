import system.io;
void show(ref const i32 x){io.print(x);}i32 zero(){return 0;}i32 main(){i32 x=42;scope show(x);return 0;}

unsafe {i32 result=main();}

