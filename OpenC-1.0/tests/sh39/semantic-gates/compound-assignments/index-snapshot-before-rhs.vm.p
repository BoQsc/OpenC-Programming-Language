import system.io;
i32 rhs(i32[] a){a[0]=40;return 2;}i32 main(){i32[1] a={1};a[0]+=rhs(a);return a[0];}
i32 value=main();io.print("RESULT=");io.print(value);

