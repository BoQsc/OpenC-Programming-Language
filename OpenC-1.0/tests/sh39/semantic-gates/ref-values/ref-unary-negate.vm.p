import system.io;
i32 read(ref i32 x){return -x;}i32 main(){i32 x=-61;return read(x);}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

