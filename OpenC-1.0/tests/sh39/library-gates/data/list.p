import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.TextList list;
status created = data.text_list(3, 32, out list); if !created.ok { return 1; } scope data.list_destroy(list);
status first = data.list_append(list, ""); if !first.ok { return 2; }
status second = data.list_append(list, "世界"); if !second.ok { return 3; }
status third = data.list_append(list, "🙂"); if !third.ok { return 4; }
text value; status selected = data.list_at(list, 1, out value); if !selected.ok { return 5; } io.println(value);
text joined; status finished = data.list_finish(list, "|", 32, out joined); if !finished.ok { return 6; } io.println(joined);
status excessive = data.list_append(list, "x"); if excessive.ok { return 7; }
text absent; status invalid = data.list_at(list, 3, out absent); if invalid.ok { return 8; }
text limited; status too_small = data.list_finish(list, "|", 2, out limited); if too_small.ok { return 9; }
if data.list_count(list) != 3 { return 10; }

return 0;
}
