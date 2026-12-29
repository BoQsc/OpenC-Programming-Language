import system.io;
void note(text s){io.print(s);}i32 number(){return -2147483647-1;}i32 main(){scope note("unary;");return -number();}

unsafe {i32 result=main();}

