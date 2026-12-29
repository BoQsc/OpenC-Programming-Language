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
status cancelled = document.watch_cancel(watch); if !cancelled.ok { return 4; }
io.println("READY"); text command; status received = io.read_line(out command); if !received.ok { return 3; }
FileChange change; status stopped = document.watch_poll(watch, out change); if stopped.code != 9 { return 5; }
status saved = document.save_checked(value, 1, watch, 1); if saved.code != 9 { return 6; } io.println("cancelled=9/9");
return 0;
}
