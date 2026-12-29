import system.io;
struct S{usize x;i32 y;}unsafe void modify(ref S x){ptr i32 p=&x.y;*p=17;}unsafe i32 main(){S x=S{x=1,y=2};modify(x);return x.y;}
