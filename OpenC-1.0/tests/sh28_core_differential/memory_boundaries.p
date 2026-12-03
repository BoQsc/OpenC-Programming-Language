import system.memory;
import system.io;

unsafe i32 main() {
    memory.Bytes a;
    status sa = memory.allocate(3, out a);
    if !sa.ok { return 1; }
    memory.Bytes b;
    status sb = memory.allocate(3, out b);
    if !sb.ok { memory.bytes_destroy(a); return 2; }
    *a.data = cast(byte, 65);
    *(a.data + 1) = cast(byte, 0);
    *(a.data + 2) = cast(byte, 90);
    memory.clear(b);
    memory.copy(b, a, 0);
    if *b.data != cast(byte, 0) { return 3; }
    memory.copy(b, a, 4);
    if *b.data != cast(byte, 0) { return 4; }
    memory.copy(b, a, 3);
    if *b.data != cast(byte, 65) || *(b.data + 2) != cast(byte, 90) { return 5; }
    memory.clear(a);
    memory.move(a, b, 4);
    if *a.data != cast(byte, 0) { return 6; }
    memory.move(a, b, 3);
    if *a.data != cast(byte, 65) || *(a.data + 2) != cast(byte, 90) { return 7; }
    memory.move(a, a, 3);
    if *a.data != cast(byte, 65) || *(a.data + 2) != cast(byte, 90) { return 8; }
    memory.clear(a);
    if *a.data != cast(byte, 0) || *(a.data + 2) != cast(byte, 0) { return 9; }
    memory.bytes_destroy(b);
    memory.bytes_destroy(a);
    io.println("memory-boundaries-ok");
    return 0;
}
