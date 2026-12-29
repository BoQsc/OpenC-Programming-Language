import system.io;
f64 read(ref f64 x){return 1.5+x;}i32 main(){f64 x=2.5;if read(x)==4.0{return 71;}return 1;}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

