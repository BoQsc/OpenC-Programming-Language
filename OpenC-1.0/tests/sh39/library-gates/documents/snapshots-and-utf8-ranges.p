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
Document value; status created = document.create("A🙂B", 128, out value); if !created.ok { return 1; } scope document.close(value);
text original; status snapshot = document.snapshot(value, out original); if !snapshot.ok { return 2; }
status split = document.edit(value, 1, 2, 5, "x"); if split.code != 6 { return 3; }
status edited = document.edit(value, 1, 1, 5, "世界"); if !edited.ok { return 4; }
status stale = document.edit(value, 1, 0, 0, "bad"); if stale.code != 4 { return 5; }
text updated; status captured = document.snapshot(value, out updated); if !captured.ok { return 6; }
io.println(original); io.println(updated);
Change change; status observed = document.observe(value, 1, out change); if !observed.ok { return 7; }
io.print(change.revision); io.print("/"); io.print(change.before_bytes); io.print("/"); io.print(change.after_bytes); io.print("/"); io.print(change.kind); io.println("");
Change absent; status unchanged = document.observe(value, 2, out absent); if unchanged.code != 1 { return 8; }
Change future; status future_read = document.observe(value, 3, out future); if future_read.code != 4 { return 9; }
return 0;
}
