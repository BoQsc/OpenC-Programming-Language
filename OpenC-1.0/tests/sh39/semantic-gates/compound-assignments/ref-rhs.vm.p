import system.io;
i32 step(ref i32 y){i32 x=1;x+=y;return x;}i32 main(){i32 y=2;return step(y);}
i32 value=main();io.print("RESULT=");io.print(value);

