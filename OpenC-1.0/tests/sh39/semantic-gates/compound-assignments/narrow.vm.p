import system.io;
i32 main(){u8 x=200;x+=40;x-=10;x/=10;x*=2;x%=13;return cast(i32,x);}
i32 value=main();io.print("RESULT=");io.print(value);

