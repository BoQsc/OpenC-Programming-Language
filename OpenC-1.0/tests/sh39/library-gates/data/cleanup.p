import system.data;
import system.io;
import system.memory;
import system.text;
i32 cleanup_once() {
data.TextBuilder builder; status created = data.builder(1048576, out builder); if !created.ok { return 1; } scope data.builder_destroy(builder);
status appended = data.append(builder, "payload"); if !appended.ok { return 2; }
data.TextList list; status listed = data.text_list(32, 1048576, out list); if !listed.ok { return 3; } scope data.list_destroy(list);
status list_added = data.list_append(list, "entry"); if !list_added.ok { return 4; }
data.JsonDocument document; status parsed = data.json_parse("{\"n\":1}", 1048576, 32, 8, out document); if !parsed.ok { return 5; } scope data.json_destroy(document);
data.JsonDocument invalid; status rejected = data.json_parse("{\"n\":", 1048576, 32, 8, out invalid); if rejected.ok { data.json_destroy(invalid); return 6; }
return 0;
}

i32 main() {
usize iteration = 0;
while iteration < 32 {
if cleanup_once() != 0 { return 1; }
iteration = iteration + 1;
}
io.println("cleanup bounded");

return 0;
}
