import system.file;
import system.memory;
import system.text;

unsafe bool sh39_cc_native_objects(ref Sh39ContentGate gate, text source_project) {
    text directory = sh39_resources_join(gate.output, "project"); DBuffer document = d_buffer_create(2097152); usize sources = 0;
    bool copied = sh39_cc_snapshot(gate, source_project, directory, document, sources); d_buffer_destroy(document); if !copied { return false; }
    text project = sh39_resources_join(directory, "openc.project.json"); text cache = sh39_resources_join(gate.output, "cache"); status made = sh28_template_create_directory(cache); text prefix = sh39_resources_join(cache, "objects");
    Sh39CacheBuild direct = sh39_cc_build_result(); Sh39CacheBuild cold = sh39_cc_build_result(); Sh39CacheBuild warm = sh39_cc_build_result();
    ptr byte direct_owner = reinterpret(ptr byte, &direct); ptr byte cold_owner = reinterpret(ptr byte, &cold); ptr byte warm_owner = reinterpret(ptr byte, &warm);
    scope sh39_cc_build_destroy(direct_owner); scope sh39_cc_build_destroy(cold_owner); scope sh39_cc_build_destroy(warm_owner);
    bool built = made.ok && sh39_cc_artifact(gate, gate.compiler, project, "direct", false, 32, prefix, direct) && sh39_cc_artifact(gate, gate.compiler, project, "cold", true, 32, prefix, cold) && sh39_cc_artifact(gate, gate.compiler, project, "warm", true, 32, prefix, warm);
    bool counts = built && sh39_cc_counter(cold, "object_cache", "hits", "0") && sh39_cc_counter(cold, "object_cache", "misses", "32") && sh39_cc_counter(cold, "object_cache", "publish_failures", "0") &&
        sh39_cc_counter(cold, "object_cache", "prepare_parallel", "true") && sh39_cc_counter(cold, "object_cache", "publish_parallel", "true") &&
        sh39_cc_counter(cold, "frontend_cache", "prepare_parallel", "true") && sh39_cc_counter(cold, "frontend_cache", "identity_parallel", "true") &&
        sh39_cc_counter(warm, "object_cache", "hits", "32") && sh39_cc_counter(warm, "object_cache", "misses", "0") &&
        sh39_cc_counter(warm, "object_cache", "prepare_parallel", "false") && sh39_cc_counter(warm, "object_cache", "publish_parallel", "false") &&
        sh39_cc_counter(warm, "frontend_cache", "prepare_parallel", "false") && sh39_cc_counter(warm, "frontend_cache", "identity_parallel", "false");
    DBuffer expected = d_buffer_create(32); d_put_usize(expected, sources);
    counts = counts && sh39_cc_counter(warm, "object_cache", "flow_sources_skipped", d_buffer_text(expected)) && sh39_cc_counter(warm, "object_cache", "acceptance_sources_skipped", d_buffer_text(expected)) &&
        sh39_cc_counter(warm, "frontend_cache", "predeclare_hits", d_buffer_text(expected)) && sh39_cc_counter(warm, "frontend_cache", "resolution_hits", d_buffer_text(expected)); d_buffer_destroy(expected);
    sh39_content_gate_assert(gate, counts, "all original cold/warm object and frontend parallelism, publication and full source-skip/hit counts");
    DBuffer candidate = d_buffer_create(65); bool fixed = counts && sh39_cc_hash(gate.compiler, 33554432, candidate) && d_buffer_text(candidate) == d_buffer_text(direct.hash) && d_buffer_text(direct.hash) == d_buffer_text(cold.hash) && d_buffer_text(direct.hash) == d_buffer_text(warm.hash);
    d_buffer_destroy(candidate); sh39_content_gate_assert(gate, fixed, "direct/cold/warm complete images each SHA-equal exact supplied compiler snapshot"); if !fixed { return false; }
    if !sh39_cc_object_manifest(gate, project, prefix, d_buffer_text(direct.hash)) || !sh39_cc_object_corruptions(gate, project, prefix, d_buffer_text(direct.hash), sources) ||
        !sh39_cc_frontend_corruptions(gate, project, prefix, d_buffer_text(direct.hash)) { return false; }
    text main = sh39_resources_join(directory, "source/main.p"); DBuffer original = d_buffer_create(1048576); bool loaded = sh39_content_gate_read(main, 1048576, original);
    bool edited = loaded && sh39_cc_object_edits(gate, project, prefix, main, original, d_buffer_text(cold.hash), sources);
    bool diagnosed = edited && sh39_cc_object_diagnostics(gate, project, prefix, main, original, d_buffer_text(direct.hash)); d_buffer_destroy(original); if !diagnosed { return false; }
    text race = sh39_resources_join(gate.output, "race"); status race_directory = sh28_template_create_directory(race); text race_prefix = sh39_resources_join(race, "objects");
    bool writers = race_directory.ok && sh39_cc_writers(gate, project, race_prefix, d_buffer_text(direct.hash));
    Sh39CacheBuild recovered = sh39_cc_build_result(); bool recovered_ok = writers && sh39_cc_artifact(gate, gate.compiler, project, "after-concurrent-writers", true, 32, race_prefix, recovered) && sh39_cc_counter(recovered, "object_cache", "hits", "32") && d_buffer_text(recovered.hash) == d_buffer_text(direct.hash);
    sh39_content_gate_assert(gate, recovered_ok, "both concurrent shared-cache writers and final warm reread preserve exact direct image and all 32 hits"); ptr byte recovered_owner = reinterpret(ptr byte, &recovered); sh39_cc_build_destroy(recovered_owner); return recovered_ok;
}
