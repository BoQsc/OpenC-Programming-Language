import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
text[18] invalid = {"", "01", "1.", "1e+", "NaN", "[1,]", "{\"a\":1,}", "{\"a\":}", "true false", "\"\\uD800\"", "\"\\uDC00\"", "\"\\uD800\\u0041\"", "\"\\x20\"", "[", "{a:1}", "+1", "\"line\nraw\"", "\"\\u00xz\""};
usize index = 0;
while index < 18 { data.JsonDocument rejected; status parsed = data.json_parse(invalid[index], 128, 16, 8, out rejected); if parsed.ok { data.json_destroy(rejected); io.print(index); return 1; } if parsed.code != 3 { io.print(parsed.code); return 2; } index = index + 1; }
data.JsonDocument duplicate; status duplicated = data.json_parse("{\"a\":1,\"\\u0061\":2}", 128, 16, 8, out duplicate); if duplicated.ok { data.json_destroy(duplicate); return 3; } if duplicated.code != 7 { return 4; }
data.JsonDocument deep; status depth = data.json_parse("[[0]]", 64, 16, 1, out deep); if depth.ok { data.json_destroy(deep); return 5; } if depth.code != 2 { return 6; }
data.JsonDocument limited; status limit = data.json_parse("[1,2]", 64, 2, 8, out limited); if limit.ok { data.json_destroy(limited); return 7; } if limit.code != 2 { return 8; }
io.println("invalid rejected");

return 0;
}
