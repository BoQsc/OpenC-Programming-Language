import system.io;
void note(text s){io.print(s);}i32 zero(){return 0;}void done(){scope note("done;");}i32 main(){scope note("outer;");done();i32 x=9;return x/zero();}

unsafe {i32 result=main();}

