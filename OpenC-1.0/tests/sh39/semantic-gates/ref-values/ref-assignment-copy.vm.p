import system.io;
void copy(ref i32 a,ref i32 b){b=a;}i32 main(){i32 a=66;i32 b=0;copy(a,b);a=1;return b;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

