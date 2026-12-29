import system.memory;
import system.text;

unsafe bool sh39_compiler_cache_gate(text name, text compiler, text root, text output, text source_project, ref DBuffer report) {
    status created = sh28_template_create_directory(output); if !created.ok { return false; }
    Sh39ContentGate gate = Sh39ContentGate{compiler = compiler, root = root, output = output, observations = d_buffer_create(33554432), assertions = 0, failures = 0, commands = 0};
    DBuffer before = d_buffer_create(65); DBuffer after = d_buffer_create(65); bool identified = sh39_content_gate_identity(gate, before, true) && sh39_cc_authority(gate, name); bool passed = false;
    if identified && name == "test_module_coff_set" { passed = sh39_cc_module(gate); }
    else if identified && name == "test_coff_relocation_targets" { passed = sh39_cc_relocations(gate); }
    else if identified && name == "test_coff_bounded_reader" { passed = sh39_cc_bounded(gate); }
    else if identified && name == "test_native_object_cache_retry" { passed = sh39_cc_retry(gate, source_project); }
    else if identified && name == "test_coff_hash_fallback" { passed = sh39_cc_hashfallback(gate, source_project); }
    else if identified && name == "test_cache_file_hash" { passed = sh39_cc_filehash(gate, source_project); }
    else if identified && name == "test_native_object_cache" { passed = sh39_cc_native_objects(gate, source_project); }
    else if identified && name == "verify_sh27_hash_context" { passed = sh39_cc_hash_context(gate); }
    else if identified && name == "test_native_frontend_edges" { passed = sh39_cc_frontend_edges(gate); }
    else if identified && name == "test_frontend_publication" { passed = sh39_cc_frontend_publication(gate, source_project); }
    else { sh39_content_gate_assert(gate, false, "full retained compiler/cache gate not implemented; no subset PASS"); }
    bool unchanged = identified && sh39_content_gate_identity(gate, after, false) && d_buffer_text(before) == d_buffer_text(after) && sh39_cc_authority(gate, name);
    sh39_content_gate_assert(gate, unchanged, "complete compiler SHA-256 unchanged throughout native compiler/cache gate"); passed = passed && unchanged;
    if !passed && gate.failures == 0 { sh39_content_gate_assert(gate, false, "gate aborted before every retained assertion completed"); }
    passed = passed && gate.assertions != 0 && gate.failures == 0 && gate.observations.ok;
    d_put(report, "{\"schema\":\"openc.sh39.compiler_cache_gate.v1\",\"implementation_language\":\"OpenC\",\"legacy_python_invoked\":false,\"partial\":false,\"gate\":"); cli_json_text(report, name);
    d_put(report, ",\"status\":"); if passed { cli_json_text(report, "PASS"); } else { cli_json_text(report, "FAIL"); }
    d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(before)); d_put(report, ",\"source_project\":"); cli_json_text(report, source_project);
    d_put(report, ",\"legacy_authority_sha256\":"); cli_json_text(report, sh39_cc_authority_digest(name));
    d_put(report, ",\"assertions\":"); d_put_usize(report, gate.assertions); d_put(report, ",\"failures\":"); d_put_usize(report, gate.failures);
    d_put(report, ",\"commands\":"); d_put_usize(report, gate.commands); d_put(report, ",\"observations\":["); d_put(report, d_buffer_text(gate.observations)); d_put(report, "]}\n");
    bool written = report.ok && sh39_content_gate_write(sh39_resources_join(output, "report.json"), d_buffer_text(report));
    d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(gate.observations); return passed && written;
}
