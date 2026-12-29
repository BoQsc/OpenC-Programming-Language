import system.io;
i32 step(ref u8 y){u32 x=40;x+=y;return cast(i32,x);}i32 main(){u8 y=2;return step(y);}
i32 value=main();io.print("RESULT=");io.print(value);

