import system.io;i32 f(i32 v){i32 n;switch v{case 0{return 7;}default{n=11;}}return n;}i32 main(){return f(0)+f(1);}
io.print("RESULT=");io.print(main());
