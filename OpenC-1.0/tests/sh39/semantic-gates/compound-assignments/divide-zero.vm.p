import system.io;
i32 zero(){return 0;}i32 main(){i32 x=7;x/=zero();return x;}
i32 value=main();io.print("RESULT=");io.print(value);

