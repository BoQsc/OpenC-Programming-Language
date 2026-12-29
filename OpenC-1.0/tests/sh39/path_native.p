import system.io;
import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

bool rejects_native(text value) {
    memory.Bytes encoded; status converted = path.native(value, out encoded);
    if converted.ok { memory.bytes_destroy(encoded); return false; } return true;
}

i32 main() {
    if process.argument_count() != 1 { return 64; }
    text root = process.argument(0);
    text component = "long-path-abcdefghijklmnopqrstuvwxyz-0123456789-abcdefghijklmnopqrstuvwxyz";
    text relative = text.concat(text.concat(text.concat(component, "/"), component), text.concat(text.concat("/", component), "/世界🙂"));
    status created = file.create_directories(root, relative); if !created.ok { io.println("create failed"); return 1; }
    text directory = text.concat(text.concat(root, "/"), relative);
    text filename = text.concat(directory, "/sample.p");
    if text.byte_length(filename) < 280 { return 2; }
    memory.Bytes native_name; status native_status = path.native(filename, out native_name); if !native_status.ok { return 3; }
    scope memory.bytes_destroy(native_name);
    text decoded; status decoded_status = text.decode_utf16(native_name, true, out decoded);
    if !decoded_status.ok || !text.starts_with(decoded, "\\\\?\\") { return 4; }
    status written = file.write_text(filename, "Hello, 世界🙂\n"); if !written.ok { io.println("write failed"); return 5; }
    text content; status read = file.read_text(filename, out content); if !read.ok || content != "Hello, 世界🙂\n" { io.println("read failed"); return 6; }
    file.Directory listing; status opened = file.open_directory(directory, out listing); if !opened.ok { return 7; }
    file.DirectoryEntry entry; status next = file.next_entry(listing, out entry); bool found = next.ok && entry.name == "sample.p";
    file.close_directory(listing); if !found { return 8; }
    text renamed = text.concat(directory, "/renamed.p"); status moved = file.rename(filename, renamed, false); if !moved.ok { return 9; }
    memory.Bytes bytes; status loaded = file.read_bytes(renamed, out bytes); if !loaded.ok { return 10; }
    scope memory.bytes_destroy(bytes); if bytes.length != text.byte_length(content) { return 11; }
    file.Lines lines; status lines_opened = file.open_lines(renamed, 64, 128, out lines); if !lines_opened.ok { return 12; }
    text line; status line_read = file.next_line(lines, out line); bool line_correct = line_read.ok && line == "Hello, 世界🙂";
    file.close_lines(lines); if !line_correct { return 17; }
    status removed = file.remove(renamed); if !removed.ok { return 13; }
    memory.Bytes empty_name; status empty = path.native("", out empty_name); if empty.ok { memory.bytes_destroy(empty_name); return 14; }
    memory.Bytes network_name; status network = path.native("\\\\server\\share\\a\\..\\b", out network_name); if !network.ok { return 15; }
    scope memory.bytes_destroy(network_name); text network_text; status network_decoded = text.decode_utf16(network_name, true, out network_text);
    if !network_decoded.ok || network_text != "\\\\?\\UNC\\server\\share\\b" { return 16; }
    if !rejects_native("\\\\.\\COM1") || !rejects_native("C:relative") || !rejects_native("a\0b") { return 18; }
    memory.Bytes invalid; status invalid_allocated = memory.allocate(2, out invalid); if !invalid_allocated.ok { return 19; }
    scope memory.bytes_destroy(invalid); unsafe { *invalid.data = cast(byte, 192); *(invalid.data + 1) = cast(byte, 175); }
    if !rejects_native(text.from_utf8(invalid.data, invalid.length)) { return 20; }
    io.println("native path, long Unicode file, directory, rename, read and cleanup passed"); return 0;
}
