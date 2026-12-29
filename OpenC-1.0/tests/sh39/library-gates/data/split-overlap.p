import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.TextList first;
status first_split = data.list_split("ababa", "aba", 2, 2, out first); if !first_split.ok { return 1; } scope data.list_destroy(first);
text first_joined; status joined_first = data.list_finish(first, "|", 3, out first_joined); if !joined_first.ok { return 2; } io.println(first_joined);
data.TextList second; status second_split = data.list_split("aaaaa", "aa", 3, 1, out second); if !second_split.ok { return 3; } scope data.list_destroy(second);
text second_joined; status joined_second = data.list_finish(second, "|", 3, out second_joined); if !joined_second.ok { return 4; } io.println(second_joined);
data.TextList prefix; status prefix_split = data.list_split("aaaabaaaab", "aaab", 3, 2, out prefix); if !prefix_split.ok { return 5; } scope data.list_destroy(prefix);
text prefix_joined; status joined_prefix = data.list_finish(prefix, "|", 4, out prefix_joined); if !joined_prefix.ok { return 6; } io.println(prefix_joined);

return 0;
}
