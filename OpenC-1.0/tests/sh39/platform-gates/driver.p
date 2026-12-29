import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() == 1 && process.argument(0) == "parser-selftest" {
        if sh39_platform_parser_selftest() { io.println("platform parser selftest PASS"); return 0; } return 1;
    }
    if process.argument_count() != 4 { return 64; }
    DBuffer report = d_buffer_create(20971520); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    bool passed = sh39_platform_gate(process.argument(1), process.argument(2), process.argument(3), process.argument(0), report);
    io.print(d_buffer_text(report)); if passed { return 0; } return 1;
}
