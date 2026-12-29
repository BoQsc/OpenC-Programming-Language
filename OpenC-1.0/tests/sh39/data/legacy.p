import system.data;
import system.io;

i32 main() {
    data.TextList list;
    status created = data.text_list(2, 16, out list);
    if !created.ok { return 1; }
    scope data.list_destroy(list);
    status first = data.list_append(list, "世界");
    if !first.ok { return 2; }
    text snapshot;
    status selected = data.list_at(list, 0, out snapshot);
    if !selected.ok { return 3; }
    status second = data.list_append(list, "🙂");
    if !second.ok { return 4; }
    status full = data.list_append(list, "");
    if full.ok || full.code != 2 || snapshot != "世界" { return 5; }
    text joined;
    status finished = data.list_finish(list, "|", 16, out joined);
    if !finished.ok { return 6; }
    if joined != "世界|🙂" { return 7; }
    io.println(joined);
    data.TextList too_large;
    status denied = data.text_list(4097, 16, out too_large);
    if denied.ok { data.list_destroy(too_large); return 8; }
    data.JsonDocument duplicate;
    status duplicate_parsed = data.json_parse("{\"x\":1,\"x\":2}", 64, 8, 4, out duplicate);
    if duplicate_parsed.ok { data.json_destroy(duplicate); return 9; }
    if duplicate_parsed.code != 7 { return 10; }
    data.JsonDocument document;
    status parsed = data.json_parse("{\"n\":1.00,\"a\":[false,null]}", 128, 8, 4, out document);
    if !parsed.ok { return 11; }
    scope data.json_destroy(document);
    data.JsonNode old = data.json_root(document);
    data.JsonNode number;
    status found = data.json_member(document, old, "n", out number);
    if !found.ok { return 12; }
    status changed = data.json_set_number(document, number, "-0.1E+02");
    if !changed.ok { return 13; }
    usize kind;
    status stale = data.json_kind(document, old, out kind);
    if stale.ok || stale.code != 5 { return 14; }
    text output;
    status serialized = data.json_serialize(document, 128, out output);
    if !serialized.ok { return 15; }
    io.println(output);
    io.println("legacy list bounds, snapshots, duplicate keys and stale nodes preserved");
    return 0;
}
