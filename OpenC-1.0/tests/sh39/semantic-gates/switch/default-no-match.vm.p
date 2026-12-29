import system.io;i32 subject(){io.print("subject;");return 2;}
i32 main(){i32 n=2;switch n{case 1{return 11;}default{return 22;}}return 33;}
io.print("RESULT=");io.print(main());
