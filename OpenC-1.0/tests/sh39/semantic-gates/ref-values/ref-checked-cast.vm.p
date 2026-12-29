import system.io;
i32 read(ref i64 x){return cast(i32,x);}i32 main(){i64 x=64;return read(x);}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

