import system.io;
import system.memory;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    DBuffer report = d_buffer_create(4194304); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    bool passed = sh39_migration_filesystem(process.argument(0), process.argument(1), process.argument(2), report);
    if passed { io.println("migration filesystem PASS"); return 0; } io.println("migration filesystem FAIL/BLOCKED"); return 1;
}
