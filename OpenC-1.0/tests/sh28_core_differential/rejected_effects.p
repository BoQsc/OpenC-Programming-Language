import system.io;
import system.file;
i32 main(){io.println("NEVER"); status saved=file.write_text("must-not-exist.txt", "NEVER"); i32 invalid=true; return invalid;}
