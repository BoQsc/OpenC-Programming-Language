import system.io;
f32 value(f32 x){return x;}f32 read(ref f32 x){return value(x);}i32 main(){f32 x=cast(f32,1.5);if read(x)==cast(f32,1.5){return 45;}return 1;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

