import system.io;i32 subject(){io.print("subject;");return 2;}
i32 main(){i32 n=3;switch n{case 1{return 11;}case 3{return 33;}default{return 22;}}return 44;}
io.print("RESULT=");io.print(main());
