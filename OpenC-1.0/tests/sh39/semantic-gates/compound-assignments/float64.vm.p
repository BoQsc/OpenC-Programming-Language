import system.io;
i32 main(){f64 x=1.5;x+=2.5;x*=3.0;x-=2.0;x/=4.0;if x==2.5{return 42;}return 1;}
i32 value=main();io.print("RESULT=");io.print(value);

