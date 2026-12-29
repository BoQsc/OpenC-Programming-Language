import system.io;enum E{a,b}i32 f(E e){i32 n;switch e{case E.a{n=7;}case E.b{n=11;}}return n;}i32 main(){return f(E.a)+f(E.b);}
io.print("RESULT=");io.print(main());
