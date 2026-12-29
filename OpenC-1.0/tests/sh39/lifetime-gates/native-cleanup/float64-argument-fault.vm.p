import system.io;
void show(f64 x){if x==3.25{io.print("float;");}else{io.print("BAD;");}}i32 zero(){return 0;}i32 main(){scope show(3.25);i32 n=9;return n/zero();}

unsafe {i32 result=main();}

