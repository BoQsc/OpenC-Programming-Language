import system.io;
struct S{usize x;i32 y;}unsafe void modify(ref S x){ptr S p=&x;(*p).y=17;}unsafe i32 main(){S x=S{x=1,y=2};modify(x);return x.y;}
unsafe{i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);}

