import system.io;
unsafe i32 modify(ref i32 x){ptr i32 p=&x;*p=17;return x;}unsafe i32 main(){i32 x=1;i32 n=modify(x);return x+n;}
unsafe{i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);}

