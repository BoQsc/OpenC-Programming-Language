import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() >= 2 && process.argument(1) == "network-actor" { return sh39_network_actor(); }
    if process.argument_count() != 3 { return 64; }
    DBuffer report = d_buffer_create(16777216); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    bool passed = sh39_network_gate(process.argument(0), process.argument(1), process.argument(2), "sh38-network", report);
    io.print(d_buffer_text(report)); if passed { return 0; } return 1;
}
