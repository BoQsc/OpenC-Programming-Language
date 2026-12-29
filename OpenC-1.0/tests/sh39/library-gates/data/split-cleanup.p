import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
usize index = 0;
while index < 100 {
data.TextList rejected; status limited = data.list_split("a,b,c", ",", 2, 1048576, out rejected);
if limited.ok { data.list_destroy(rejected); return 1; } if limited.code != 2 { return 2; }
data.TextList fields; status split = data.list_split("x,", ",", 2, 1048576, out fields); if !split.ok { return 3; } scope data.list_destroy(fields);
if data.list_count(fields) != 2 { return 4; }
index = index + 1;
}
text snapshot = "";
{ data.TextList temporary; status split = data.list_split("left:right", ":", 2, 9, out temporary); if !split.ok { return 5; } scope data.list_destroy(temporary);
text item; status selected = data.list_at(temporary, 1, out item); if !selected.ok { return 6; } snapshot = item; }
if snapshot != "right" { return 7; }
io.println("split cleanup bounded");

return 0;
}
