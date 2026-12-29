import system.io;
i32 choose(i64 x){return 1;}i32 choose(i32 x){return 56;}i32 main(){const i32 x=3;io.print(x);return choose(x);}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

