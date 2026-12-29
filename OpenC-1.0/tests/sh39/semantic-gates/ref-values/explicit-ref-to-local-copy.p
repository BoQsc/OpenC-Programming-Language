import system.io;
i32 fetch(ref i32 x){i32 n=x;return n;}i32 main(){i32 x=42;return fetch(x);}
