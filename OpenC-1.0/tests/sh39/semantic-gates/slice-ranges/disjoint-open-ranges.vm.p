import system.io;
i32 main(){i32[4] a={1,2,3,4};i32[] l=a[..2];i32[] r=a[2..];l[0]=5;r[0]=6;return a[0]+a[2];}
i32 value=main();io.print("RESULT=");io.print(value);

