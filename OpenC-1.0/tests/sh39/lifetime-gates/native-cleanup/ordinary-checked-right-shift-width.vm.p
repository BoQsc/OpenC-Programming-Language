import system.io;
unsafe void observe(ptr i32 p){io.print(*p);} unsafe i32 main(){unsafe {i32 value=9; ptr i32 p=&value; scope observe(p); i32 shift=32;value=value>>shift; io.print("BAD");}return 0;}

unsafe {i32 result=main();}

