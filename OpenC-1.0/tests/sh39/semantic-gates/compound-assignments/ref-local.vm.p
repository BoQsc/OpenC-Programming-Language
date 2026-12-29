import system.io;
i32 main(){i32 x=1;ref i32 a=x;a+=2;return x;}
i32 value=main();io.print("RESULT=");io.print(value);

