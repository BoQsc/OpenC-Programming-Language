import system.io;
void note(text s){io.print(s);}usize index(){return 3;}i32 main(){scope note("bounds;");i32[1] a={1};return a[index()];}

unsafe {i32 result=main();}

