import system.io;
void show(ref i32 x){io.print(x);}i32 main(){i32 x=-17;show(x);return 11;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

