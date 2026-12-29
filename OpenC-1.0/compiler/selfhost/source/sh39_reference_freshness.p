import system.memory;
import system.text;

unsafe bool sh39_generator_readonly_command(ref Sh39ReferenceGate gate, text id, text action, text root, text flags, i32 expected) {
    DBuffer before = d_buffer_create(8388608); bool ok = sh39_source_inventory(root, before);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " tool "); d_put(command, action);
    sh39_gate_named(command, "--root=", root); d_put(command, flags);
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool ran = sh39_gate_run(gate, text.concat(id, ":command"), command, root, "", expected, 300000, output, errors);
    DBuffer after = d_buffer_create(8388608); bool unchanged = sh39_source_inventory(root, after) && sh39_gate_bytes_equal(before, after);
    sh39_gate_assert(gate, text.concat(id, ":readonly"), ok && unchanged);
    d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors);
    return ok && ran && unchanged;
}

unsafe bool sh39_generator_clone(ref Sh39ReferenceGate gate, text destination, ref DBuffer frozen) {
    bool ok = sh39_links_attributes(destination) == 4294967295 && sh39_discovery_inventory(gate.root, frozen);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(frozen)); usize inputs = sh39_jfield(document, 0, "inputs");
    ok = ok && document.ok && sh39_jkind(document, inputs, 2) && sh39_jcount(document, inputs) > 0;
    usize index = 0; usize copied = 0;
    while ok && index < sh39_jcount(document, inputs) {
        usize entry = sh39_jat(document, inputs, index);
        if sh39_jget(document, entry, "input_root") == "project" {
            text relative = sh39_jget(document, entry, "path");
            DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304); DBuffer hash = d_buffer_create(64);
            if raw.ok { winmd_sha256_hex(raw.data, raw.length, hash); }
            ok = sh39_relative_path(relative) && raw.ok && hash.ok && raw.length == sh39_jnumber(document, entry, "bytes") &&
                d_buffer_text(hash) == sh39_jget(document, entry, "sha256") && sh39_gate_write_bytes(sh39_reference_path(destination, relative), raw);
            d_buffer_destroy(hash); d_buffer_destroy(raw); copied = copied + 1;
        }
        index = index + 1;
    }
    ok = ok && document.ok && copied != 0; sh39_jdestroy(document);
    DBuffer current = d_buffer_create(8388608); ok = ok && sh39_discovery_inventory(gate.root, current) && sh39_gate_bytes_equal(frozen, current); d_buffer_destroy(current);
    bool row = sh39_gate_row_begin(gate, "isolated-copy-source-identities", ok);
    d_put(gate.rows, ",\"copied_files\":"); d_put_usize(gate.rows, copied); d_put(gate.rows, ",\"frozen_inputs\":");
    bool saved = sh39_gate_stream_record(gate, "project-inputs", frozen); d_put(gate.rows, "}"); return row && saved;
}

unsafe bool sh39_generator_negative_probe(ref Sh39ReferenceGate gate, text id, text action, text clone, text relative, text flags) {
    text filename = sh39_reference_path(clone, relative); DBuffer original = sh39_gate_read(filename, 4194304);
    DBuffer changed = d_buffer_create(original.length + 2); d_put_raw(changed, original.data, original.length); d_put(changed, "\n");
    bool changed_ok = original.ok && changed.ok && sh39_gate_write_bytes(filename, changed);
    bool rejected = changed_ok && sh39_generator_readonly_command(gate, id, action, clone, flags, 1);
    DBuffer still_changed = sh39_gate_read(filename, 4194304); bool preserved = sh39_gate_bytes_equal(changed, still_changed);
    bool restored = sh39_gate_write_bytes(filename, original); DBuffer restored_bytes = sh39_gate_read(filename, 4194304);
    restored = restored && sh39_gate_bytes_equal(original, restored_bytes);
    bool result = rejected && preserved && restored;
    sh39_gate_assert(gate, text.concat(id, ":mutation-restored"), changed_ok && preserved && restored);
    d_buffer_destroy(original); d_buffer_destroy(changed); d_buffer_destroy(still_changed); d_buffer_destroy(restored_bytes); return result;
}

unsafe bool sh39_generator_negative(ref Sh39ReferenceGate gate, text id, text action, text clone, text relative, text flags) {
    bool passed = sh39_generator_negative_probe(gate, id, action, clone, relative, flags); return sh39_gate_case(gate, id, passed);
}

unsafe bool sh39_generator_reference_negatives(ref Sh39ReferenceGate gate, text clone) {
    usize index = 0; bool ok = true;
    while index < 8 {
        text phase = "foundations"; text relative = "docs/sh29_examples/gui-idle/task.p";
        if index == 1 { phase = "guides"; relative = "docs/FOUNDATIONS.md"; }
        if index == 2 { phase = "contracts37"; relative = "docs/reference/HOSTED_CONTRACT_COVERAGE.json"; }
        if index == 3 { phase = "cases37"; relative = "tests/sh28_core_differential/sh37_file-copy-atomic-path.p"; }
        if index == 4 { phase = "catalog"; relative = "docs/reference/API_CATALOG.md"; }
        if index == 5 { phase = "contracts38"; relative = "docs/sh38/generated/API_CONTRACT_COVERAGE.json"; }
        if index == 6 { phase = "contracts39"; relative = "docs/sh39/generated/API_CONTRACT_COVERAGE.json"; }
        if index == 7 { phase = "topics"; relative = "docs/reference/sh29_topics.json"; }
        DBuffer flags = d_buffer_create(128); d_put(flags, " --phase="); d_put(flags, phase); d_put(flags, " --check");
        bool rejected = sh39_generator_negative_probe(gate, text.concat("reference-negative:", phase), "reference", clone, relative, d_buffer_text(flags));
        ok = rejected && ok; d_buffer_destroy(flags); index = index + 1;
    }
    return sh39_gate_case(gate, "reference-negative-drift", ok);
}

unsafe bool sh39_generator_metadata(ref Sh39ReferenceGate gate, text root, text filename, bool check, i32 expected, text id) {
    DBuffer flags = d_buffer_create(32768); sh39_gate_named(flags, "--project=", sh39_reference_path(root, "standard_library/openc.project.json"));
    sh39_gate_named(flags, "--output=", filename); if check { d_put(flags, " --check"); }
    bool result = sh39_generator_readonly_command(gate, id, "metadata", root, d_buffer_text(flags), expected); d_buffer_destroy(flags); return result;
}

unsafe bool sh39_reference_freshness_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-generator-freshness", false);
    DBuffer frozen = d_buffer_create(8388608); text clone = sh39_reference_path(output, "isolated-inputs");
    bool copied = sh39_generator_clone(gate, clone, frozen); sh39_gate_assert(gate, "complete-isolated-input-copy-required", copied);
    bool assets = sh39_generator_readonly_command(gate, "assets-positive", "assets", root, " --check", 0); sh39_gate_case(gate, "assets-full-check", assets);
    text metadata = sh39_reference_path(output, "public-metadata.json");
    bool generated = sh39_generator_metadata(gate, root, metadata, false, 0, "metadata-generate");
    bool checked = generated && sh39_generator_metadata(gate, root, metadata, true, 0, "metadata-positive"); sh39_gate_case(gate, "metadata-generate-and-check", generated && checked);
    bool reference = sh39_generator_readonly_command(gate, "reference-positive", "reference", root, " --phase=all --check", 0); sh39_gate_case(gate, "reference-full-all-check", reference);
    bool resources = sh39_generator_readonly_command(gate, "resources-positive", "resources", root, " --check", 0); sh39_gate_case(gate, "resources-full-check", resources);
    bool registered = sh39_generator_readonly_command(gate, "register-positive", "register", root, " --check", 0); sh39_gate_case(gate, "register-full-check", registered);
    sh39_generator_negative(gate, "assets-negative-drift", "assets", clone, "compiler/selfhost/source/sh31_icon_data_0.p", " --check");
    DBuffer original = sh39_gate_read(metadata, 4194304); DBuffer changed = d_buffer_create(original.length + 2); d_put_raw(changed, original.data, original.length); d_put(changed, "\n");
    bool mutated = original.ok && sh39_gate_write_bytes(metadata, changed);
    bool rejected = mutated && sh39_generator_metadata(gate, root, metadata, true, 1, "metadata-negative");
    DBuffer retained = sh39_gate_read(metadata, 4194304); bool preserved = sh39_gate_bytes_equal(changed, retained);
    bool restored = sh39_gate_write_bytes(metadata, original); DBuffer restored_bytes = sh39_gate_read(metadata, 4194304);
    sh39_gate_case(gate, "metadata-negative-drift", rejected && preserved && restored && sh39_gate_bytes_equal(original, restored_bytes));
    d_buffer_destroy(original); d_buffer_destroy(changed); d_buffer_destroy(retained); d_buffer_destroy(restored_bytes);
    sh39_generator_reference_negatives(gate, clone);
    sh39_generator_negative(gate, "resources-negative-drift", "resources", clone, "compiler/selfhost/source/sh28_content_data_00.p", " --check");
    sh39_generator_negative(gate, "register-negative-drift", "register", clone, "SOURCE_IMPLEMENTATION_INVENTORY.json", " --check");
    DBuffer current = d_buffer_create(8388608); bool unchanged = sh39_discovery_inventory(root, current) && sh39_gate_bytes_equal(frozen, current);
    sh39_gate_assert(gate, "complete-original-inputs-unchanged", unchanged); d_buffer_destroy(current); d_buffer_destroy(frozen);
    bool passed = sh39_gate_finish(gate, 10, report); sh39_gate_destroy(gate); return passed;
}
