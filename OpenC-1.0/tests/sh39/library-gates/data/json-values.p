import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.JsonDocument document;
status parsed = data.json_parse("{\"s\":\"A\\n\\uD83D\\uDE42世界\",\"n\":-0.12300E+004,\"a\":[true,null]}", 512, 16, 8, out document);
if !parsed.ok { io.print(parsed.code); return 1; } scope data.json_destroy(document);
data.JsonNode root = data.json_root(document); data.JsonNode string_node;
status found_string = data.json_member(document, root, "s", out string_node); if !found_string.ok { return 2; }
text string_value; status string_read = data.json_string(document, string_node, out string_value); if !string_read.ok { return 3; } io.println(string_value);
data.JsonNode number_node; status found_number = data.json_member(document, root, "n", out number_node); if !found_number.ok { return 4; }
text number; status number_read = data.json_number(document, number_node, out number); if !number_read.ok { return 5; } io.println(number);
data.JsonNode array; status found_array = data.json_member(document, root, "a", out array); if !found_array.ok { return 6; }
usize count; status counted = data.json_count(document, array, out count); if !counted.ok || count != 2 { return 7; }
data.JsonNode boolean_node; status selected = data.json_at(document, array, 0, out boolean_node); if !selected.ok { return 8; }
bool boolean; status read_boolean = data.json_boolean(document, boolean_node, out boolean); if !read_boolean.ok || !boolean { return 9; }
text key; status key_read = data.json_key(document, number_node, out key); if !key_read.ok || key != "n" { return 10; }
text encoded; status serialized = data.json_serialize(document, 512, out encoded); if !serialized.ok { return 11; } io.println(encoded);

return 0;
}
