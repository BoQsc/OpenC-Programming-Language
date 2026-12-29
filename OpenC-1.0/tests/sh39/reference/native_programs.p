import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 4 { return 64; }
    text mode = process.argument(3);
    if mode != "sh37-native" && mode != "sh37-script" { return 64; }
    DBuffer report = d_buffer_create(8388608);
    bool passed = sh39_reference_programs37_gate(process.argument(0), process.argument(1), process.argument(2), mode == "sh37-script", report);
    d_buffer_destroy(report);
    if !passed { io.error("Native retained acceptance-program gate FAIL\n"); return 1; }
    io.println("Native retained acceptance-program gate PASS"); return 0;
}
