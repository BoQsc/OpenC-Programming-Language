import system.io;
void note(text s){io.print(s);}i32 zero(){return 0;}i32 fail(){i32 x=9;x/=zero();return x;}i32 main(){scope note("outer;");return fail();}

unsafe {i32 result=main();}

