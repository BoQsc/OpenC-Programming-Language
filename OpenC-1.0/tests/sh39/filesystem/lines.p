import system.file;
import system.io;
import system.memory;

void cleanup(text path) { file.remove(path); }

i32 read_fixture(text path) {
    Lines lines; status opened = file.open_lines(path, 1, 6, out lines); if !opened.ok { return 3; }
    scope file.close_lines(lines);
    text first; status read_first = file.next_line(lines, out first); if !read_first.ok { return 4; } if first != "世界" { return 5; }
    text blank; status read_blank = file.next_line(lines, out blank); if !read_blank.ok { return 6; } if blank != "" { return 7; }
    text last; status read_last = file.next_line(lines, out last); if !read_last.ok { return 8; } if last != "tail\r" { return 9; }
    text eof; status ended = file.next_line(lines, out eof); if ended.code != 1 { return 10; }
    text again; status repeated = file.next_line(lines, out again); if repeated.code != 1 { return 11; }
    if first != "世界" || last != "tail\r" { return 27; }
    return 0;
}

i32 check_limit(text path) {
    Lines limited; status opened = file.open_lines(path, 2, 5, out limited); if !opened.ok { return 12; }
    scope file.close_lines(limited);
    text too_long; status rejected = file.next_line(limited, out too_long); if rejected.code != 2 { return 13; }
    text terminal; status stopped = file.next_line(limited, out terminal); if stopped.code != 2 { return 14; }
    return 0;
}

i32 write_invalid(text path, bool newline) {
    File output; status opened = file.open_write(path, true, out output); if !opened.ok { return 15; }
    scope file.close(output);
    Bytes bytes; status allocated = memory.allocate(2, out bytes); if !allocated.ok { return 16; }
    scope memory.bytes_destroy(bytes);
    status first = memory.set_byte(bytes, 0, 195); if !first.ok { return 17; }
    status second = memory.set_byte(bytes, 1, 10); if !second.ok { return 18; }
    usize count = 1; if newline { count = 2; }
    status written = file.write_chunk(output, bytes, count); if !written.ok { return 19; }
    status flushed = file.flush(output); if !flushed.ok { return 20; } return 0;
}

i32 reject_invalid(text path) {
    Lines lines; status opened = file.open_lines(path, 1, 8, out lines); if !opened.ok { return 21; }
    scope file.close_lines(lines);
    text invalid; status rejected = file.next_line(lines, out invalid); if rejected.code != 3 { return 22; }
    text terminal; status stopped = file.next_line(lines, out terminal); if stopped.code != 2 { return 23; }
    return 0;
}

i32 main() {
    File temporary; text path; status created = file.temporary(".", out temporary, out path); if !created.ok { return 1; }
    file.close(temporary); scope cleanup(path);
    status written = file.write_text(path, "世界\r\n\ntail\r"); if !written.ok { return 2; }
    i32 checked = read_fixture(path); if checked != 0 { return checked; }
    i32 limited = check_limit(path); if limited != 0 { return limited; }
    i32 invalid_line = write_invalid(path, true); if invalid_line != 0 { return invalid_line; }
    i32 rejected_line = reject_invalid(path); if rejected_line != 0 { return rejected_line; }
    i32 truncated = write_invalid(path, false); if truncated != 0 { return truncated; }
    i32 rejected_eof = reject_invalid(path); if rejected_eof != 0 { return rejected_eof; }
    status emptied = file.write_text(path, ""); if !emptied.ok { return 24; }
    Lines empty; status opened = file.open_lines(path, 1, 0, out empty); if !opened.ok { return 25; }
    scope file.close_lines(empty);
    text eof; status ended = file.next_line(empty, out eof); if ended.code != 1 { return 26; }
    io.println("SH39 incremental UTF8 lines PASS"); return 0;
}
