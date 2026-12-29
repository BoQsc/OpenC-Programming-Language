import system.io;
i32 main(){i64 x=4294967296;x+=17;x*=2;x-=8589934592;return cast(i32,x);}
i32 value=main();io.print("RESULT=");io.print(value);

