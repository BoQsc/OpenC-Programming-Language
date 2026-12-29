import system.memory;
import system.text;

unsafe bool sh39_content_gate(text name, text compiler, text root, text output, ref DBuffer report) {
    status created = sh28_template_create_directory(output); if !created.ok { return false; }
    Sh39ContentGate gate = Sh39ContentGate{compiler = compiler, root = root, output = output, observations = d_buffer_create(16777216), assertions = 0, failures = 0, commands = 0};
    DBuffer before = d_buffer_create(65); DBuffer after = d_buffer_create(65);
    bool identified = sh39_content_gate_identity(gate, before, true);
    bool passed = false;
    if !identified { passed = false; }
    else if name == "embedded-content" {
        bool vectors = sh39_content_gate_vectors(gate);
        bool bundle = sh39_content_gate_embedded_bundle(gate);
        bool decoder = sh39_content_gate_decoder(gate);
        passed = vectors && bundle && decoder;
    } else if name == "source-inventory" { passed = sh39_content_gate_source_inventory(gate, true); }
    else if name == "reproducible-packages" { passed = sh39_content_gate_packages(gate); }
    else if name == "content-cache-coff" { passed = sh39_content_gate_cache(gate); }
    else if name == "content-copy-alone" { passed = sh39_content_gate_copy_alone(gate); }
    else { sh39_content_gate_assert(gate, false, "full retained native gate not yet implemented; no subset PASS"); }
    bool unchanged = identified && sh39_content_gate_identity(gate, after, false) && d_buffer_text(before) == d_buffer_text(after);
    sh39_content_gate_assert(gate, unchanged, "complete compiler SHA-256 unchanged throughout native gate");
    passed = passed && unchanged;
    if !passed && gate.failures == 0 { sh39_content_gate_assert(gate, false, "gate aborted before all retained assertions completed"); }
    bool written = sh39_content_gate_finish(gate, name, report); d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(gate.observations); return passed && written;
}
