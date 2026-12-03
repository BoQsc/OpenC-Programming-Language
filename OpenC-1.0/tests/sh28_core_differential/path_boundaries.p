import system.path;
import system.memory;
import system.text;
import system.io;

i32 main() {
    memory.Bytes bytes;
    status joined = path.join("alpha", "beta", out bytes);
    if !joined.ok { return 1; }
    text value;
    status decoded = text.decode_utf8(bytes, out value);
    memory.bytes_destroy(bytes);
    if !decoded.ok { return 2; }
    if !text.equal(path.normalize(value), "alpha/beta") { return 3; }
    if !text.equal(path.normalize(""), ".") { return 4; }
    if !text.equal(path.normalize("alpha/./beta/../gamma"), "alpha/gamma") { return 5; }
    if !text.equal(path.normalize("../../alpha/../beta"), "../../beta") { return 6; }
    if !text.equal(path.normalize("C:\\alpha\\..\\beta"), "C:/beta") { return 7; }
    if !text.equal(path.normalize("/../../alpha"), "/alpha") { return 8; }
    if path.is_absolute("alpha/beta") { return 9; }
    if !path.is_absolute("C:\\alpha") { return 10; }
    io.println("path-boundaries-ok");
    return 0;
}
