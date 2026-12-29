import system.memory;
import system.text;

unsafe void sh39_contract38_packaging(ref Sh39ReferenceGate gate) {
    bool checked = sh39_generator_readonly_command(gate, "contract-packaging-positive", "register", gate.root, " --check", 0);
    sh39_contract38_case(gate, "test_check_validates_packaging_hashes_without_refreshing", checked);
    text clone = sh39_reference_path(gate.output, "stale-packaging-inputs"); DBuffer frozen = d_buffer_create(8388608);
    bool copied = sh39_generator_clone(gate, clone, frozen); text filename = sh39_reference_path(clone, "SOURCE_IMPLEMENTATION_INVENTORY.json");
    DBuffer original = sh39_gate_read(filename, 4194304); DBuffer corrupted = d_buffer_create(64); d_put(corrupted, "{\"unit_fixture_stale_packaging_hashes\":true}\n");
    bool prepared = copied && original.ok && sh39_gate_write_bytes(filename, corrupted);
    bool rejected = prepared && sh39_generator_readonly_command(gate, "contract-packaging-negative", "register", clone, " --check", 1);
    DBuffer retained = sh39_gate_read(filename, 4194304); bool preserved = sh39_gate_bytes_equal(retained, corrupted) && sh39_gate_write_bytes(filename, original);
    sh39_contract38_case(gate, "test_check_rejects_stale_packaging_hashes", rejected && preserved);
    d_buffer_destroy(frozen); d_buffer_destroy(original); d_buffer_destroy(corrupted); d_buffer_destroy(retained);
}
