import system.io;
i32 main(){i32[3] a={1,2,3};i32[] s=a[..0];return cast(i32,s.length);}
i32 value=main();io.print("RESULT=");io.print(value);

