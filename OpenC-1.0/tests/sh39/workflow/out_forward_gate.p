import system.io;
import system.process;

unsafe i32 sh39_out_forward_fixture_main() {
    if process.argument_count() != 3 { return 64; }
    DBuffer report = d_buffer_create(2097152);
    bool passed = sh39_out_forward_gate(process.argument(0), process.argument(1), process.argument(2), report);
    d_buffer_destroy(report);
    if passed { io.println("sh39-out-forward-13-ok"); return 0; }
    return 1;
}
