import system.file;
import system.io;
import system.memory;
import system.text;

void cleanup(text path) {
    text relative; status stripped = text.strip_prefix(path, "./", out relative);
    if stripped.ok { file.remove_tree(".", relative, 64, 1000000); }
}

i32 main() {
    text root; status made = file.temporary_directory(".", out root); if !made.ok { return 1; }
    scope cleanup(root);
    Walk empty; status empty_opened = file.open_walk(root, 0, 1, out empty); if !empty_opened.ok { return 2; }
    WalkEntry empty_entry; status empty_next = file.next_walk(empty, out empty_entry); if empty_next.code != 1 { file.close_walk(empty); return 3; }
    WalkEntry empty_again; status empty_repeat = file.next_walk(empty, out empty_again); if empty_repeat.code != 1 { file.close_walk(empty); return 4; }
    file.close_walk(empty);
    status nested = file.create_directories(root, "nested/deeper"); if !nested.ok { return 5; }
    Walk shallow; status opened = file.open_walk(root, 0, 100, out shallow); if !opened.ok { return 6; }
    WalkEntry first; status found = file.next_walk(shallow, out first); if !found.ok { file.close_walk(shallow); return 7; }
    WalkEntry beyond; status depth = file.next_walk(shallow, out beyond); if depth.code != 2 { file.close_walk(shallow); return 8; }
    WalkEntry again; status terminal = file.next_walk(shallow, out again); if terminal.code != 2 { file.close_walk(shallow); return 9; }
    file.close_walk(shallow);
    Walk bounded; status limited = file.open_walk(root, 8, 1, out bounded); if !limited.ok { return 10; }
    WalkEntry one; status read_one = file.next_walk(bounded, out one); if !read_one.ok { file.close_walk(bounded); return 11; }
    WalkEntry two; status read_two = file.next_walk(bounded, out two); if read_two.code != 2 { file.close_walk(bounded); return 12; }
    file.close_walk(bounded);
    Walk invalid; status excessive = file.open_walk(root, 65, 100, out invalid); if excessive.ok { file.close_walk(invalid); return 13; } if excessive.code != 2 { return 13; }
    status zero_entries = file.remove_tree(root, "nested", 8, 0); if zero_entries.code != 2 { return 14; }
    status double_slash = file.create_directories(root, "a//b"); if double_slash.code != 2 { return 15; }
    status drive = file.create_directories(root, "C:escape"); if drive.code != 2 { return 16; }
    Lines zero_chunk; status bad_chunk = file.open_lines("missing", 0, 1, out zero_chunk); if bad_chunk.ok { file.close_lines(zero_chunk); return 17; } if bad_chunk.code != 2 { return 17; }
    Lines large_line; status bad_limit = file.open_lines("missing", 1, 1048577, out large_line); if bad_limit.ok { file.close_lines(large_line); return 18; } if bad_limit.code != 2 { return 18; }
    File closed = File{handle = null, open = false}; scope file.close(closed);
    Bytes bytes; status allocated = memory.allocate(1, out bytes); if !allocated.ok { return 19; } scope memory.bytes_destroy(bytes);
    usize received; status bad_read = file.read_chunk(closed, bytes, out received); if bad_read.code != 2 { return 20; }
    status bad_write = file.write_chunk(closed, bytes, 1); if bad_write.code != 2 { return 21; }
    u64 position; status bad_seek = file.seek(closed, 0, 0, out position); if bad_seek.code != 2 { return 22; }
    status console_device = file.create_directories(root, "conout$.txt"); if console_device.code != 2 { return 23; }
    status superscript_device = file.create_directories(root, "COM¹.txt"); if superscript_device.code != 2 { return 24; }
    status spaced_device = file.create_directories(root, "NUL .txt"); if spaced_device.code != 2 { return 25; }
    File output; text output_path; status output_opened = file.temporary(root, out output, out output_path); if !output_opened.ok { return 26; }
    scope file.close(output);
    Bytes zero; status zero_allocated = memory.allocate(0, out zero); if !zero_allocated.ok { return 27; } scope memory.bytes_destroy(zero);
    usize zero_received; status zero_read = file.read_chunk(output, zero, out zero_received); if zero_read.code != 2 { return 28; }
    Bytes oversized; status big_allocated = memory.allocate(1048577, out oversized); if !big_allocated.ok { return 29; } scope memory.bytes_destroy(oversized);
    usize big_received; status big_read = file.read_chunk(output, oversized, out big_received); if big_read.code != 2 { return 30; }
    status big_write = file.write_chunk(output, oversized, oversized.length); if big_write.code != 2 { return 31; }
    io.println("SH39 limits/empty/terminal-state PASS"); return 0;
}
