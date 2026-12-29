import system.io;
usize hi(){return 4;}i32 main(){i32[3] a={1,2,3};i32[] s=a[..hi()];return cast(i32,s.length);}
i32 value=main();io.print("RESULT=");io.print(value);

