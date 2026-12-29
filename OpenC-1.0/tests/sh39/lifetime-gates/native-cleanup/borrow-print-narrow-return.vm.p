import system.io;
void show(ref const i8 x){io.print(x);}i32 zero(){return 0;}i32 main(){i8 x=-7;scope show(x);return 0;}

unsafe {i32 result=main();}

