import hash_context;
unsafe usize sh28_platform_call(usize function,ptr byte arguments,usize count){return 0;}
unsafe ptr byte sh28_platform_pointer(usize value){return null;}
export unsafe u32 context_thread(ptr byte task) {
usize[2] arguments={*reinterpret(ptr usize,task),0};
if sh28_platform_call(*reinterpret(ptr usize,task+48),reinterpret(ptr byte,&arguments),1) == 0 { return 1; }
arguments[0]=*reinterpret(ptr usize,task+8);arguments[1]=15000;
if sh28_platform_call(*reinterpret(ptr usize,task+56),reinterpret(ptr byte,&arguments),2) != 0 { return 2; }
ptr byte payload=sh28_platform_pointer(*reinterpret(ptr usize,task+16));
ptr byte expected=sh28_platform_pointer(*reinterpret(ptr usize,task+24));
usize[10] lengths={0,1,55,56,63,64,65,4095,4096,65536};
usize[4] digest={0,0,0,0};usize repeat=0;
while repeat<8 { usize selected=0;while selected<10 {
if hash_context.hash_bytes(payload,lengths[selected],reinterpret(ptr byte,&digest)) != 1 { return 3; }
usize octet=0;while octet<32 { byte actual=*(reinterpret(ptr byte,&digest)+octet);usize expected_offset=selected*32+octet;byte wanted=*(expected+expected_offset);if actual != wanted { return 4; } octet=octet+1; }
*reinterpret(ptr usize,task+32)=*reinterpret(ptr usize,task+32)+1;selected=selected+1; }repeat=repeat+1; }return 0; }
