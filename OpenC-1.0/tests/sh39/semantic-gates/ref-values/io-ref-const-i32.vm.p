import system.io;
void show(ref const i32 x){io.print(x);}i32 main(){i32 x=31;show(x);return 12;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

