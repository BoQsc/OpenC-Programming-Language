import system.io;
i8 value(i8 x){return x;}i32 read(ref i8 x){return cast(i32,value(x));}i32 main(){i8 x=-12;return read(x);}
