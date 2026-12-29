import system.io;
ref i32 alias(ref i32 x){return x;}i32 main(){i32 x=2;ref i32 r=alias(x);r=51;return x;}
