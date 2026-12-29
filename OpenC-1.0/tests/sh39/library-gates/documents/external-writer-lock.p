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
status conflict = document.save_checked(value, 1, watch, 1); if conflict.code != 8 { return 4; } io.println("busy=8");
return 0;
}
