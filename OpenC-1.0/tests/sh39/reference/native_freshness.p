import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    DBuffer report = d_buffer_create(8388608);
    bool passed = sh39_reference_freshness_gate(process.argument(0), process.argument(1), process.argument(2), report);
    d_buffer_destroy(report);
    if !passed { io.error("Native full generator freshness gate FAIL\n"); return 1; }
    io.println("Native full generator freshness gate PASS"); return 0;
}
