resource Part { usize id; }
resource Pair { Part first; Part second; usize label; }
resource Bytes { own ptr byte data; usize length; }
resource Nested { Bytes left; Bytes right; }
void release(own ptr byte data);
void take(own Part value);
void take_bytes(own Bytes value);
void take_pair(own Pair value);
void take_second(i32 tag, own Part value);
void take_two(own Part first, own Part second);
void observe(ref const Pair value);
void peek(ptr byte value);
Pair make_pair();
struct View{ptr byte data;}void bad(own Bytes b,ref View v){release(b.data);release(v.data);}
i32 main(){return 0;}

