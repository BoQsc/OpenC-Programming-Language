import system.io;
usize lo(){return 4;}i32 main(){i32[3] a={1,2,3};i32[] s=a[lo()..];return cast(i32,s.length);}
i32 value=main();io.print("RESULT=");io.print(value);

