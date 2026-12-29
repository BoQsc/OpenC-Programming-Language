import system.io;
void set(ref i32 x){x=52;}void call(ref i32 x){set(x);}i32 main(){i32 x=2;call(x);return x;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

