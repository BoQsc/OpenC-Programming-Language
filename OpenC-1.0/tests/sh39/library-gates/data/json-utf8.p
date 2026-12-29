import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
memory.Bytes invalid; status allocated = memory.allocate(6, out invalid); if !allocated.ok { return 1; } scope memory.bytes_destroy(invalid);
u8[12] payload = {192,128,237,160,128,244,144,128,128,226,130,128};
usize[5] starts = {0,2,5,9,11}; usize[5] lengths = {2,3,4,2,1}; usize index = 0;
while index < 5 {
invalid.length = 6; status opening = memory.set_byte(invalid, 0, 34); if !opening.ok { return 2; }
usize part = 0; while part < lengths[index] { status stored = memory.set_byte(invalid, part + 1, payload[starts[index] + part]); if !stored.ok { return 3; } part = part + 1; }
status closing = memory.set_byte(invalid, lengths[index] + 1, 34); if !closing.ok { return 4; } invalid.length = lengths[index] + 2;
data.JsonDocument rejected; status parsed = data.json_parse_bytes(invalid, 32, 4, 2, out rejected); if parsed.ok { data.json_destroy(rejected); return 5; } if parsed.code != 3 { return 6; }
index = index + 1;
}
data.JsonDocument controls; status parsed_controls = data.json_parse("\"\\u0000\\b\\f\\n\\r\\t\\\"\\\\/\"", 128, 4, 2, out controls); if !parsed_controls.ok { return 5; } scope data.json_destroy(controls);
text result; status serialized = data.json_serialize(controls, 128, out result); if !serialized.ok { return 6; } io.println(result);

return 0;
}
