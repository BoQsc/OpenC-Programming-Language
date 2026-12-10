import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
io.println(text.trim("  世界🙂  "));
io.println(text.concat("世界", "🙂"));
text part; status selected = text.slice("A🙂B", 1, 2, out part); if !selected.ok { return 1; } io.println(part);
usize offset; status found = text.find("A🙂B", "B", 0, out offset); if !found.ok { return 2; } io.print(offset); io.println("");
usize absent; status missing = text.find("hello", "z", 0, out absent); io.print(missing.code); io.println("");
Bytes wide; status encoded = text.encode_utf16("A🙂世界", true, out wide); if !encoded.ok { return 3; } scope memory.bytes_destroy(wide);
text decoded; status converted = text.decode_utf16(wide, true, out decoded); if !converted.ok { return 4; } io.println(decoded);
return 0;
}
