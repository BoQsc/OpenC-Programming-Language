import system.io;
unsafe i32 main(){i32 x=1;ptr i32 p=&x;ptr i32 q=p;p=null;*q+=2;return x;}
unsafe {i32 value=main();io.print("RESULT=");io.print(value);}

