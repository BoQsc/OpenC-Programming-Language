import system.io;
i32 zero(){return 0;}unsafe void observe(ptr i32 p){io.print(*p);}unsafe i32 fail(){i32 x=9;ptr i32 p=&x;scope observe(p);x/=zero();return x;}unsafe i32 main(){i32 x=7;ptr i32 p=&x;scope observe(p);return fail();}

unsafe {i32 result=main();}

