import system.io;
import system.process;

unsafe bool sh39_owned_frozen_validation(text root, text directory, text report) {
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_json_field(report, "rows"); text frozen_row = "";
    while !state.failed {
        text row = sh39_scripting_next(rows, state); if row == "" { break; }
        if sh39_json_field(row, "frozen_inputs") != "" { if frozen_row != "" { return false; } frozen_row = row; }
    }
    if state.failed || frozen_row == "" || !sh39_qualification_frozen_inputs(root, directory, frozen_row) { return false; }
    text artifact = sh39_reference_path(directory, "raw/0-project-inputs.bin");
    DBuffer original = sh39_gate_read(artifact, 8388608); DBuffer changed = d_buffer_create(original.length + 1);
    d_put_raw(changed, original.data, original.length); d_put(changed, "\n");
    bool mutated = original.ok && changed.ok && sh39_gate_write_bytes(artifact, changed);
    bool rejected = mutated && !sh39_qualification_frozen_inputs(root, directory, frozen_row);
    DBuffer digest = d_buffer_create(64); winmd_sha256_hex(changed.data, changed.length, digest);
    DBuffer forged = d_buffer_create(1024);
    d_put(forged, "{\"id\":\"isolated-copy-source-identities\",\"copied_files\":"); d_put_usize(forged, sh39_json_integer(frozen_row, "copied_files"));
    d_put(forged, ",\"frozen_inputs\":{\"artifact\":\"raw/0-project-inputs.bin\",\"bytes\":"); d_put_usize(forged, changed.length);
    d_put(forged, ",\"sha256\":"); cli_json_text(forged, d_buffer_text(digest)); d_put(forged, "}}");
    bool rebound_rejected = mutated && digest.ok && forged.ok && !sh39_qualification_frozen_inputs(root, directory, d_buffer_text(forged));
    d_buffer_destroy(digest); d_buffer_destroy(forged);
    bool restored = sh39_gate_write_bytes(artifact, original);
    bool passed = rejected && rebound_rejected && restored && sh39_qualification_frozen_inputs(root, directory, frozen_row);
    d_buffer_destroy(original); d_buffer_destroy(changed); sh28_platform_release_text(artifact);
    text copied_file = sh39_reference_path(directory, "isolated-inputs/compiler/selfhost/openc.project.json");
    original = sh39_gate_read(copied_file, 4194304); changed = d_buffer_create(original.length + 1);
    d_put_raw(changed, original.data, original.length); d_put(changed, "\n");
    mutated = original.ok && changed.ok && sh39_gate_write_bytes(copied_file, changed);
    rejected = mutated && !sh39_qualification_frozen_inputs(root, directory, frozen_row);
    restored = sh39_gate_write_bytes(copied_file, original);
    passed = passed && rejected && restored && sh39_qualification_frozen_inputs(root, directory, frozen_row);
    d_buffer_destroy(original); d_buffer_destroy(changed); sh28_platform_release_text(copied_file); return passed;
}

unsafe bool sh39_owned_frozen_fixture(text compiler, text output) {
    text root = sh39_reference_path(output, "root"); text directory = sh39_reference_path(output, "observations");
    bool prepared = sh39_links_attributes(output) == 4294967295 &&
        sh39_gate_write(sh39_reference_path(root, "compiler/selfhost/openc.project.json"), "{\"fixture\":true}\n") &&
        sh39_gate_write(sh39_reference_path(root, "source/世界🙂.p"), "i32 fixture() { return 7; }\n");
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, directory, "frozen-input-adapter-fixtures-not-qualification", false);
    DBuffer ledger = d_buffer_create(8388608);
    bool copied = prepared && sh39_generator_clone(gate, sh39_reference_path(directory, "isolated-inputs"), ledger);
    DBuffer report = d_buffer_create(1048576); d_put(report, "{\"rows\":["); d_put(report, d_buffer_text(gate.rows)); d_put(report, "]}");
    bool passed = copied && report.ok && sh39_owned_frozen_validation(root, directory, d_buffer_text(report));
    d_buffer_destroy(ledger); d_buffer_destroy(report); sh39_gate_destroy(gate); return passed;
}

unsafe bool sh39_owned_prepare_command(ref Sh39ReferenceGate gate, text id, text action, text root, text flags) {
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " tool "); d_put(command, action);
    sh39_gate_named(command, "--root=", root); d_put(command, flags);
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool ok = sh39_gate_run(gate, id, command, root, "", 0, 300000, output, errors);
    d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors); return ok;
}

unsafe bool sh39_owned_prepare(text compiler, text input, text output, bool produce) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, input, output, "generator-fixture-preparation-not-qualification", false);
    text isolated = sh39_reference_path(output, "root"); DBuffer frozen = d_buffer_create(8388608);
    bool ok = sh39_generator_clone(gate, isolated, frozen);
    if ok && produce { ok = sh39_owned_prepare_command(gate, "explicit-isolated-command-registration", "reference", isolated, " --refresh-commands"); }
    if ok && produce { ok = sh39_owned_prepare_command(gate, "native-isolated-assets", "assets", isolated, ""); }
    if ok && produce { ok = sh39_owned_prepare_command(gate, "native-isolated-shared-cases-required", "reference", isolated, " --phase=cases37"); }
    if ok && produce { ok = sh39_owned_prepare_command(gate, "native-isolated-all-reference", "reference", isolated, " --phase=all"); }
    if ok && produce { ok = sh39_owned_prepare_command(gate, "native-isolated-resources-first", "resources", isolated, ""); }
    if ok && produce { ok = sh39_owned_prepare_command(gate, "native-isolated-registration-first", "register", isolated, ""); }
    if ok && produce { ok = sh39_owned_prepare_command(gate, "native-isolated-all-reference-after-membership", "reference", isolated, " --phase=all"); }
    if ok && produce { ok = sh39_owned_prepare_command(gate, "native-isolated-resources-final", "resources", isolated, ""); }
    if ok && produce { ok = sh39_owned_prepare_command(gate, "native-isolated-registration-final", "register", isolated, ""); }
    DBuffer current = d_buffer_create(8388608); bool unchanged = sh39_source_inventory(input, current) && sh39_gate_bytes_equal(frozen, current);
    sh39_gate_assert(gate, "original-inputs-unchanged-during-copy-and-preparation", unchanged);
    sh39_gate_case(gate, "actual-native-fixture-preparation", ok && unchanged);
    DBuffer report = d_buffer_create(8388608); bool passed = sh39_gate_finish(gate, 1, report);
    d_buffer_destroy(frozen); d_buffer_destroy(current); d_buffer_destroy(report); sh39_gate_destroy(gate); return passed;
}

unsafe i32 main() {
    if process.argument_count() >= 2 && process.argument(0) == "tool" {
        if process.argument(1) == "reference" { return sh39_reference_command(); }
        if process.argument(1) == "metadata" { return sh39_metadata_command(); }
        if process.argument(1) == "register" { return sh39_register_command(); }
        return 64;
    }
    if process.argument_count() != 4 { return 64; }
    text mode = process.argument(3);
    if mode == "frozen-validation-fixtures" {
        if !sh39_owned_frozen_fixture(process.argument(0), process.argument(2)) { return 1; }
        io.println("Frozen-input adapter artifact/rebinding/copy tamper fixtures PASS; not qualification"); return 0;
    }
    if mode == "prepare-fixture" || mode == "clone-fixture" {
        if !sh39_owned_prepare(process.argument(0), process.argument(1), process.argument(2), mode == "prepare-fixture") { return 1; }
        io.println("Native isolated generator fixture prepared; not gate qualification"); return 0;
    }
    DBuffer report = d_buffer_create(8388608); bool passed = false;
    if mode == "sh39-generator-freshness" { passed = sh39_reference_freshness_gate(process.argument(0), process.argument(1), process.argument(2), report); }
    else if mode == "sh39-source-registration" { passed = sh39_reference_registration_gate(process.argument(0), process.argument(1), process.argument(2), report); }
    else if mode == "reference-examples" { passed = sh39_reference_examples_gate(process.argument(0), process.argument(1), process.argument(2), report); }
    else if mode == "sh37-programs-native" || mode == "sh37-programs-script" { passed = sh39_reference_programs37_gate(process.argument(0), process.argument(1), process.argument(2), mode == "sh37-programs-script", report); }
    else { d_buffer_destroy(report); return 64; }
    Sh39Options options = sh39_options(); options.compiler = process.argument(0); options.root = process.argument(1);
    passed = passed && sh39_qualification_reference_report(options, mode, process.argument(2), d_buffer_text(report));
    if passed && (mode == "sh39-generator-freshness" || mode == "sh39-source-registration") {
        passed = sh39_owned_frozen_validation(options.root, process.argument(2), d_buffer_text(report)) &&
            sh39_qualification_reference_report(options, mode, process.argument(2), d_buffer_text(report));
    }
    d_buffer_destroy(report); if !passed { return 1; } io.println("Native owned reference gate PASS"); return 0;
}
