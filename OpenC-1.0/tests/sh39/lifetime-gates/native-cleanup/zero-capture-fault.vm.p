import system.io;
i32 zero(){return 0;}void emit(){io.print("zero;");}i32 main(){scope emit();i32 n=9;return n/zero();}

unsafe {i32 result=main();}

