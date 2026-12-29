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
Document value; status created = document.create("one", 128, out value); if !created.ok { return 1; } scope document.close(value);
status begun = document.begin(value, 1); if !begun.ok { return 2; }
status nested = document.begin(value, 1); if nested.code != 5 { return 3; }
status first = document.edit(value, 1, 0, 3, "two"); if !first.ok { return 4; }
status second = document.edit(value, 1, 3, 3, "!"); if !second.ok { return 5; }
Change pending; status hidden = document.observe(value, 1, out pending); if hidden.code != 1 { return 6; }
status blocked = document.undo(value, 1); if blocked.code != 5 { return 7; }
status committed = document.commit(value, 1); if !committed.ok || document.revision(value) != 2 { return 8; }
text after; status captured = document.snapshot(value, out after); if !captured.ok { return 9; } io.println(after);
status undone = document.undo(value, 2); if !undone.ok { return 10; }
text before; status restored = document.snapshot(value, out before); if !restored.ok { return 11; } io.println(before);
status twice = document.undo(value, 3); if twice.code != 1 { return 12; }
status redone = document.redo(value, 3); if !redone.ok { return 13; }
text again; status repeated = document.snapshot(value, out again); if !repeated.ok { return 14; } io.println(again);
Change missed; status gap = document.observe(value, 1, out missed); if gap.code != 7 { return 15; }
status transaction = document.begin(value, 4); if !transaction.ok { return 16; }
status staged = document.edit(value, 4, 0, 4, "discard"); if !staged.ok { return 17; }
status cancelled = document.cancel(value, 4); if !cancelled.ok || document.revision(value) != 4 { return 18; }
text final; status final_read = document.snapshot(value, out final); if !final_read.ok { return 19; } io.println(final);
status empty = document.begin(value, 4); if !empty.ok { return 20; }
status empty_commit = document.commit(value, 4); if !empty_commit.ok || document.revision(value) != 4 { return 21; }
status after_commit = document.commit(value, 4); if after_commit.code != 5 { return 22; }
return 0;
}
