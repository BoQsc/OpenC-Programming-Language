import system.io;
i32 choose(i32 x){return 55;}i32 choose(i64 x){return 1;}i32 call(ref const i32 x){return choose(x);}i32 main(){i32 x=3;return call(x);}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

