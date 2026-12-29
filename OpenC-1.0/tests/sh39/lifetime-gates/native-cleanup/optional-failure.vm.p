import system.io;
void note(text s){io.print(s);}i32 main(){scope note("optional;");optional i32 n=none;return n.value;}

unsafe {i32 result=main();}

