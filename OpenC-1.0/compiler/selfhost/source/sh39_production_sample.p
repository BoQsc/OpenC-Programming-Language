import system.memory;
import system.path;
import system.text;

unsafe bool sh39_production_cache_cold(text document) {
    text modes = sh39_library_raw(document, "cache_modes"); text objects = sh39_library_raw(document, "object_cache"); text frontend = sh39_library_raw(document, "frontend_cache");
    text object_enabled = sh39_library_raw(modes, "object_enabled"); text frontend_enabled = sh39_library_raw(modes, "frontend_enabled");
    bool object_cold = (object_enabled == "false" && objects == "") || (object_enabled == "true" && sh39_json_integer(objects, "hits") == 0);
    bool frontend_cold = (frontend_enabled == "false" && frontend == "") || (frontend_enabled == "true" && sh39_json_integer(frontend, "predeclare_hits") == 0 && sh39_json_integer(frontend, "resolution_hits") == 0);
    return sh39_json_valid(document) && sh39_library_field(document, "schema") == "openc.native_build_timings.v1" && sh39_library_field(document, "status") == "PASS" && object_cold && frontend_cold;
}

unsafe bool sh39_production_sample(text tool, text executable, text inputs, text cell, usize workload, usize observation, text chunks, ref f64 seconds) {
    DBuffer name = d_buffer_create(64); d_put(name, "run-"); sh39_retention_pad(name, observation + 1, 2);
    text directory = sh39_reference_path(cell, d_buffer_text(name)); text image = sh39_reference_path(directory, "program.exe"); text timing = sh39_reference_path(directory, "timings.json");
    scope sh28_platform_release_text(directory); scope sh28_platform_release_text(image); scope sh28_platform_release_text(timing);
    usize free_bytes = 0; bool ready = sh39_retention_headroom(cell, free_bytes) && sh39_library_mkdir(directory);
    DBuffer command = d_buffer_create(65536); ready = ready && sh39_production_command(command, tool, executable, inputs, image, timing, workload, chunks);
    Sh39Capture compiled = sh39_capture_create(2097152); compiled.sample_interval_ms = 10;
    bool built = ready && sh39_process_capture_budget(d_buffer_text(command), directory, "", 180000, 536870912, 536870912, compiled) && sh39_benchmark_portfolio_capture_valid(compiled, 536870912, 536870912) && compiled.exit_code == 0;
    DBuffer image_hash = d_buffer_create(65); built = built && cli_workflow_sha256(image, image_hash);
    DBuffer compiler_timings = d_buffer_create(1); bool cold = true;
    if tool == "openc" {
        d_buffer_destroy(compiler_timings); compiler_timings = sh39_library_read(timing, 1048576);
        cold = compiler_timings.ok && sh39_production_cache_cold(d_buffer_text(compiler_timings));
    }
    DBuffer execution_command = d_buffer_create(32768); sh39_host_quote(execution_command, image); Sh39Capture executed = sh39_capture_create(2097152); executed.sample_interval_ms = 10;
    bool ran = built && execution_command.ok && sh39_process_capture_budget(d_buffer_text(execution_command), directory, "", 30000, 536870912, 536870912, executed) && sh39_benchmark_portfolio_capture_valid(executed, 536870912, 536870912) && executed.exit_code == 0 && executed.output.length == 0 && executed.errors.length == 0;
    bool identified = built && sh39_hash_matches(image, d_buffer_text(image_hash)); bool passed = built && cold && ran && identified && compiled.elapsed_ticks != 0 && compiled.ticks_per_second != 0;
    if passed { seconds = cast(f64, compiled.elapsed_ticks) / cast(f64, compiled.ticks_per_second); }
    DBuffer record = d_buffer_create(20971520); d_put(record, "{\"schema\":\"openc.sh39.production_sample.v1\",\"tool\":"); cli_json_text(record, tool); d_put(record, ",\"run\":"); d_put_usize(record, observation + 1); d_put(record, ",\"command\":"); cli_json_text(record, d_buffer_text(command)); d_put(record, ",\"disk_free_bytes_before\":"); d_put_usize(record, free_bytes); d_put(record, ",\"compile\":"); sh39_capture_report(record, compiled);
    d_put(record, ",\"execution\":"); sh39_capture_report(record, executed); d_put(record, ",\"output_sha256\":"); cli_json_text(record, d_buffer_text(image_hash)); d_put(record, ",\"output_unchanged_after_execution\":"); native_put_bool(record, identified); d_put(record, ",\"openc_caches_cold\":"); native_put_bool(record, cold);
    d_put(record, ",\"compiler_timings\":"); if compiler_timings.ok && compiler_timings.length != 0 && sh39_json_valid(d_buffer_text(compiler_timings)) { d_put(record, d_buffer_text(compiler_timings)); } else { d_put(record, "null"); }
    d_put(record, ",\"passed\":"); native_put_bool(record, passed); d_put(record, "}\n");
    DBuffer receipt_name = d_buffer_create(64); d_put(receipt_name, "sample-"); sh39_retention_pad(receipt_name, observation + 1, 2); d_put(receipt_name, ".json"); text receipt = sh39_reference_path(cell, d_buffer_text(receipt_name));
    bool written = record.ok && sh39_write_new(receipt, d_buffer_text(record)); sh28_platform_release_text(receipt);
    bool removed = true; if observation != 0 && ready { removed = sh39_benchmark_portfolio_remove_tree(cell, d_buffer_text(name), 0); }
    d_buffer_destroy(name); d_buffer_destroy(command); d_buffer_destroy(execution_command); d_buffer_destroy(image_hash); d_buffer_destroy(compiler_timings); d_buffer_destroy(record); d_buffer_destroy(receipt_name); sh39_capture_destroy_owner(reinterpret(ptr byte, &compiled)); sh39_capture_destroy_owner(reinterpret(ptr byte, &executed)); return passed && written && removed;
}
