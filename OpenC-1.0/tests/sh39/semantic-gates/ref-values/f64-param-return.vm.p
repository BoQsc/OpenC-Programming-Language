import system.io;
f64 value(f64 x){return x;}f64 read(ref const f64 x){return value(x);}i32 main(){f64 x=-2.5;if read(x)==-2.5{return 46;}return 1;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

