import system.memory;
import system.text;

unsafe bool sh39_cc_retry(ref Sh39ContentGate gate, text source_project) {
    text directory = sh39_resources_join(gate.output, "compiler-input"); DBuffer project = d_buffer_create(2097152); usize count = 0;
    bool prepared = sh39_cc_snapshot(gate, source_project, directory, project, count); d_buffer_destroy(project);
    text call = "ok = native_object_cache_read_hit(options.cache_prefix,\n                    partition, partitions, context, entry_module, cache);";
    prepared = prepared && sh39_cc_mutate(sh39_resources_join(directory, "source/backend_native_object_cache.p"), call, "ok = false;");
    sh39_content_gate_assert(gate, prepared, "exactly one retained late-cache-read fault anchor replaced in isolated source snapshot"); if !prepared { return false; }
    text compiler = ""; text project_path = sh39_resources_join(directory, "openc.project.json"); DBuffer fixed_hash = d_buffer_create(65);
    bool closed = sh39_cc_fault_chain(gate, project_path, "fault", false, compiler, fixed_hash);
    DBuffer direct_timing = d_buffer_create(2097152); DBuffer direct_hash = d_buffer_create(65);
    bool direct = closed && sh39_cc_compiler_build(gate, compiler, project_path, sh39_resources_join(gate.output, "direct.exe"), true, direct_timing, direct_hash);
    DBuffer cold_timing = d_buffer_create(2097152); DBuffer cold_hash = d_buffer_create(65); text output = sh39_resources_join(gate.output, "cached.exe");
    bool cold = direct && sh39_cc_compiler_build(gate, compiler, project_path, output, false, cold_timing, cold_hash);
    text misses = sh39_json_field(sh39_json_field(d_buffer_text(cold_timing), "object_cache"), "misses"); cold = cold && misses == "32";
    sh39_content_gate_assert(gate, cold, "fault compiler cold ordinary build misses all 32 object partitions");
    text bundle = sh39_resources_join(gate.output, "cached.exe.openc-cache/objects.bundle"); DBuffer before = d_buffer_create(65); DBuffer after = d_buffer_create(65);
    bool hashed = cold && sh39_cc_hash(bundle, 33554432, before); DBuffer retry_timing = d_buffer_create(2097152); DBuffer retry_hash = d_buffer_create(65);
    bool retried = hashed && sh39_cc_compiler_build(gate, compiler, project_path, output, false, retry_timing, retry_hash);
    text timings = d_buffer_text(retry_timing); text direct_work = sh39_json_field(d_buffer_text(direct_timing), "work"); text retry_work = sh39_json_field(timings, "work");
    bool assertions = retried && sh39_json_field(timings, "object_cache_retries") == "1" && sh39_json_field(timings, "object_cache") == "" &&
        sh39_json_field(retry_work, "functions") != "" && sh39_json_field(retry_work, "functions") == sh39_json_field(direct_work, "functions") &&
        sh39_cc_hash(bundle, 33554432, after) && d_buffer_text(before) == d_buffer_text(after) &&
        d_buffer_text(direct_hash) == d_buffer_text(cold_hash) && d_buffer_text(direct_hash) == d_buffer_text(retry_hash) && d_buffer_text(direct_hash) == d_buffer_text(fixed_hash);
    sh39_content_gate_assert(gate, assertions, "one full validating retry, no cache/source skips, direct function count, storage unmodified and all images equal fault fixed point");
    d_buffer_destroy(fixed_hash); d_buffer_destroy(direct_timing); d_buffer_destroy(direct_hash); d_buffer_destroy(cold_timing); d_buffer_destroy(cold_hash);
    d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(retry_timing); d_buffer_destroy(retry_hash); return assertions;
}
