import system.archive;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

i32 main() {
    memory.Bytes payload; status encoded = text.encode_utf8("123456789", out payload); if !encoded.ok { return 1; } scope memory.bytes_destroy(payload);
    u32 crc; status checked = archive.crc32(payload, out crc); if !checked.ok || crc != 3421780262 { return 2; }
    if archive.safe_name("../evil") || archive.safe_name("a/../evil") || archive.safe_name("/root") ||
        archive.safe_name("a\\b") || archive.safe_name("a:b") || archive.safe_name("a//b") || archive.safe_name("a/./b") || archive.safe_name("a/") { return 3; }
    archive.Writer writer; status created = archive.create(4096, 4, out writer); if !created.ok { return 4; } scope archive.destroy_writer(writer);
    status added = archive.add(writer, "a.txt", payload); if !added.ok { return 5; }
    status duplicate = archive.add(writer, "a.txt", payload); if duplicate.ok { return 6; }
    status unsorted = archive.add(writer, "0.txt", payload); if unsorted.ok { return 7; }
    status traversal = archive.add(writer, "../escape", payload); if traversal.ok { return 8; }
    memory.Bytes empty; status empty_allocated = memory.allocate(0, out empty); if !empty_allocated.ok { return 9; } scope memory.bytes_destroy(empty);
    status second = archive.add(writer, "b/empty", empty); if !second.ok { return 10; }
    memory.Bytes zip; status finished = archive.finish(writer, out zip); if !finished.ok { return 11; } scope memory.bytes_destroy(zip);
    memory.Bytes invalid_finish; status twice = archive.finish(writer, out invalid_finish); if twice.ok { memory.bytes_destroy(invalid_finish); return 12; }
    archive.Archive opened; status read = archive.open_bytes(zip, out opened); if !read.ok { return 13; } scope archive.close(opened); if opened.entries != 2 { return 13; }
    archive.Entry entry; status listed = archive.entry(opened, 0, out entry); if !listed.ok || entry.name != "a.txt" || entry.size != 9 || entry.crc32 != crc { return 14; }
    memory.Bytes extracted; status extracted_status = archive.extract(opened, 0, out extracted); if !extracted_status.ok { return 15; } scope memory.bytes_destroy(extracted);
    text decoded; status decode = text.decode_utf8(extracted, out decoded); if !decode.ok || decoded != "123456789" { return 16; }
    archive.Writer repeat; status recreated = archive.create(4096, 4, out repeat); if !recreated.ok { return 17; } scope archive.destroy_writer(repeat);
    status first_repeat = archive.add(repeat, "a.txt", payload); status second_repeat = archive.add(repeat, "b/empty", empty); if !first_repeat.ok || !second_repeat.ok { return 18; }
    memory.Bytes same; status repeated = archive.finish(repeat, out same); if !repeated.ok { return 19; } scope memory.bytes_destroy(same); if same.length != zip.length { return 19; }
    usize index = 0;
    while index < zip.length { u8 left; u8 right; status left_read = memory.byte_at(zip, index, out left); status right_read = memory.byte_at(same, index, out right); if !left_read.ok || !right_read.ok || left != right { return 20; } index = index + 1; }
    if process.argument_count() != 0 {
        unsafe { status saved = file.write_bytes(process.argument(0), zip.data, zip.length); if !saved.ok { return 21; } }
        archive.Archive disk; status loaded = archive.open(process.argument(0), out disk); if !loaded.ok { return 28; } scope archive.close(disk); if disk.entries != 2 { return 28; }
    }
    status corrupt = memory.set_byte(zip, 35, 0); if !corrupt.ok { return 22; }
    archive.Archive bad; status accepted = archive.open_bytes(zip, out bad); if accepted.ok { archive.close(bad); return 23; }
    archive.Writer tiny; status tiny_created = archive.create(22, 1, out tiny); if !tiny_created.ok { return 24; } scope archive.destroy_writer(tiny);
    status overflow = archive.add(tiny, "a", payload); if overflow.ok || overflow.code != 5 { return 25; }
    memory.Bytes empty_zip; status empty_finished = archive.finish(tiny, out empty_zip); if !empty_finished.ok { return 26; } scope memory.bytes_destroy(empty_zip); if empty_zip.length != 22 { return 26; }
    archive.Archive empty_archive; status empty_opened = archive.open_bytes(empty_zip, out empty_archive); if !empty_opened.ok { return 27; } scope archive.close(empty_archive); if empty_archive.entries != 0 { return 27; }
    io.println("stored-zip-ok"); return 0;
}
