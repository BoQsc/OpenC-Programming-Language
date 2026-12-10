import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
status created = file.create_directory("created 世界🙂"); if !created.ok { return 1; }
status written = file.write_text("created 世界🙂/first.txt", "payload 世界🙂"); if !written.ok { return 2; }
DirectoryEntry entry; status observed = file.info("created 世界🙂/first.txt", out entry); if !observed.ok { return 3; } io.println(entry.name); io.print(entry.size); io.println("");
status moved = file.rename("created 世界🙂/first.txt", "created 世界🙂/second.txt", false); if !moved.ok { return 4; }
Directory directory; status opened = file.open_directory("created 世界🙂", out directory); if !opened.ok { return 5; }
DirectoryEntry child; status next = file.next_entry(directory, out child); if !next.ok { file.close_directory(directory); return 6; } io.println(child.name);
DirectoryEntry end; status finished = file.next_entry(directory, out end); io.print(finished.code); io.println(""); file.close_directory(directory);
status removed = file.remove("created 世界🙂/second.txt"); if !removed.ok { return 7; }
status directory_removed = file.remove("created 世界🙂"); if !directory_removed.ok { return 8; }
DirectoryEntry missing; status absent = file.info("created 世界🙂/second.txt", out missing); if absent.ok { return 9; } io.println("missing rejected");
return 0;
}
