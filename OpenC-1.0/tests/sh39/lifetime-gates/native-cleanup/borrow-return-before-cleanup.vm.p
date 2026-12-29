import system.io;
void change(ref i32 x){x=99;}i32 read(ref i32 x){scope change(x);return x;}i32 main(){i32 x=59;i32 n=read(x);io.print(n);io.print(":");io.print(x);return 0;}

unsafe {i32 result=main();}

