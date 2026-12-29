import system.io;
void note(text s){io.print(s);}i32 main(){scope note("first;");scope note("second;");return 0;}

unsafe {i32 result=main();}

