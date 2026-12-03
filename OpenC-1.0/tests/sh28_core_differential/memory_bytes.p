import system.memory;
import system.io;
unsafe i32 main() {
    memory.Bytes a; status sa=memory.allocate(8, out a); if !sa.ok {return 1;}
    scope memory.bytes_destroy(a);
    memory.Bytes b; status sb=memory.allocate(8, out b); if !sb.ok {return 2;}
    scope memory.bytes_destroy(b);
    *a.data=cast(byte, 65); memory.copy(b, a, 1);
    if *b.data != cast(byte, 65) {return 3;}
    memory.move(a, b, 1);
    memory.clear(b); io.print(cast(u8, *b.data)); io.println(""); return 0;
}
