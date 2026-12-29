import system.io;
unsafe void observe(ptr i32 p){io.print(*p);} unsafe i32 main(){unsafe {i32 value=-2147483647-1; ptr i32 p=&value; scope observe(p); value=value/(-1); io.print("BAD");}return 0;}

unsafe {i32 result=main();}

