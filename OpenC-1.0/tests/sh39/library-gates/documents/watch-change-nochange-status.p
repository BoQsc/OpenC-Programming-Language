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
status written = file.write_text("state.txt", "base"); if !written.ok { return 1; }
FileWatch watch; status started = document.watch("state.txt", 64, out watch); if !started.ok { return 2; } scope document.watch_close(watch);
usize index = 0;
while index < 6 {
if index % 2 == 0 { text value = "one"; if index == 2 { value = "two"; } status changed = file.write_text("state.txt", value); if !changed.ok { return 3; } }
FileChange change; status polled = document.watch_poll(watch, out change); bool ok = polled.ok;
if index % 2 == 0 { if !ok || polled.code != 0 { return 4; } }
else { if ok || polled.code != 1 { return 5; } }
index = index + 1;
}
io.println("watch-status-ok");
return 0;
}
