import system.file;
import system.io;
i32 main() {
    status written=file.write_text("effect.txt", "payload 🙂\n");
    if !written.ok {return 1;}
    text value; status loaded=file.read_text("effect.txt", out value);
    if !loaded.ok {return 2;}
    io.print(value); return 0;
}
