import system.file;
import system.io;
import system.memory;

void cleanup(text path) { file.remove(path); }

i32 main() {
    File output; text path; status created = file.temporary(".", out output, out path);
    if !created.ok { return 1; }
    scope cleanup(path); scope file.close(output);
    Bytes buffer; status allocated = memory.allocate(65536, out buffer);
    if !allocated.ok { return 2; } scope memory.bytes_destroy(buffer); memory.clear(buffer);
    status marked = memory.set_byte(buffer, 0, 65); if !marked.ok { return 3; }
    usize index = 0;
    while index < 272 { status written = file.write_chunk(output, buffer, buffer.length); if !written.ok { return 4; } index = index + 1; }
    status flushed = file.flush(output); if !flushed.ok { return 5; }
    u64 end; status told = file.seek(output, 0, 1, out end);
    if !told.ok { return 6; } if end != 17825792 { return 7; }
    u64 start; status reset = file.seek(output, 0, 0, out start); if !reset.ok { return 8; } if start != 0 { return 9; }
    usize total = 0;
    while true {
        usize received; status read = file.read_chunk(output, buffer, out received); if !read.ok { return 10; }
        if received == 0 { break; }
        u8 first; status found = memory.byte_at(buffer, 0, out first); if !found.ok { return 11; } if first != 65 { return 12; }
        total = total + received;
    }
    if total != 17825792 { return 13; }
    usize eof; status at_end = file.read_chunk(output, buffer, out eof); if !at_end.ok { return 14; } if eof != 0 { return 15; }
    u64 tail; status back = file.seek(output, -1, 2, out tail); if !back.ok { return 16; } if tail != 17825791 { return 17; }
    usize last; status short_read = file.read_chunk(output, buffer, out last); if !short_read.ok { return 18; } if last != 1 { return 19; }
    u64 invalid; status rejected = file.seek(output, -1, 0, out invalid); if rejected.code != 2 { return 20; }
    u64 origin; status bad_origin = file.seek(output, 0, 3, out origin); if bad_origin.code != 2 { return 21; }
    status oversized = file.write_chunk(output, buffer, 65537); if oversized.code != 2 { return 22; }
    status zero = file.write_chunk(output, buffer, 0); if !zero.ok { return 23; }
    io.println("SH39 streaming 17825792 bytes PASS"); return 0;
}
