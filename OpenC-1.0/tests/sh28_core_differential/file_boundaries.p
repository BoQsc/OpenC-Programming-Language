import system.file;
import system.memory;
import system.text;
import system.io;

i32 main() {
    file.File missing;
    status absent = file.open_read("missing/input.bin", out missing);
    if absent.ok { file.close(missing); return 1; }
    file.File output;
    status opened = file.open_write("append.txt", true, out output);
    if !opened.ok { return 2; }
    status first = file.write_all(output, "A");
    file.close(output);
    if !first.ok { return 3; }
    file.File append;
    status reopened = file.open_write("append.txt", false, out append);
    if !reopened.ok { return 4; }
    status second = file.write_all(append, "🙂");
    status flushed = file.flush(append);
    file.close(append);
    if !second.ok || !flushed.ok { return 5; }
    text value;
    status read = file.read_text("append.txt", out value);
    if !read.ok { return 6; }
    if !text.equal(value, "A🙂") { return 7; }
    status emptied = file.write_text("empty.txt", "");
    if !emptied.ok { return 8; }
    memory.Bytes empty;
    status loaded = file.read_bytes("empty.txt", out empty);
    if !loaded.ok { return 9; }
    usize count = empty.length;
    memory.bytes_destroy(empty);
    if count != 0 { return 10; }
    io.println("file-boundaries-ok");
    return 0;
}
