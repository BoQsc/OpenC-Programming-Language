import system.io;
i32 main(){i8 x=-128;x-=1;return cast(i32,x);}
i32 value=main();io.print("RESULT=");io.print(value);

