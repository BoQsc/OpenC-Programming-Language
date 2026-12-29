import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
DirectoryEntry entry; status found = file.info("*.p", out entry); io.print(found.code); io.println("");
Directory directory; status opened = file.open_directory("", out directory); if opened.ok { scope file.close_directory(directory); return 6; } io.print(opened.code); io.println("");
return 0;
}
