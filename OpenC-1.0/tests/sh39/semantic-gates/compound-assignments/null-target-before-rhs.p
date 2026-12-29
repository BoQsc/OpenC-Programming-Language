import system.io;i32 rhs(){io.print("rhs;");return 2;}unsafe i32 main(){ptr i32 p=null;*p+=rhs();return 0;}

