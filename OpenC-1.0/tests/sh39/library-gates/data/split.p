import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.TextList fields;
status split = data.list_split(",a,,b,", ",", 5, 2, out fields); if !split.ok { return 1; } scope data.list_destroy(fields);
if data.list_count(fields) != 5 { return 2; }
text joined; status combined = data.list_finish(fields, "|", 6, out joined); if !combined.ok { return 3; } io.println(joined);
data.TextList empty; status empty_split = data.list_split("", ",", 1, 0, out empty); if !empty_split.ok { return 4; } scope data.list_destroy(empty);
text only; status selected = data.list_at(empty, 0, out only); if !selected.ok { return 5; }
if data.list_count(empty) != 1 || only != "" { return 6; }
data.TextList absent; status no_match = data.list_split("plain", "longer delimiter", 1, 5, out absent); if !no_match.ok { return 7; } scope data.list_destroy(absent);
text original; status first = data.list_at(absent, 0, out original); if !first.ok { return 8; } if original != "plain" { return 9; }
data.TextList literal; status literal_split = data.list_split("a.b.", ".", 3, 2, out literal); if !literal_split.ok { return 10; } scope data.list_destroy(literal);
text dots; status dotted = data.list_finish(literal, "|", 4, out dots); if !dotted.ok { return 11; } io.println(dots);

return 0;
}
