import system.io;
i32 change(ref i32 x){x=99;return 0;}i32 first(i32 x,i32 y){return x;}i32 read(ref i32 x){return first(x,change(x));}i32 main(){i32 x=58;return read(x);}
i32 __ref_result=main();io.print("\nREF_RESULT=");io.print(__ref_result);

