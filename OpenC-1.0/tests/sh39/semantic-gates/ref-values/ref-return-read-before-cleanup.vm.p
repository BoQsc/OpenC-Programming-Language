import system.io;
void change(ref i32 x){x=99;}i32 read(ref i32 x){scope change(x);return x;}i32 main(){i32 x=59;i32 n=read(x);if x!=99{return 1;}return n;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

