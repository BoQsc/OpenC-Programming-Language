import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() >= 2 && process.argument(0) == "tool" {
        if process.argument(1) == "reference" { return sh39_reference_command(); }
        if process.argument(1) == "metadata" { return sh39_metadata_command(); }
        if process.argument(1) == "register" { return sh39_register_command(); }
        return 64;
    }
    if process.argument_count() != 1 { return 64; }
    text root = process.argument(0);
    if !sh39_test_unit() || !sh39_test_negative() || !sh39_test_projection_size() { return 1; }
    if !sh39_test_drift(root) || !sh39_test_regeneration(root) || !sh39_test_mutable_paths(root) { return 2; }
    if !sh39_contract_test(sh39_reference_path(root, "contracts")) { return 3; }
    if !sh39_topics_test_json_arenas() { return 4; }
    io.println("SH39 native metadata/large-projection/drift/reviewed-contract/field-scope fixtures PASS");
    return 0;
}
