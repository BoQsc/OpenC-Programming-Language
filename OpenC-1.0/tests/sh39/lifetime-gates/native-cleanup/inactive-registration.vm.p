import system.io;
void note(text s){io.print(s);}i32 zero(){return 0;}i32 main(){scope note("active;");i32 x=9;x/=zero();scope note("later;");return x;}

unsafe {i32 result=main();}

