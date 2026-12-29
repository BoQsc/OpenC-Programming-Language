import system.io;
void note(i32 x){io.print(x);}i32 zero(){return 0;}i32 fail(i32 depth){scope note(depth);if depth>0{return fail(depth-1);}i32 x=9;return x/zero();}i32 main(){return fail(3);}

unsafe {i32 result=main();}

