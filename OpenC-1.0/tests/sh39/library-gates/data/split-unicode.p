import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.TextList fields;
status split = data.list_split("🙂世界🙂🙂end🙂", "🙂", 5, 9, out fields); if !split.ok { return 1; } scope data.list_destroy(fields);
text joined; status combined = data.list_finish(fields, "|", 32, out joined); if !combined.ok { return 2; } io.println(joined);
data.TextList multi; status multi_split = data.list_split("one世界two世界", "世界", 3, 6, out multi); if !multi_split.ok { return 3; } scope data.list_destroy(multi);
text words; status combined_words = data.list_finish(multi, "|", 16, out words); if !combined_words.ok { return 4; } io.println(words);
memory.Bytes bytes; status allocated = memory.allocate(4, out bytes); if !allocated.ok { return 5; } scope memory.bytes_destroy(bytes);
u8[4] contents = {97,0,98,0}; usize index = 0;
while index < 4 { status stored = memory.set_byte(bytes, index, contents[index]); if !stored.ok { return 6; } index = index + 1; }
text source; status decoded = text.decode_utf8(bytes, out source); if !decoded.ok { return 7; }
text delimiter; status sliced = text.slice(source, 1, 2, out delimiter); if !sliced.ok { return 8; }
data.TextList zero; status zero_split = data.list_split(source, delimiter, 3, 2, out zero); if !zero_split.ok { return 9; } scope data.list_destroy(zero);
text zero_joined; status combined_zero = data.list_finish(zero, "|", 4, out zero_joined); if !combined_zero.ok { return 10; } io.println(zero_joined);

return 0;
}
