import system.io;
i32 choose(i64 x){return 1;}i32 choose(i32 x){return 57;}i32 main(){i32[2] a={4,5};const i32[] r=a;io.print(r[1]);return choose(r[0]);}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

