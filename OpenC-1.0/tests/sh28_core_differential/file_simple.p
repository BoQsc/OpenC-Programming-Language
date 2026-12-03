import system.file;
import system.io;
i32 main() { status saved=file.write_text("simple.txt","hi"); io.print(saved.ok); io.println(""); return 0; }
