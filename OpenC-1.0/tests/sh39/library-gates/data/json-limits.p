import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.JsonDocument document; status parsed = data.json_parse("[0]", 3, 2, 1, out document); if !parsed.ok { return 1; } scope data.json_destroy(document);
data.JsonNode root = data.json_root(document); status denied_node = data.json_array_append_null(document, root); if denied_node.ok || denied_node.code != 2 { return 2; }
data.JsonNode scalar; status selected = data.json_at(document, root, 0, out scalar); if !selected.ok { return 3; }
status denied_bytes = data.json_set_string(document, scalar, "long"); if denied_bytes.ok || denied_bytes.code != 2 { return 4; }
usize scalar_kind; status kind = data.json_kind(document, scalar, out scalar_kind); if !kind.ok || scalar_kind != 3 { return 5; }
text wrong; status wrong_type = data.json_string(document, scalar, out wrong); if wrong_type.ok || wrong_type.code != 4 { return 6; }
data.JsonNode unavailable; status wrong_member = data.json_member(document, root, "x", out unavailable); if wrong_member.ok || wrong_member.code != 4 { return 7; }
status wrong_edit = data.json_set_null(document, root); if wrong_edit.ok || wrong_edit.code != 4 { return 8; }
text result; status serialized = data.json_serialize(document, 3, out result); if !serialized.ok || result != "[0]" { return 9; }
data.JsonDocument zero_depth; status shallow = data.json_parse("[]", 32, 4, 0, out zero_depth); if !shallow.ok { return 10; } scope data.json_destroy(zero_depth);
data.JsonNode shallow_root = data.json_root(zero_depth); status depth = data.json_array_append_null(zero_depth, shallow_root); if depth.ok || depth.code != 2 { return 11; }
data.JsonDocument oversized; status bytes = data.json_parse("null", 3, 4, 1, out oversized); if bytes.ok { data.json_destroy(oversized); return 12; } if bytes.code != 2 { return 13; }
io.println("limits atomic");

return 0;
}
