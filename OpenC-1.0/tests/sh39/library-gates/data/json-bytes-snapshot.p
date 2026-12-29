import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
memory.Bytes source; status encoded = text.encode_utf8("{\"x\":[false,\"世界\"]}", out source); if !encoded.ok { return 1; } scope memory.bytes_destroy(source);
data.JsonDocument document; status parsed = data.json_parse_bytes(source, 128, 8, 4, out document); if !parsed.ok { return 2; } scope data.json_destroy(document);
status overwritten = memory.set_byte(source, 0, 120); if !overwritten.ok { return 3; }
text serialized; status finished = data.json_serialize(document, 128, out serialized); if !finished.ok { return 4; } io.println(serialized);
data.JsonNode root = data.json_root(document); data.JsonNode absent; status missing = data.json_member(document, root, "absent", out absent); if missing.ok || missing.code != 1 { return 5; }

return 0;
}
