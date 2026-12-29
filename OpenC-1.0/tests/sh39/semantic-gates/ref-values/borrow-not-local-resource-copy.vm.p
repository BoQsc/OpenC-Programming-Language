resource R{i32 n;}void bad(ref R r){R copy=r;destroy(copy);}i32 main(){return 0;}
main();

