import system.document;
import system.data;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
status detached_snapshot(out text result) {
Document value; status created = document.create("detached 世界🙂", 128, out value); if !created.ok { return created; }
scope document.close(value); return document.snapshot(value, out result);
}
i32 document_cleanup_once() {
Document value; status created = document.create("abc", 262144, out value); if !created.ok { return 1; } scope document.close(value);
status begun = document.begin(value, 1); if !begun.ok { return 2; }
status edited = document.edit(value, 1, 1, 2, "世界"); if !edited.ok { return 3; }
status cancelled = document.cancel(value, 1); if !cancelled.ok { return 4; }
return 0;
}
i32 watch_cleanup_once() {
FileWatch value; status created = document.watch("absent-watch.txt", 524288, out value); if !created.ok { return 1; } scope document.watch_close(value);
status cancelled = document.watch_cancel(value); if !cancelled.ok { return 2; } return 0;
}
status repeated_status(bool failure) {
if failure { return status{code = 1, message = "bad"}; }
return status{code = 0};
}

i32 main() {
status written = file.write_text("watched.txt", "same"); if !written.ok { return 1; }
FileWatch watch; status started = document.watch("watched.txt", 128, out watch); if !started.ok { return 2; } scope document.watch_close(watch);
FileChange absent; status unchanged = document.watch_poll(watch, out absent); if unchanged.code != 1 { return 3; }
status replaced = file.write_text("watched.txt", "diff"); if !replaced.ok { return 4; }
FileChange modified; status polled = document.watch_poll(watch, out modified); if !polled.ok || modified.kind != 2 || modified.revision != 2 { return 5; }
text snapshot; status captured = document.watch_snapshot(watch, out snapshot); if !captured.ok || snapshot != "diff" { return 6; }
status removed = file.remove("watched.txt"); if !removed.ok { return 7; }
FileChange deleted; status deletion = document.watch_poll(watch, out deleted); if !deletion.ok || deleted.kind != 3 { return 8; }
status recreated = file.write_text("watched.txt", "new"); if !recreated.ok { return 9; }
FileChange created; status creation = document.watch_poll(watch, out created); if !creation.ok || created.kind != 1 || created.revision != 4 { return 10; }
status cancelled = document.watch_cancel(watch); if !cancelled.ok { return 11; }
status twice = document.watch_cancel(watch); if !twice.ok { return 12; }
FileChange cancelled_event; status stopped = document.watch_poll(watch, out cancelled_event); if stopped.code != 9 { return 13; }
text cancelled_text; status stopped_snapshot = document.watch_snapshot(watch, out cancelled_text); if stopped_snapshot.code != 9 { return 14; }
io.println("watch-ok");
return 0;
}
