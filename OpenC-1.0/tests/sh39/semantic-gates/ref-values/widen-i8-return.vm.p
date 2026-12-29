import system.io;
i64 read(ref const i8 x){return x;}i32 main(){i8 x=-13;return cast(i32,read(x));}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

