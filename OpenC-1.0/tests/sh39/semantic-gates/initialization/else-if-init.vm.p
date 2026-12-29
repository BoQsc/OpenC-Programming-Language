import system.io;i32 f(i32 v){i32 n;if v==1{return 7;}else if v==2{n=11;}else{n=13;}return n;}i32 main(){return f(1)+f(2)+f(3);}
io.print("RESULT=");io.print(main());
