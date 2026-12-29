import system.io;
i32 main(){f32 x=cast(f32,1.5);x+=cast(f32,2.5);x*=cast(f32,3.0);x/=cast(f32,2.0);if x==cast(f32,6.0){return 42;}return 1;}
i32 value=main();io.print("RESULT=");io.print(value);

