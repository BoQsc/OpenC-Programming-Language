import system.text;

unsafe bool sh39_reference_generated_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "generated-reference", false);
    sh39_gate_assert(gate, "retained-generator-authority-bound", sh39_gate_bind(gate, "scripts/refresh_reference.py"));
    DBuffer before = d_buffer_create(8388608); bool frozen = sh39_source_inventory(root, before);
    sh39_gate_assert(gate, "complete-inputs-frozen-before-native-reference-chain", frozen);
    bool assets = sh39_generator_readonly_command(gate, "assets", "assets", root, " --check", 0);
    sh39_gate_case(gate, "native-foundation-asset-authorities-and-projections-fresh", assets);
    text metadata = sh39_reference_path(output, "public-metadata.json");
    bool generated = sh39_generator_metadata(gate, root, metadata, false, 0, "public-metadata-generate");
    bool checked = generated && sh39_generator_metadata(gate, root, metadata, true, 0, "public-metadata-check");
    sh39_gate_case(gate, "real-frontend-metadata-regenerated-and-readonly-checked", generated && checked);
    bool reference = sh39_generator_readonly_command(gate, "reference-all", "reference", root, " --phase=all --check", 0);
    sh39_gate_case(gate, "full-reference-contracts-guides-foundations-and-shared-cases-fresh", reference);
    bool resources = sh39_generator_readonly_command(gate, "resources", "resources", root, " --check", 0);
    sh39_gate_case(gate, "embedded-reference-resource-source-and-manifest-projections-fresh", resources);
    bool registration = sh39_generator_readonly_command(gate, "register", "register", root, " --check", 0);
    sh39_gate_case(gate, "source-completeness-inventory-and-release-plan-fresh", registration);
    DBuffer after = d_buffer_create(8388608); bool unchanged = sh39_source_inventory(root, after) && sh39_gate_bytes_equal(before, after);
    sh39_gate_assert(gate, "full-native-generator-chain-preserves-every-bound-input", frozen && unchanged);
    d_buffer_destroy(before); d_buffer_destroy(after); bool passed = sh39_gate_finish(gate, 5, report); sh39_gate_destroy(gate); return passed;
}
