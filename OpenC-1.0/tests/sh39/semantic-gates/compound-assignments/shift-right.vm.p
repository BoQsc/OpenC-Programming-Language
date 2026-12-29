import system.io;
i32 main(){u32 x=40;x>>=3;return cast(i32,x);}
i32 value=main();io.print("RESULT=");io.print(value);

