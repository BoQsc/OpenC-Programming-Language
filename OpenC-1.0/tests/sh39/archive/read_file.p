import system.archive;
import system.io;
import system.process;

i32 main() {
    if process.argument_count() != 1 { return 64; }
    archive.Archive image; status opened = archive.open(process.argument(0), out image);
    if opened.ok { archive.close(image); return 1; }
    if opened.code != 2 { return 2; }
    io.println("stored-zip-file-reject-ok"); return 0;
}
