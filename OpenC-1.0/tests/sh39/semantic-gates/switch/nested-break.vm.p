import system.io;i32 subject(){io.print("subject;");return 2;}
i32 main(){i32 n=0;switch 1{case 1{switch 2{case 2{n=11;break;}default{n=22;}}n=n+1;break;}default{n=33;}}return n;}
io.print("RESULT=");io.print(main());
