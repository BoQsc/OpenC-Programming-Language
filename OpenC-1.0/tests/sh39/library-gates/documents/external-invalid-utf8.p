import system.document;
import system.data;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

i32 main(){
Document value; status created = document.create("ours", 128, out value); if !created.ok { return 1; } scope document.close(value);
FileWatch watch; status started = document.watch("external.txt", 128, out watch); if !started.ok { return 2; } scope document.watch_close(watch);
io.println("READY"); text command; status received = io.read_line(out command); if !received.ok { return 3; }
FileChange change; status rejected = document.watch_poll(watch, out change); if rejected.code != 6 || document.watch_revision(watch) != 1 { return 4; }
text original; status captured = document.watch_snapshot(watch, out original); if !captured.ok || original != "alpha" { return 5; } io.println("invalid=6");
return 0;
}
