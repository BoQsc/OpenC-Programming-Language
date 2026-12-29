import system.io;
void note(text s){io.print(s);}i32 wide(){return 128;}i32 main(){scope note("cast;");return cast(i32,cast(i8,wide()));}

unsafe {i32 result=main();}

