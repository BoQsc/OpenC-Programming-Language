import system.io;
bool read(ref bool x){return !x;}i32 main(){bool x=false;if read(x){return 62;}return 1;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

