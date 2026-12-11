import system.binary;
import system.io;
import system.memory;
import system.process;
import system.text;

status forward_stream(ref const Bytes buffer, bool diagnostic) {
    status written = io.write_chunk(buffer, buffer.length, diagnostic);
    if written.ok { return written; }
    if written.code != 4 { return written; }
    text value; status decoded = text.decode_utf8(buffer, out value); if !decoded.ok { return decoded; }
    if diagnostic { io.error(value); } else { io.print(value); }
    return status{code = 0};
}

i32 inspect_file(text path) {
    Image image; status loaded = binary.load(path, out image);
    if !loaded.ok { io.error("Could not inspect AMD64 PE/COFF file\n"); return 3; }
    scope binary.close(image);
    Header header = binary.header(image);
    if header.format == 2 { io.println("format=PE32+"); } else { io.println("format=COFF"); }
    io.print("machine="); io.print(header.machine); io.println("");
    io.print("sections="); io.print(header.sections); io.println("");
    io.print("imports="); io.print(header.import_libraries); io.println("");
    io.print("exports="); io.print(header.exports); io.println("");
    usize index = 0;
    while index < header.sections {
        Section section; status found = binary.section(image, index, out section); if !found.ok { return 3; }
        io.print("section="); io.print(section.name); io.print(" bytes="); io.print(section.file_bytes); io.println("");
        index = index + 1;
    }
    index = 0;
    while index < header.import_libraries {
        text library; status found = binary.import_library(image, index, out library); if !found.ok { return 3; }
        io.print("library="); io.println(library); index = index + 1;
    }
    return 0;
}

i32 launch(text program, text argument) {
    text[1] arguments = {argument}; text[1] environment = {""};
    i32 code; Bytes output; Bytes errors;
    status executed = process.execute(program, arguments, "", environment[0..0], 5000, 1048576, out code, out output, out errors);
    if !executed.ok { io.error("Supervised execution failed\n"); return 4; }
    scope memory.bytes_destroy(output); scope memory.bytes_destroy(errors);
    status printed = forward_stream(output, false); if !printed.ok { return 4; }
    status diagnosed = forward_stream(errors, true); if !diagnosed.ok { return 4; }
    return code;
}

i32 main() {
    usize count = process.argument_count();
    if count == 2 && process.argument(0) == "inspect" { return inspect_file(process.argument(1)); }
    if count == 3 && process.argument(0) == "run" { return launch(process.argument(1), process.argument(2)); }
    io.error("usage: binary-tool inspect PATH | run PROGRAM ARGUMENT\n"); return 2;
}
