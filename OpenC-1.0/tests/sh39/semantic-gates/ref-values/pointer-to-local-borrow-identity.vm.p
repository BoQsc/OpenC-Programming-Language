import system.io;
unsafe void modify(ref i32 x){ref i32 a=x;ptr i32 p=&a;*p=19;}unsafe i32 main(){i32 x=1;modify(x);return x;}
unsafe{i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);}

