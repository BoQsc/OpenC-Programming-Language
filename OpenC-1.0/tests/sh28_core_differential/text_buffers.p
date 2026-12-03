import system.memory;
import system.text;
import system.io;
unsafe i32 main(){
    ptr byte p=memory.alloc(8); scope memory.free(p);
    text.copy_utf8_unchecked(p,"abcd"); text.copy_utf8_slice_unchecked(p+4,"abcd",1,2);
    text value=text.from_utf8(p,6); io.print(value);io.print(":");
    io.print(cast(u8,text.byte_at_unchecked("Z",0)));io.println("");return 0;
}
