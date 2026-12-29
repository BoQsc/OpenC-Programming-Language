import system.io;
void show(i32 a,f64 b,i32 c,f32 d,f64 e){io.print(a);if b==2.5 && d==cast(f32,3.5) && e==4.5{io.print(c);}}i32 main(){f32 d=cast(f32,3.5);scope show(4,2.5,2,d,4.5);return 0;}

unsafe {i32 result=main();}

