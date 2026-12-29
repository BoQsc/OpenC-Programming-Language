import system.io;
i32 read(ref bool x){if x{return 63;}return 1;}i32 main(){bool x=true;return read(x);}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

