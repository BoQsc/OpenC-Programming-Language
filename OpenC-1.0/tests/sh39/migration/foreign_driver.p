import system.io;
import system.memory;
import system.process;

unsafe i32 main() {
    if process.argument_count() == 5 && process.argument(0) == "tool" && process.argument(1) == "migration-isolation-probe" { return sh39_migration_isolation_probe_command(); }
    if process.argument_count() != 4 { return 64; }
    DBuffer report = d_buffer_create(8388608); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    bool passed = sh39_migration_gate(process.argument(0), process.argument(1), process.argument(2), process.argument(3), report);
    if passed { io.println("migration gate PASS"); return 0; } io.println("migration gate FAIL/BLOCKED"); return 1;
}
