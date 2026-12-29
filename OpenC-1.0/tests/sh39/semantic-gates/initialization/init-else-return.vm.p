import system.io;i32 f(bool b){i32 n;if b{n=11;}else{return 7;}return n;}i32 main(){return f(true)+f(false);}
io.print("RESULT=");io.print(main());
