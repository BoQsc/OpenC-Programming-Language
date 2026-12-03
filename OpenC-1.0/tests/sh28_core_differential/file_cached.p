import system.file;
import system.io;
i32 main(){status saved=file.write_text("cached.txt","cache");if !saved.ok{return 1;}text value;status loaded=file.read_text_cached("cached.txt",out value);if loaded.ok{io.println(value);}return 0;}
