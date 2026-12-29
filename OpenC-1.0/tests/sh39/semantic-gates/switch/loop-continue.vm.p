import system.io;i32 subject(){io.print("subject;");return 2;}
i32 main(){i32 i=0;i32 n=0;while i<3{i=i+1;switch i{case 2{continue;}default{n=n+1;}}n=n+10;}return n;}
io.print("RESULT=");io.print(main());
