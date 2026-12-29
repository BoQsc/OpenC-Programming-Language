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
Document value; status created = document.create("", 32, out value); if !created.ok { return 1; } scope document.close(value);
text empty; status captured = document.snapshot(value, out empty); if !captured.ok || empty != "" { return 2; }
status inserted = document.edit(value, 1, 0, 0, "🙂"); if !inserted.ok { return 3; }
status deleted = document.edit(value, 2, 0, 4, ""); if !deleted.ok { return 4; }
status undone = document.undo(value, 3); if !undone.ok { return 5; }
text restored; status read = document.snapshot(value, out restored); if !read.ok || restored != "🙂" { return 6; }
status redone = document.redo(value, 4); if !redone.ok { return 7; }
text final; status final_read = document.snapshot(value, out final); if !final_read.ok || final != "" { return 8; }
io.println("empty-ok");
return 0;
}
