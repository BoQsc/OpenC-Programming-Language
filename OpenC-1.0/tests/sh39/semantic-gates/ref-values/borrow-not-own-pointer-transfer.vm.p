resource Bytes{own ptr byte p;}void take(own ptr byte p);void bad(ref Bytes b){take(b.p);}i32 main(){return 0;}
main();

