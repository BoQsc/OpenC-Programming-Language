import system.io;
ref i32 alias(ref i32 x){return x;}i32 main(){i32 x=2;ref i32 r=alias(x);r=51;return x;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

