import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
usize iteration = 0;
while iteration < 100 {
memory.Bytes value; status created = memory.allocate(1048576, out value); if !created.ok { return 1; }
scope memory.bytes_destroy(value);
iteration = iteration + 1;
}
io.println("loop cleanup bounded");

return 0;
}
