import system.file;
import system.memory;
import system.text;

unsafe bool sh39_cc_coff_current(ref Sh39ContentGate gate, ref Sh39CacheCoff fixture, ref DBuffer alpha, ref DBuffer beta, ref DBuffer manifest, bool native_link, text native_hash) {
    bool current = sh39_cc_coff_load(gate, fixture) && sh39_cc_same(fixture.alpha, alpha) && sh39_cc_same(fixture.beta, beta) && sh39_cc_same(fixture.manifest, manifest);
    if native_link { DBuffer actual = d_buffer_create(65); current = current && sh39_cc_hash(sh39_resources_join(fixture.directory, "native-linked.exe"), 33554432, actual) && d_buffer_text(actual) == native_hash; d_buffer_destroy(actual); }
    sh39_content_gate_assert(gate, current, "all module objects, manifest and optional linked PE byte-identical after publication"); return current;
}

unsafe bool sh39_cc_incomplete(text directory) {
    DBuffer manifest = d_buffer_create(65536); bool valid = sh39_content_gate_read(sh39_resources_join(directory, "bundle.modules.json"), 65536, manifest);
    text value = d_buffer_text(manifest); JsonState state = JsonState{cursor = 0, failed = false}; usize fields = 0;
    valid = valid && project_json_take(value, state, 123);
    while valid {
        project_json_skip_space(value, state); if byte_at_or_zero(value, state.cursor) == 125 { state.cursor = state.cursor + 1; break; }
        TextSpan key = project_json_string(value, state); text name = project_slice(value, key.start, key.length);
        valid = project_json_take(value, state, 58) && (name == "schema" || name == "status"); project_json_skip_value(value, state); fields = fields + 1;
        project_json_skip_space(value, state); if byte_at_or_zero(value, state.cursor) == 125 { state.cursor = state.cursor + 1; break; }
        valid = valid && project_json_take(value, state, 44);
    }
    project_json_skip_space(value, state);
    valid = valid && !state.failed && state.cursor == manifest.length && fields == 2 &&
        sh39_decoded_field(value, "schema") == "openc.module_coff_set.v1" && sh39_decoded_field(value, "status") == "INCOMPLETE";
    d_buffer_destroy(manifest); return valid;
}

unsafe bool sh39_cc_module_variant(ref Sh39ContentGate gate, ref Sh39CacheCoff baseline, text name, text alpha, bool reverse, bool native_link, i32 expected, text native_hash, usize mode) {
    Sh39CacheCoff fixture = sh39_cc_coff_create(sh39_resources_join(gate.output, name)); ptr byte owner = reinterpret(ptr byte, &fixture); scope sh39_cc_coff_destroy(owner);
    if !sh39_cc_coff_build(gate, fixture, alpha, sh39_cc_beta(), reverse, native_link) { return false; }
    bool objects = sh39_cc_same(fixture.beta, baseline.beta);
    if mode == 0 { objects = objects && sh39_cc_same(fixture.alpha, baseline.alpha); }
    else { objects = objects && !sh39_cc_same(fixture.alpha, baseline.alpha); }
    sh39_content_gate_assert(gate, objects, "manifest reordering, unrelated symbol-ID shift or callee body preserves exact importer object identity");
    if native_link && mode == 0 {
        DBuffer digest = d_buffer_create(65); bool same = sh39_cc_hash(sh39_resources_join(fixture.directory, "native-linked.exe"), 33554432, digest) && d_buffer_text(digest) == native_hash;
        d_buffer_destroy(digest); sh39_content_gate_assert(gate, same, "manifest key order preserves native PE bytes"); objects = objects && same;
    }
    if expected != 0 { objects = sh39_cc_oracle(gate, fixture, expected) && objects; objects = sh39_cc_program(gate, sh39_resources_join(fixture.directory, "native-linked.exe"), expected, false) && objects; }
    return objects;
}

unsafe bool sh39_cc_module_failure(ref Sh39ContentGate gate) {
    Sh39CacheCoff fixture = sh39_cc_coff_create(sh39_resources_join(gate.output, "failure")); ptr byte owner = reinterpret(ptr byte, &fixture); scope sh39_cc_coff_destroy(owner);
    if !sh39_cc_coff_build(gate, fixture, sh39_cc_alpha(), sh39_cc_beta(), false, false) { return false; }
    DBuffer alpha = d_buffer_create(fixture.alpha.length); DBuffer beta = d_buffer_create(fixture.beta.length); DBuffer manifest = d_buffer_create(fixture.manifest.length);
    d_put_raw(alpha, fixture.alpha.data, fixture.alpha.length); d_put_raw(beta, fixture.beta.data, fixture.beta.length); d_put_raw(manifest, fixture.manifest.data, fixture.manifest.length);
    text blocked = fixture.beta_path; bool prepared = sh39_cc_delete(blocked, false); status made = sh28_template_create_directory(blocked); prepared = prepared && made.ok;
    sh39_content_gate_assert(gate, prepared, "late object-write obstruction is an actual directory at beta object path");
    bool failed = prepared && sh39_cc_coff_command(gate, fixture.directory, false, -2147483647, "") && sh39_cc_incomplete(fixture.directory);
    sh39_content_gate_assert(gate, failed, "late object write failure invalidates COMPLETE manifest to exact INCOMPLETE object");
    bool recovered = failed && sh39_cc_delete(blocked, true) && sh39_cc_coff_command(gate, fixture.directory, false, 0, "") &&
        sh39_cc_coff_current(gate, fixture, alpha, beta, manifest, false, "");
    sh39_content_gate_assert(gate, recovered, "removing object obstruction recovers exact complete manifest and all object bytes");
    d_buffer_destroy(alpha); d_buffer_destroy(beta); d_buffer_destroy(manifest); return recovered;
}

unsafe bool sh39_cc_module(ref Sh39ContentGate gate) {
    Sh39CacheCoff fixture = sh39_cc_coff_create(sh39_resources_join(gate.output, "base")); ptr byte owner = reinterpret(ptr byte, &fixture); scope sh39_cc_coff_destroy(owner);
    if !sh39_cc_coff_build(gate, fixture, sh39_cc_alpha(), sh39_cc_beta(), false, true) { return false; }
    Sh39ContentSet definitions = sh39_content_gate_set(); Sh39ContentSet undefined = sh39_content_gate_set();
    bool boundary = sh39_cc_symbols(fixture.alpha, 1, definitions) && sh39_cc_symbols(fixture.beta, 0, undefined) && definitions.count == 1 && undefined.count == 1 &&
        sh39_content_gate_set_at(definitions, 0) == sh39_content_gate_set_at(undefined, 0);
    sh39_content_gate_assert(gate, boundary, "exact one alpha definition equals beta undefined stable cross-module symbol");
    ptr byte definitions_owner = reinterpret(ptr byte, &definitions); ptr byte undefined_owner = reinterpret(ptr byte, &undefined);
    sh39_content_gate_set_destroy(definitions_owner); sh39_content_gate_set_destroy(undefined_owner);
    if !boundary || !sh39_cc_oracle(gate, fixture, 7) { return false; }
    text native = sh39_resources_join(fixture.directory, "native-linked.exe"); DBuffer digest = d_buffer_create(65);
    bool native_ok = sh39_cc_hash(native, 33554432, digest) && sh39_cc_program(gate, native, 7, false);
    if !native_ok { d_buffer_destroy(digest); return false; }
    text project = sh39_resources_join(fixture.directory, "openc.project.json"); text hidden = sh39_resources_join(fixture.directory, "openc.project.hidden");
    bool renamed = sh39_cc_rename(project, hidden); sh39_content_gate_assert(gate, renamed, "project genuinely hidden during saved-object link");
    bool saved = renamed && sh39_cc_saved(gate, fixture, gate.compiler, "saved-linked.exe", fixture.alpha_path, fixture.beta_path, "", 0, "");
    bool restored = renamed && sh39_cc_rename(hidden, project); sh39_content_gate_assert(gate, restored, "project restored after saved-object link");
    saved = saved && restored && cli_release_files_equal(native, sh39_resources_join(fixture.directory, "saved-linked.exe")) &&
        sh39_cc_program(gate, sh39_resources_join(fixture.directory, "saved-linked.exe"), 7, false);
    sh39_content_gate_assert(gate, saved, "saved objects alone reproduce byte-identical native image and actual exit seven");
    if !saved { d_buffer_destroy(digest); return false; }
    bool bad_hash = sh39_cc_saved(gate, fixture, gate.compiler, "bad-hash.exe", fixture.alpha_path, fixture.beta_path,
        "0000000000000000000000000000000000000000000000000000000000000000", -2147483647, "OPENC-COFF-LINK-SAVED");
    DBuffer changed = d_buffer_create(fixture.alpha.length); DBuffer original_hash = d_buffer_create(65);
    d_put_raw(changed, fixture.alpha.data, fixture.alpha.length); winmd_sha256_hex(fixture.alpha.data, fixture.alpha.length, original_hash);
    bool tampered = changed.length > 20; if tampered { *(changed.data + 20) = cast(byte, cast(u8, *(changed.data + 20)) ^ cast(u8, 1)); }
    text tamper = sh39_resources_join(fixture.directory, "tampered.obj"); status written = file.write_bytes(tamper, changed.data, changed.length);
    bool stale = tampered && written.ok && sh39_cc_saved(gate, fixture, gate.compiler, "tampered.exe", tamper, fixture.beta_path, d_buffer_text(original_hash), -2147483647, "OPENC-COFF-LINK-SAVED");
    bool malformed = stale && sh39_cc_saved(gate, fixture, gate.compiler, "malformed.exe", tamper, fixture.beta_path, "", -2147483647, "OPENC-COFF-LINK-PARSE");
    d_buffer_destroy(changed); d_buffer_destroy(original_hash); if !bad_hash || !malformed { d_buffer_destroy(digest); return false; }
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " pe-audit");
    text audit_path = sh39_resources_join(fixture.directory, "native-linked-pe-audit.json"); sh39_content_gate_named(command, "--input=", native); sh39_content_gate_named(command, "--output=", audit_path);
    bool audited = sh39_cc_execute(gate, command, 0, 30000, "", false); d_buffer_destroy(command); DBuffer audit = d_buffer_create(1048576);
    audited = audited && sh39_content_gate_read(audit_path, 1048576, audit); text checks = sh39_json_field(d_buffer_text(audit), "checks");
    audited = audited && sh39_decoded_field(d_buffer_text(audit), "status") == "PASS" && sh39_json_field(checks, "kernel32_only") == "true" &&
        sh39_json_field(checks, "forbidden_crt_absent") == "true" && sh39_json_field(checks, "unwind_sorted_nonoverlapping") == "true";
    d_buffer_destroy(audit); sh39_content_gate_assert(gate, audited, "actual native PE audit PASS with kernel32-only, forbidden-CRT-absent and sorted nonoverlapping unwind");
    DBuffer alpha = d_buffer_create(fixture.alpha.length); DBuffer beta = d_buffer_create(fixture.beta.length); DBuffer manifest = d_buffer_create(fixture.manifest.length);
    d_put_raw(alpha, fixture.alpha.data, fixture.alpha.length); d_put_raw(beta, fixture.beta.data, fixture.beta.length); d_put_raw(manifest, fixture.manifest.data, fixture.manifest.length);
    bool repeated = audited && sh39_cc_coff_command(gate, fixture.directory, true, 0, "") && sh39_cc_coff_current(gate, fixture, alpha, beta, manifest, true, d_buffer_text(digest));
    bool obstructed = repeated && sh39_cc_delete(native, false); status made = sh28_template_create_directory(native); obstructed = obstructed && made.ok;
    bool failed = obstructed && sh39_cc_coff_command(gate, fixture.directory, true, -2147483647, "OPENC-COFF-LINK-PE") && sh39_cc_incomplete(fixture.directory);
    sh39_content_gate_assert(gate, failed, "late native PE write failure invalidates complete object set to exact INCOMPLETE manifest");
    bool recovered = failed && sh39_cc_delete(native, true) && sh39_cc_coff_command(gate, fixture.directory, true, 0, "") &&
        sh39_cc_coff_current(gate, fixture, alpha, beta, manifest, true, d_buffer_text(digest));
    d_buffer_destroy(alpha); d_buffer_destroy(beta); d_buffer_destroy(manifest);
    bool failure = recovered && sh39_cc_module_failure(gate);
    bool reordered = failure && sh39_cc_module_variant(gate, fixture, "reordered", sh39_cc_alpha(), true, true, 0, d_buffer_text(digest), 0);
    DBuffer inserted = d_buffer_create(1024); d_put(inserted, "i32 pad() { return 0; }\n"); d_put(inserted, sh39_cc_alpha());
    bool shifted = reordered && sh39_cc_module_variant(gate, fixture, "inserted", d_buffer_text(inserted), false, false, 0, "", 1); d_buffer_destroy(inserted);
    bool body = shifted && sh39_cc_module_variant(gate, fixture, "body", "export i32 add(i32 left, i32 right) { return left + right + 1; }\n", false, true, 8, "", 1);
    d_buffer_destroy(digest); return body;
}
