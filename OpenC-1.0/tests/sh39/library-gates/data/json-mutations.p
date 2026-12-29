import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.JsonDocument document; status parsed = data.json_parse("{\"a\":[]}", 512, 32, 8, out document); if !parsed.ok { return 1; } scope data.json_destroy(document);
data.JsonNode root = data.json_root(document); status number_added = data.json_object_add_number(document, root, "n", "-12E-00"); if !number_added.ok { return 2; }
root = data.json_root(document); status string_added = data.json_object_add_string(document, root, "s", "old"); if !string_added.ok { return 3; }
root = data.json_root(document); status null_added = data.json_object_add_null(document, root, "z"); if !null_added.ok { return 4; }
root = data.json_root(document); data.JsonNode array; status selected = data.json_member(document, root, "a", out array); if !selected.ok { return 5; }
status boolean_added = data.json_array_append_boolean(document, array, false); if !boolean_added.ok { return 6; }
root = data.json_root(document); data.JsonNode array_again; status selected_again = data.json_member(document, root, "a", out array_again); if !selected_again.ok { return 7; }
status array_null = data.json_array_append_null(document, array_again); if !array_null.ok { return 8; }
root = data.json_root(document); data.JsonNode string_node; status string_found = data.json_member(document, root, "s", out string_node); if !string_found.ok { return 9; }
status string_changed = data.json_set_string(document, string_node, "new\n世界"); if !string_changed.ok { return 10; }
root = data.json_root(document); data.JsonNode number; status number_found = data.json_member(document, root, "n", out number); if !number_found.ok { return 11; }
status boolean_changed = data.json_set_boolean(document, number, true); if !boolean_changed.ok { return 12; }
root = data.json_root(document); data.JsonNode number_again; status number_again_found = data.json_member(document, root, "n", out number_again); if !number_again_found.ok { return 13; }
status null_changed = data.json_set_null(document, number_again); if !null_changed.ok { return 14; }
text serialized; status finished = data.json_serialize(document, 512, out serialized); if !finished.ok { return 15; } io.println(serialized);

return 0;
}
