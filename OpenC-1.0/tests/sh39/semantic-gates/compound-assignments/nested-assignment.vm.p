import system.io;
i32 main(){i32 x=1;i32 y=2;x+=(y*=3);return x+y;}
i32 value=main();io.print("RESULT=");io.print(value);

