import system.binary;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
i32 binary_cleanup_once(text path) {
Image image; status loaded = binary.load(path, out image); if !loaded.ok { return 1; } scope binary.close(image);
Header header = binary.header(image); if header.sections != 1 { return 2; }
return 0;
}

i32 main() {
Bytes bytes; status read = file.read_bytes(process.argument(0), out bytes); if !read.ok { return 1; }
Image image; status inspected = binary.inspect(bytes, out image); if !inspected.ok { memory.bytes_destroy(bytes); return 2; }
memory.bytes_destroy(bytes); scope binary.close(image);
Header header = binary.header(image); if header.format != 3 || header.sections != 1 { return 3; }
Section section; status found = binary.section(image, 0, out section); if !found.ok { return 4; } io.println(section.name);
usize offset; status rejected = binary.rva_offset(image, 0, 1, out offset); if rejected.code != 4 { return 5; }
text library; status absent = binary.import_library(image, 0, out library); if absent.code != 1 { return 6; }
return 0;
}
