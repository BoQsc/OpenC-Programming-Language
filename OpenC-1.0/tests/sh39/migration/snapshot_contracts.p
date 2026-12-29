import system.io;
import system.memory;
import system.process;

unsafe i32 main() {
    if !sh39_migration_relative("source/main.p") || !sh39_migration_relative("source/世界.p") { return 1; }
    text[12] invalid = {"", "../source.p", "source/../x.p", "source//x.p", "source/./x.p", "C:/x.p", "/x.p", "source/x:stream", "source/CON.p", "source/aux", "build-output/x.p", "Build-Output/x.p"};
    usize index = 0; while index < 12 { if sh39_migration_relative(invalid[index]) { return 2; } index = index + 1; }
    if process.argument_count() == 2 {
        DBuffer bindings = d_buffer_create(1048576); ptr byte owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(owner); usize sources = 0;
        if !sh39_migration_snapshot(process.argument(0), process.argument(1), bindings, sources) || sources < 500 || !sh39_migration_bindings_unchanged(d_buffer_text(bindings)) { return 3; }
        io.print("source snapshot PASS registered-units="); io.println(sources);
    } else if process.argument_count() != 0 { return 64; }
    io.println("migration source-path contracts PASS 14 checks"); return 0;
}
