import system.io;
void show(f32 x){if x==cast(f32,3.25){io.print("float;");}else{io.print("BAD;");}}i32 zero(){return 0;}i32 main(){f32 x=cast(f32,3.25);scope show(x);i32 n=9;return n/zero();}

unsafe {i32 result=main();}

