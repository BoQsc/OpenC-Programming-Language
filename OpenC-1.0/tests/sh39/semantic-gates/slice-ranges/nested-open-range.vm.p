import system.io;
i32 main(){i32[4] a={1,2,3,4};i32[] s=a[1..];i32[] t=s[..2];t[1]=9;return a[2]+cast(i32,t.length);}
i32 value=main();io.print("RESULT=");io.print(value);

