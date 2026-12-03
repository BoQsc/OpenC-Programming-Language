import system.path;
import system.memory;
import system.text;
import system.io;
i32 main() {
    memory.Bytes joined; status result=path.join("alpha", "beta", out joined);
    if !result.ok {return 1;}
    scope memory.bytes_destroy(joined);
    io.print(path.is_absolute("C:\\alpha")); io.println(""); return 0;
}
