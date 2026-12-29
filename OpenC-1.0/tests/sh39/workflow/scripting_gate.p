import system.io;
import system.process;

unsafe i32 sh39_scripting_fixture_main() {
    if process.argument_count() != 3 { return 64; }
    DBuffer report = d_buffer_create(16777216);
    bool passed = sh39_scripting_gate(process.argument(0), process.argument(1), process.argument(2), report);
    d_buffer_destroy(report);
    if passed { io.println("sh39-scripting-173-ok"); return 0; }
    return 1;
}
