import system.io;
import system.memory;
import system.text;
import system.path;

i32 main() {
    io.print(text.starts_with("prefix🙂", "prefix")); io.print(" ");
    io.print(text.starts_with("abc", "z")); io.print(" ");
    io.print(text.ends_with("🙂.p", ".p")); io.print(" ");
    io.print(text.ends_with("abc", "z")); io.println("");
    text part; status selected = text.slice_bytes("A🙂B", 1, 5, out part);
    if !selected.ok { return 1; } io.println(part);
    text prefix; status first = text.strip_prefix("pre世界", "pre", out prefix);
    if !first.ok { return 2; } io.println(prefix);
    text suffix; status last = text.strip_suffix("世界.txt", ".txt", out suffix);
    if !last.ok { return 3; } io.println(suffix);
    text replaced; status changed = text.replace_all("A🙂A", "A", "世", 64, out replaced);
    if !changed.ok { return 4; } io.println(replaced);
    path.PathParts parts; status parsed = path.parts("folder/a.test.p", out parts);
    if !parsed.ok { return 5; }
    io.print(parts.directory); io.print("|"); io.print(parts.filename); io.print("|");
    io.print(parts.stem); io.print("|"); io.println(parts.extension);
    memory.Bytes native_name;
    status native_ready = path.native("C:/openc/a/../native.p", out native_name);
    if !native_ready.ok { return 6; }
    scope memory.bytes_destroy(native_name);
    text native_text; status native_decoded = text.decode_utf16(native_name, true, out native_text);
    if !native_decoded.ok { return 7; }
    io.print(native_text == "\\\\?\\C:\\openc\\native.p"); io.print(" ");
    memory.Bytes rejected_name; status native_rejected = path.native("C:relative", out rejected_name);
    if native_rejected.ok { scope memory.bytes_destroy(rejected_name); return 8; }
    io.print(native_rejected.code); io.println("");
    return 0;
}
