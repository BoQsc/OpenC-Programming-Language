import system.io;
void show(ref const text x){io.print(x);}i32 zero(){return 0;}i32 main(){text x="text;";scope show(x);return 0;}

unsafe {i32 result=main();}

