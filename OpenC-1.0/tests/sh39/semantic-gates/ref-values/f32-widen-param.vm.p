import system.io;
f64 value(f64 x){return x;}f64 read(ref f32 x){return value(x);}i32 main(){f32 x=cast(f32,1.5);if read(x)==1.5{return 47;}return 1;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

