import system.io;
bool value(bool x){return x;}bool read(ref const bool x){return value(x);}i32 main(){bool x=false;if read(x){return 1;}return 44;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

