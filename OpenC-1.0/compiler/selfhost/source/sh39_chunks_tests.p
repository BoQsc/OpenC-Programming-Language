import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_chunks_timing_fixture() {
    return "{\"status\":\"PASS\",\"source_files\":4,\"source_bytes\":206637,\"parallel_source_chunks\":2,\"parallel_flow_workers\":2,\"flow_threads_launched\":true,\"source_chunks_policy\":\"explicit_or_default\",\"phase_accounting\":\"wall_elapsed_with_acceptance_in_lowering\",\"validation_profile\":{\"acceptance_time_basis\":\"summed_worker_elapsed\",\"flow_group_time_basis\":\"summed_worker_elapsed\"},\"native_parallel_profile\":{\"launch_completed\":true,\"workers_wall_ms\":400,\"merge_wall_ms\":0,\"chunk_walls_ms\":[350,300,0,0],\"critical_chunk\":{\"first_source\":0,\"end_source_exclusive\":1,\"wall_ms\":350,\"lex_parse_ms\":0,\"index_ms\":20,\"acceptance_ms\":160,\"expression_ms\":120,\"assignment_ms\":90,\"calls_ms\":10,\"ir_lower_ms\":70,\"native_emit_ms\":50,\"type_queries\":300,\"type_cache_hits\":100,\"type_uncached\":200,\"type_failures\":0,\"assignment_type_queries\":100,\"assignment_type_cache_hits\":40,\"assignment_type_uncached\":60}},\"declaration_profile\":{\"enabled\":true,\"parse_retained_ms\":300,\"source_reread_ms\":0,\"predeclare_ms\":0,\"source_read_ms\":0,\"lex_ms\":100,\"parse_ms\":200,\"compact_ms\":0},\"type_query_profile\":{\"enabled\":true,\"validation_queries\":500,\"validation_cache_hits\":100,\"validation_uncached\":400,\"validation_distinct_uncached\":300,\"validation_repeated_uncached\":100,\"validation_failures\":0,\"validation_uncached_by_kind\":{\"name\":200,\"literal\":0,\"unary\":0,\"binary\":100,\"assignment\":0,\"call\":0,\"other\":100},\"assignment_queries\":180,\"assignment_cache_hits\":70,\"assignment_uncached\":110,\"assignment_distinct_uncached\":80,\"assignment_repeated_uncached\":30}}";
}

unsafe bool sh39_chunks_accounting_contracts() {
    text original = sh39_chunks_timing_fixture(); bool passed = sh39_chunks_accounting(original, true, "2") && !sh39_chunks_accounting(original, false, "2");
    text before = "\"parse_retained_ms\":300\0\"validation_distinct_uncached\":300\0\"validation_uncached\":400\0\"name\":200\0\"assignment_ms\":90\0\"parallel_flow_workers\":2\0\"status\":\"PASS\"\0[350,300,0,0]\0\"launch_completed\":true\0\"parallel_source_chunks\":2\0\"other\":100\0\"enabled\":true\0\"type_queries\":300\0\"native_emit_ms\":50\0\"validation_queries\":500\0\"assignment_repeated_uncached\":30\0\"source_files\":4\0\"source_bytes\":206637\0";
    text after = "\"parse_retained_ms\":100\0\"validation_distinct_uncached\":0\0\"validation_uncached\":399\0\"name\":199\0\"assignment_ms\":170\0\"parallel_flow_workers\":4\0\"status\":\"FAIL\"\0[350,300,9,0]\0\"launch_completed\":\"true\"\0\"parallel_source_chunks\":4\0\"unknown\":100\0\"enabled\":\"true\"\0\"type_queries\":-1\0\"native_emit_ms\":50.5\0\"validation_queries\":299\0\"assignment_repeated_uncached\":31\0\"source_files\":true\0\"source_bytes\":\"206637\"\0";
    DBuffer changed = d_buffer_create(16384); usize index = 0;
    while index < 18 { changed.length = 0; sh39_library_replace(changed, original, sh39_ci_table_value(before, index), sh39_ci_table_value(after, index)); passed = changed.ok && d_buffer_text(changed) != original && !sh39_chunks_accounting(d_buffer_text(changed), true, "2") && passed; index = index + 1; }
    DBuffer auto_mode = d_buffer_create(16384); DBuffer four = d_buffer_create(16384); DBuffer boundary = d_buffer_create(16384);
    sh39_library_replace(auto_mode, original, "explicit_or_default", "auto"); sh39_library_replace(four, d_buffer_text(auto_mode), "\"parallel_source_chunks\":2", "\"parallel_source_chunks\":4");
    passed = auto_mode.ok && four.ok && sh39_chunks_accounting(d_buffer_text(four), true, "auto") && passed;
    sh39_library_replace(boundary, d_buffer_text(four), "\"parse_retained_ms\":300", "\"parse_retained_ms\":75"); passed = boundary.ok && sh39_chunks_accounting(d_buffer_text(boundary), true, "auto") && passed;
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(boundary), "\"parse_retained_ms\":75", "\"parse_retained_ms\":74"); passed = changed.ok && !sh39_chunks_accounting(d_buffer_text(changed), true, "auto") && passed;
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(auto_mode), "\"source_bytes\":206637", "\"source_bytes\":3145729"); passed = changed.ok && sh39_chunks_accounting(d_buffer_text(changed), true, "auto") && passed;
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(auto_mode), "\"source_bytes\":206637", "\"source_bytes\":4194305"); passed = changed.ok && !sh39_chunks_accounting(d_buffer_text(changed), true, "auto") && passed;
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(auto_mode), "\"source_files\":4", "\"source_files\":257"); passed = changed.ok && sh39_chunks_accounting(d_buffer_text(changed), true, "auto") && passed;
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(four), "\"source_files\":4", "\"source_files\":256"); passed = changed.ok && sh39_chunks_accounting(d_buffer_text(changed), true, "auto") && passed;
    changed.length = 0; sh39_library_replace(changed, d_buffer_text(four), "\"source_files\":4", "\"source_files\":257"); passed = changed.ok && !sh39_chunks_accounting(d_buffer_text(changed), true, "auto") && passed;
    d_buffer_destroy(changed); d_buffer_destroy(auto_mode); d_buffer_destroy(four); d_buffer_destroy(boundary); return passed;
}

unsafe bool sh39_chunks_protocol_contracts() {
    DBuffer machine = d_buffer_create(1024); bool passed = sh39_chunks_machine("ACCEPTANCE_ERROR binary 0 1\nOpenC Windows artifact: FAIL (exe)\n", machine) && d_buffer_text(machine) == "ACCEPTANCE_ERROR binary 0 1\n";
    machine.length = 0; passed = !sh39_chunks_machine("ACCEPTANCE_ERROR binary 0 1\n", machine) && machine.length == 0 && passed;
    passed = !sh39_chunks_machine("OpenC Windows artifact: FAIL (exe)\n", machine) && machine.length == 0 && passed;
    passed = !sh39_chunks_machine("ACCEPTANCE_ERROR binary 0 1\nOpenC Windows artifact: FAIL (exe)\nOpenC Windows artifact: FAIL (exe)\n", machine) && machine.length == 0 && passed;
    Sh39Capture capture = sh39_capture_create(1024); capture.launched = true; capture.complete = true; capture.guarded_before_execution = true; capture.exit_observed = true; capture.exit_code = 1;
    capture.private_limit = 536870912; capture.job_private_limit = 536870912; capture.working_set_limit = 536870912; capture.peak_private = 1; capture.peak_working_set = 1; capture.peak_job_private = 1; capture.sample_interval_ms = 10;
    passed = sh39_benchmark_guard_valid(capture, 536870912, 536870912) && !sh39_benchmark_portfolio_capture_valid(capture, 536870912, 536870912) && passed;
    capture.exit_code = 0; passed = sh39_benchmark_portfolio_capture_valid(capture, 536870912, 536870912) && passed;
    capture.memory_exceeded = true; passed = !sh39_benchmark_guard_valid(capture, 536870912, 536870912) && passed;
    capture.memory_exceeded = false; capture.peak_job_private = 536870913; passed = !sh39_benchmark_guard_valid(capture, 536870912, 536870912) && passed;
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(machine); return passed;
}

unsafe bool sh39_chunks_request_contracts() {
    text request = "{\"schema\":\"openc.sh39.native_chunks_request.v1\",\"root\":\".\",\"compiler\":\"openc.exe\",\"output\":\"proof.json\",\"source_chunks\":2,\"profile_type_queries\":false}";
    bool passed = sh39_chunks_shape(request); text before = "\"source_chunks\":2\0\"source_chunks\":2\0\"source_chunks\":2\0\"source_chunks\":2\0\"source_chunks\":2\0\"profile_type_queries\":false\0\"profile_type_queries\":false\0\"root\":\".\"\0\"compiler\":\"openc.exe\"\0\"output\":\"proof.json\"\0\"source_chunks\":2\0\"output\":\0";
    text after = "\"source_chunks\":1\0\"source_chunks\":8\0\"source_chunks\":2.5\0\"source_chunks\":\"2\"\0\"source_chunks\":null\0\"profile_type_queries\":\"false\"\0\"profile_type_queries\":null\0\"root\":true\0\"compiler\":\"\"\0\"output\":\"\"\0\"source_chunks\":2,\"source_chunks\":2\0\"unknown\":\0";
    DBuffer changed = d_buffer_create(4096); usize index = 0; while index < 12 { changed.length = 0; sh39_library_replace(changed, request, sh39_ci_table_value(before, index), sh39_ci_table_value(after, index)); passed = changed.ok && d_buffer_text(changed) != request && !sh39_chunks_shape(d_buffer_text(changed)) && passed; index = index + 1; }
    changed.length = 0; sh39_library_replace(changed, request, "\"source_chunks\":2", "\"source_chunks\":4"); passed = changed.ok && sh39_chunks_shape(d_buffer_text(changed)) && passed;
    changed.length = 0; sh39_library_replace(changed, request, "\"source_chunks\":2", "\"source_chunks\":\"auto\""); passed = changed.ok && sh39_chunks_shape(d_buffer_text(changed)) && passed; d_buffer_destroy(changed); return passed;
}

unsafe i32 sh39_chunks_check_command() {
    if process.argument_count() != 2 { return 64; }
    if !sh39_chunks_accounting_contracts() || !sh39_chunks_request_contracts() || !sh39_chunks_protocol_contracts() { io.error("native chunks request/timing contracts: FAIL\n"); return 1; }
    io.println("native chunks request/timing contracts: PASS"); return 0;
}
