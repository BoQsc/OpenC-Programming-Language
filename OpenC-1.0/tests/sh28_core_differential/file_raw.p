import system.file;
import system.memory;
import system.io;
unsafe i32 main(){
    ptr byte data=memory.alloc(3);scope memory.free(data);
    *data=cast(byte,65);*(data+1)=cast(byte,0);*(data+2)=cast(byte,66);
    status written=file.write_bytes("raw.bin",data,3);if !written.ok{return 1;}
    ptr byte loaded;usize count;status read=file.read_bytes_raw("raw.bin",out loaded,out count);
    if read.ok{scope memory.free(loaded);io.print(count);io.print(":");io.print(cast(u8,*(loaded+2)));io.println("");}
    return 0;
}
