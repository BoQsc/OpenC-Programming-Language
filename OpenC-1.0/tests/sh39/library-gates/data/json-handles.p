import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.JsonDocument first; status parsed_first = data.json_parse("[]", 32, 4, 4, out first); if !parsed_first.ok { return 1; } scope data.json_destroy(first);
data.JsonDocument second; status parsed_second = data.json_parse("{}", 32, 4, 4, out second); if !parsed_second.ok { return 2; } scope data.json_destroy(second);
data.JsonNode foreign = data.json_root(first); usize kind; status denied = data.json_kind(second, foreign, out kind); if denied.ok || denied.code != 5 { return 3; }
data.JsonNode root = data.json_root(first); status changed = data.json_array_append_number(first, root, "1e9999"); if !changed.ok { return 4; }
status old = data.json_array_append_null(first, root); if old.ok || old.code != 5 { return 5; }
text small; status limited = data.json_serialize(first, 2, out small); if limited.ok || limited.code != 2 { return 6; }
root = data.json_root(first); data.JsonNode absent; status missing = data.json_at(first, root, 1, out absent); if missing.ok || missing.code != 6 { return 7; }
text encoded; status serialized = data.json_serialize(first, 32, out encoded); if !serialized.ok { return 8; } io.println(encoded);

return 0;
}
