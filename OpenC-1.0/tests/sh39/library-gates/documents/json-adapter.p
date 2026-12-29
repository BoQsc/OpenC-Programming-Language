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
Document value; status created = document.create("{\"name\":\"old\"}", 256, out value); if !created.ok { return 1; } scope document.close(value);
data.JsonDocument json; status parsed = document.json_snapshot(value, 256, 16, 8, out json); if !parsed.ok { return 2; } scope data.json_destroy(json);
data.JsonNode root = data.json_root(json); data.JsonNode name; status selected = data.json_member(json, root, "name", out name); if !selected.ok { return 3; }
status changed = data.json_set_string(json, name, "世界🙂"); if !changed.ok { return 4; }
status applied = document.json_apply(value, 1, json, 256); if !applied.ok { return 5; }
status stale = document.json_apply(value, 1, json, 256); if stale.code != 4 { return 6; }
text content; status captured = document.snapshot(value, out content); if !captured.ok { return 7; } io.println(content);
status undone = document.undo(value, 2); if !undone.ok { return 8; }
text original; status restored = document.snapshot(value, out original); if !restored.ok { return 9; } io.println(original);
Document invalid; status invalid_created = document.create("{", 16, out invalid); if !invalid_created.ok { return 10; } scope document.close(invalid);
data.JsonDocument absent; status rejected = document.json_snapshot(invalid, 16, 8, 8, out absent); if rejected.ok { data.json_destroy(absent); return 11; } if rejected.code != 3 { return 11; }
return 0;
}
