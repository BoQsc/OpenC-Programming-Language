import system.io;
import system.memory;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 2 { return 64; }
    text root = process.argument(0); text scratch = process.argument(1);
    if sh39_links_attributes(scratch) != 4294967295 { return 64; }
    Sh39ReferenceOutputs outputs = sh39_ref_outputs();
    bool ok = sh39_reference_cases37(outputs) && outputs.records.length == 18;
    ok = ok && sh39_ref_publish(root, outputs, true) && sh39_ref_publish(scratch, outputs, false) && sh39_ref_publish(scratch, outputs, true);
    usize selected = sh39_ref_lookup(outputs, "tests/sh28_core_differential/sh37_file-copy-atomic-path.p");
    DBuffer changed = d_buffer_create(65536); d_put(changed, sh39_ref_value(outputs, selected)); d_put(changed, "\n");
    text filename = sh39_reference_path(scratch, "tests/sh28_core_differential/sh37_file-copy-atomic-path.p");
    ok = ok && selected < outputs.records.length && sh39_gate_write_bytes(filename, changed) && !sh39_ref_publish(scratch, outputs, true);
    DBuffer actual = sh39_gate_read(filename, 65536); ok = ok && sh39_gate_bytes_equal(actual, changed);
    d_buffer_destroy(actual); d_buffer_destroy(changed); sh39_ref_outputs_destroy(outputs);
    if !ok { io.error("Native shared SH37 authoring/readonly-drift fixtures FAIL\n"); return 1; }
    io.println("Native shared SH37 authoring/readonly-drift fixtures PASS; not retained-family qualification"); return 0;
}
