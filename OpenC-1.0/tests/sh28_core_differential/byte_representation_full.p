struct P{i32 x;}
unsafe byte first(ref P p){ptr byte b=reinterpret(ptr byte,&p);return *b;}
unsafe i32 main(){P p=P{x=42};return cast(i32,cast(u8,first(p)));}
