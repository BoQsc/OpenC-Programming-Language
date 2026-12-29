import system.io;
import system.process;

unsafe i32 main() {
    if !sh39_content_gate_rng_test() || !sh39_content_gate_set_test() || !sh39_content_gate_pe_test() { io.error("content gate RNG/set/PE-policy tests failed\n"); return 1; }
    Sh39ContentGate gate = Sh39ContentGate{compiler = "", root = "", output = "", observations = d_buffer_create(1048576), assertions = 0, failures = 0, commands = 0};
    if !sh39_content_gate_vectors(gate) { io.error("retained codec vectors failed\n"); return 1; }
    io.println("PASS: Python Random(28) 10,000 words, retained 126 codec vectors, nine hostile streams, coverage sets");
    io.println("PASS: above-goal PE inspection, exact 32 MiB boundary, oversized and invalid-section rejection");
    if process.argument_count() == 1 {
        if !sh39_content_gate_package_test(process.argument(0)) { io.error("native package readback/mutation tests failed\n"); return 1; }
        io.println("PASS: source and shipping archive pairs, authored bytes, timestamps and create-system mutations");
    } else if process.argument_count() != 0 { return 64; }
    return 0;
}
