import system.io;
i32 main(){i32[3] a={1,2,3};i32[] s=a[..];s[2]=9;return a[2]+cast(i32,s.length);}
i32 value=main();io.print("RESULT=");io.print(value);

