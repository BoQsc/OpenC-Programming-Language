import system.io;
u32 count(){return 32;}i32 main(){u32 x=1;x<<=count();return cast(i32,x);}
i32 value=main();io.print("RESULT=");io.print(value);

