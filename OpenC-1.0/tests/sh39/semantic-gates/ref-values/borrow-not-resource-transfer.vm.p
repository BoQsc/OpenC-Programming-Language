resource R{i32 n;}void take(own R r){}void bad(ref R r){take(r);}i32 main(){return 0;}
main();

