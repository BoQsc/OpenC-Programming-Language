import system.io;
void step(ref i32 x){x+=2;}i32 main(){i32 x=1;step(x);return x;}
i32 value=main();io.print("RESULT=");io.print(value);

