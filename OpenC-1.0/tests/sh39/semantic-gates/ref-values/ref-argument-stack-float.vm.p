import system.io;
f64 value(i32 a,i32 b,i32 c,i32 d,f64 x){return x;}f64 read(ref f64 x){return value(1,2,3,4,x);}i32 main(){f64 x=3.25;if read(x)==3.25{return 67;}return 1;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

