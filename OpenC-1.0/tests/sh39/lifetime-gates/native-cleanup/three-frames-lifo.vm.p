import system.io;
void note(text s){io.print(s);}i32 zero(){return 0;}i32 fail(){scope note("inner;");i32 x=9;x/=zero();return x;}i32 middle(){scope note("middle;");return fail();}i32 main(){scope note("outer;");return middle();}

unsafe {i32 result=main();}

