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
void dispose_fields(own Bytes b,bool flag){if flag{release(b.data);return;}release(b.data);}
i32 main(){return 0;}

