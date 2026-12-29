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
Document absent; status rejected = document.create("x", 0, out absent); if rejected.ok { document.close(absent); return 1; } if rejected.code != 2 { return 1; }
Document oversized; status too_big = document.create("", 1048577, out oversized); if too_big.ok { document.close(oversized); return 2; } if too_big.code != 2 { return 2; }
Document value; status created = document.create("abc", 4, out value); if !created.ok { return 3; } scope document.close(value);
status capacity = document.edit(value, 1, 0, 0, "zz"); if capacity.code != 2 { return 4; }
status backwards = document.edit(value, 1, 2, 1, ""); if backwards.code != 2 { return 5; }
status huge = document.edit(value, 1, ~cast(usize, 0), ~cast(usize, 0), ""); if huge.code != 2 { return 6; }
status edited = document.edit(value, 1, 0, 3, "x"); if !edited.ok { return 7; }
status undone = document.undo(value, 2); if !undone.ok { return 8; }
status replacement = document.edit(value, 3, 0, 3, "z"); if !replacement.ok { return 9; }
status redo = document.redo(value, 4); if redo.code != 1 { return 10; }
text final; status captured = document.snapshot(value, out final); if !captured.ok { return 11; } io.println(final);
return 0;
}
