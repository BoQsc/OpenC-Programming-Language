import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.JsonDocument document;
status parsed = data.json_parse("{\"count\":0,\"files\":[]}", 512, 16, 8, out document); if !parsed.ok { return 1; } scope data.json_destroy(document);
data.JsonNode old_root = data.json_root(document); data.JsonNode count;
status found = data.json_member(document, old_root, "count", out count); if !found.ok { return 2; }
status changed = data.json_set_number(document, count, "12.00"); if !changed.ok { return 3; }
usize stale_kind; status stale = data.json_kind(document, old_root, out stale_kind); if stale.ok || stale.code != 5 { return 4; }
data.JsonNode root = data.json_root(document); data.JsonNode files;
status found_files = data.json_member(document, root, "files", out files); if !found_files.ok { return 5; }
status appended = data.json_array_append_string(document, files, "report 世界.txt"); if !appended.ok { return 6; }
root = data.json_root(document);
status added = data.json_object_add_boolean(document, root, "complete", true); if !added.ok { return 7; }
root = data.json_root(document); u64 revision = data.json_revision(document);
status duplicate = data.json_object_add_null(document, root, "complete"); if duplicate.ok || duplicate.code != 7 { return 8; }
if data.json_revision(document) != revision { return 9; }
text encoded; status serialized = data.json_serialize(document, 512, out encoded); if !serialized.ok { return 10; } io.println(encoded);
data.JsonNode current_count; status selected = data.json_member(document, root, "count", out current_count); if !selected.ok { return 11; }
status invalid_number = data.json_set_number(document, current_count, "01"); if invalid_number.ok || invalid_number.code != 3 { return 12; }
text preserved; status read = data.json_number(document, current_count, out preserved); if !read.ok || preserved != "12.00" { return 13; }

return 0;
}
