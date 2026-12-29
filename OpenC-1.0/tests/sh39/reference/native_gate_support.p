import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    Sh39ReferenceGate gate = sh39_gate_create(process.argument(0), process.argument(1), process.argument(2), "reference-gate-support-fixture", false);
    bool bound = sh39_gate_bind(gate, "standard_library/openc.project.json"); sh39_gate_assert(gate, "real-sdk-project-bound", bound);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " tool capture-actor streams");
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool executed = sh39_gate_run(gate, "guarded-two-stream-capture", command, gate.root, "", 42, 30000, output, errors);
    bool streams = executed && sh39_gate_text_equal(output, "standard output\n") && sh39_gate_text_equal(errors, "standard error\n");
    sh39_gate_case(gate, "capture-actor-streams", streams);
    bool initially_intact = sh39_gate_artifacts_intact(gate);
    bool tampered = sh39_gate_write(sh39_reference_path(gate.output, "raw/1-stdout.bin"), "tampered\n");
    sh39_gate_assert(gate, "exact-raw-tamper-rejected", initially_intact && tampered && !sh39_gate_artifacts_intact(gate));
    bool restored = sh39_gate_write(sh39_reference_path(gate.output, "raw/1-stdout.bin"), "standard output\n");
    sh39_gate_assert(gate, "exact-raw-restoration-verified", restored && sh39_gate_artifacts_intact(gate));
    Sh39ReferenceGateNames pending = sh39_gate_names_create();
    bool safe = sh39_gate_imports("import system.io; i32 main() { return 0; }", pending, true) && sh39_gate_name_find(pending, "system.io") < pending.records.length;
    bool unsafe_rejected = !sh39_gate_imports("unsafe void hidden() {}", pending, true);
    sh39_gate_assert(gate, "frontend-public-api-import-safety", safe && unsafe_rejected); sh39_gate_names_destroy(pending);
    DBuffer report = d_buffer_create(8388608); bool passed = sh39_gate_finish(gate, 1, report);
    d_buffer_destroy(report); d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors); sh39_gate_destroy(gate);
    if !passed { return 1; }
    io.println("Native reference gate support fixtures PASS; not retained-family qualification"); return 0;
}
