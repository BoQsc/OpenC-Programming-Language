import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
text[7] sources = {"x","a,b,c","ab,cd","","x","x","a"};
text[7] delimiters = {"",",",",",",",",",",",","};
usize[7] items = {1,2,2,0,4097,1,1}; usize[7] limits = {1,3,3,0,1,1048577,0}; usize index = 0;
while index < 7 {
data.TextList rejected; status split = data.list_split(sources[index], delimiters[index], items[index], limits[index], out rejected);
if split.ok { data.list_destroy(rejected); return 1; }
if index == 0 { if split.code != 3 { return 2; } } else if split.code != 2 { return 2; }
index = index + 1;
}
data.TextList empty; status empties = data.list_split(",,", ",", 3, 0, out empty); if !empties.ok { return 3; } scope data.list_destroy(empty);
if data.list_count(empty) != 3 { return 4; }
data.TextList maximum; status max_limits = data.list_split("x", ",", 4096, 1048576, out maximum); if !max_limits.ok { return 5; } scope data.list_destroy(maximum);
text large = "x"; index = 0; while index < 20 { large = text.concat(large, large); index = index + 1; }
text excessive = text.concat(large, "x");
data.TextList too_long; status source_limit = data.list_split(excessive, ",", 1, 1, out too_long);
if source_limit.ok { data.list_destroy(too_long); return 6; } if source_limit.code != 2 { return 7; }
data.TextList long_delimiter; status delimiter_limit = data.list_split("", excessive, 1, 0, out long_delimiter);
if delimiter_limit.ok { data.list_destroy(long_delimiter); return 8; } if delimiter_limit.code != 2 { return 9; }
io.println("split limits preserved");

return 0;
}
