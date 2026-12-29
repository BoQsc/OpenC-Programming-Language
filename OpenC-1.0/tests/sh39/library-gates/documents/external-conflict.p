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
status conflict = document.save_checked(value, 1, watch, 1); if conflict.code != 8 { return 4; } io.println("conflict=8");
FileChange change; status observed = document.watch_poll(watch, out change); if !observed.ok || change.kind != 2 || change.revision != 2 { return 5; }
text latest; status captured = document.watch_snapshot(watch, out latest); if !captured.ok { return 6; } io.print("value="); io.println(latest);
status saved = document.save_checked(value, 1, watch, 2); if !saved.ok || document.watch_revision(watch) != 3 { return 7; } io.println("saved");
return 0;
}
