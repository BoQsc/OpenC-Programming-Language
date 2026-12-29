import system.io;
void note(text s){io.print(s);}i32 zero(){return 0;}i32 main(){if zero()!=0{scope note("inactive;");}scope note("active;");i32 x=9;return x/zero();}

unsafe {i32 result=main();}

