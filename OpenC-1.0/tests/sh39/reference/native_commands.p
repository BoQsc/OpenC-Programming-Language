import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() < 2 || process.argument(0) != "tool" { return 64; }
    if process.argument(1) == "metadata" { return sh39_metadata_command(); }
    if process.argument(1) == "register" { return sh39_register_command(); }
    if process.argument(1) == "pipeline-test" { return sh39_reference_pipeline_command(); }
    if process.argument(1) == "reference" { return sh39_reference_command(); }
    if process.argument(1) == "contracts38-test" && process.argument_count() == 3 {
        Sh39ReferenceOutputs outputs = sh39_ref_outputs();
        bool ok = sh39_reference_contracts38(process.argument(2), outputs);
        if ok { ok = sh39_ref_publish(process.argument(2), outputs, false); }
        sh39_ref_outputs_destroy(outputs);
        if !ok { return 1; }
        return 0;
    }
    io.error("unknown test command\n");
    return 64;
}
