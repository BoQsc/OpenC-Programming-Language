import system.archive;
import system.io;
import system.memory;
import system.text;

i32 main() {
    archive.Writer writer; status created = archive.create(1024, 1, out writer); if !created.ok { return 1; } scope archive.destroy_writer(writer);
    memory.Bytes data; status encoded = text.encode_utf8("payload", out data); if !encoded.ok { return 2; } scope memory.bytes_destroy(data);
    status added = archive.add(writer, "safe.txt", data); if !added.ok { return 3; }
    memory.Bytes zip; status finished = archive.finish(writer, out zip); if !finished.ok { return 4; } scope memory.bytes_destroy(zip);
    usize full = zip.length; usize length = 0;
    while length < full {
        zip.length = length; archive.Archive broken; status opened = archive.open_bytes(zip, out broken);
        if opened.ok { archive.close(broken); return 5; } length = length + 1;
    }
    zip.length = full;
    usize[14] offsets = {0, 4, 6, 8, 12, 14, 18, 22, 26, 28, 30, 38, 45, 70};
    usize index = 0;
    while index < offsets.length {
        u8 original; status read = memory.byte_at(zip, offsets[index], out original); if !read.ok { return 6; }
        status changed = memory.set_byte(zip, offsets[index], original ^ 1); if !changed.ok { return 7; }
        archive.Archive broken; status opened = archive.open_bytes(zip, out broken); if opened.ok { archive.close(broken); return 8; }
        status restored = memory.set_byte(zip, offsets[index], original); if !restored.ok { return 9; } index = index + 1;
    }
    io.println("stored-zip-reject-ok"); return 0;
}
