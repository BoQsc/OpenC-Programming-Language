import system.io;i32 subject(){io.print("subject;");return 2;}
i32 main(){switch subject(){case 2{return 33;}default{return 22;}}return 44;}
io.print("RESULT=");io.print(main());
