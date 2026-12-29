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
Document value; status created = document.create("payload", 128, out value); if !created.ok { return 1; } scope document.close(value);
FileWatch watch; status started = document.watch("new-file.txt", 128, out watch); if !started.ok { return 2; } scope document.watch_close(watch);
status saved = document.save_checked(value, 1, watch, 1); if !saved.ok || document.watch_revision(watch) != 2 { return 3; }
status stale_file = document.save_checked(value, 1, watch, 1); if stale_file.code != 4 { return 4; }
status stale_document = document.save_checked(value, 2, watch, 2); if stale_document.code != 4 { return 5; }
status cancelled = document.watch_cancel(watch); if !cancelled.ok { return 6; }
status stopped = document.save_checked(value, 1, watch, 2); if stopped.code != 9 { return 7; }
text contents; status read = file.read_text("new-file.txt", out contents); if !read.ok || contents != "payload" { return 8; }
io.println("checked-save-ok");
return 0;
}
