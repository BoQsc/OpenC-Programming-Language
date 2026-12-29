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
Document value; status created = document.create("saved 世界🙂", 128, out value); if !created.ok { return 1; } scope document.close(value);
status first = document.save(value, 1, "saved 世界🙂.txt", false); if !first.ok { return 2; }
status collision = document.save(value, 1, "saved 世界🙂.txt", false); if collision.ok { return 3; }
status edited = document.edit(value, 1, 0, 6, "new "); if !edited.ok { return 4; }
status stale = document.save(value, 1, "must-not-exist.txt", false); if stale.code != 4 { return 5; }
status replaced = document.save(value, 2, "saved 世界🙂.txt", true); if !replaced.ok { return 6; }
Document loaded; status opened = document.load("saved 世界🙂.txt", 128, out loaded); if !opened.ok { return 7; } scope document.close(loaded);
text content; status captured = document.snapshot(loaded, out content); if !captured.ok { return 8; } io.println(content);
Document limited; status bounded = document.load("saved 世界🙂.txt", 2, out limited); if bounded.ok { document.close(limited); return 9; } if bounded.code != 2 { return 9; }
status begun = document.begin(value, 2); if !begun.ok { return 10; }
status uncommitted = document.save(value, 2, "must-not-exist.txt", true); if uncommitted.code != 5 { return 11; }
status cancelled = document.cancel(value, 2); if !cancelled.ok { return 12; }
status busy = file.create_directory("locked.txt.openc-save"); if !busy.ok { return 13; }
status locked = document.save(value, 2, "locked.txt", true); if locked.ok { return 14; }
status removed = file.remove("locked.txt.openc-save"); if !removed.ok { return 15; }
io.println("save-ok");
return 0;
}
