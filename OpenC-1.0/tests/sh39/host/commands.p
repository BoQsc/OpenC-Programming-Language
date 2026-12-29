import system.io;
import system.process;

i32 main() {
    if process.argument_count() < 2 { return 64; }
    unsafe {
        if process.argument(1) == "host" || process.argument(1) == "measure" { return sh39_host_command(); }
        if process.argument(1) == "audit" { return sh39_audit_command(); }
    }
    return 64;
}
