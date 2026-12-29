import system.io;
void note(text s){io.print(s);}f64 number(){return 1.5;}i32 main(){scope note("float;");return cast(i32,number());}

unsafe {i32 result=main();}

