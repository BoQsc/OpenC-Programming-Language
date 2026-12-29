import system.io;
i32 value(i32 x){return x;}i32 read(ref const i32 x){return value(x);}i32 main(){i32 x=-9;return read(x);}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

