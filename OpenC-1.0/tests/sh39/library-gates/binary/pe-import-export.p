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
Image image; status loaded = binary.load(process.argument(0), out image); if !loaded.ok { io.print(loaded.code); return 1; } scope binary.close(image);
Header header = binary.header(image); if header.format != 2 || header.machine != 34404 || header.sections != 1 || header.import_libraries != 1 || header.exports != 2 { return 2; }
Section section; status section_read = binary.section(image, 0, out section); if !section_read.ok || section.name != ".rdata" || section.file_bytes != 1536 { return 3; }
usize raw; status mapped = binary.rva_offset(image, 4352, 20, out raw); if !mapped.ok || raw != 768 { return 4; }
usize invalid; status rejected = binary.rva_offset(image, 4294967295, 16, out invalid); if rejected.code != 3 { return 5; }
text library; status library_read = binary.import_library(image, 0, out library); if !library_read.ok { return 6; } io.println(library);
Import named; status imported = binary.import_symbol(image, 0, 0, out named); if !imported.ok || named.by_ordinal { return 7; } io.println(named.name);
Import ordinal; status ordinal_read = binary.import_symbol(image, 0, 1, out ordinal); if !ordinal_read.ok || !ordinal.by_ordinal || ordinal.ordinal != 17 { return 8; } io.print(ordinal.ordinal); io.println("");
Import absent; status finished = binary.import_symbol(image, 0, 2, out absent); if finished.code != 1 { return 9; }
Import far; status beyond = binary.import_symbol(image, 0, 3000, out far); if beyond.code != 1 { return 10; }
Export exported; status export_read = binary.export_symbol(image, 0, out exported); if !export_read.ok || exported.ordinal != 7 || !exported.present || exported.forwarder != "" { return 11; } io.println(exported.name);
Export forwarded; status forward_read = binary.export_symbol(image, 1, out forwarded); if !forward_read.ok || forwarded.ordinal != 8 { return 12; } io.println(forwarded.forwarder);
Export no_export; status end = binary.export_symbol(image, 2, out no_export); if end.code != 1 { return 13; }
Section no_section; status missing = binary.section(image, 1, out no_section); if missing.code != 1 { return 14; }
return 0;
}
