import system.io;
import system.process;
import system.text;

unsafe void sh39_assessment_worker_proof(ref DBuffer report, usize chunks, usize mib) {
    d_put(report, "{\"status\":\"PASS\",\"source_chunks\":"); d_put_usize(report, chunks);
    d_put(report, ",\"compiler_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"results\":{");
    text[3] names = {"control_flow", "large_functions", "selfhost"}; usize index = 0;
    while index < 3 { if index != 0 { d_put_byte(report, 44); } cli_json_text(report, names[index]); d_put_byte(report, 58); sh39_worker_tradeoff_test_case(mib, report); index = index + 1; }
    d_put(report, "}}");
}

unsafe bool sh39_assessment_worker_contracts() {
    DBuffer two = d_buffer_create(8192); DBuffer four = d_buffer_create(8192); DBuffer changed = d_buffer_create(8192); DBuffer report = d_buffer_create(32768); bool passed = true; usize scenario = 0;
    while scenario < 6 {
        two.length = 0; four.length = 0; changed.length = 0; report.length = 0;
        sh39_assessment_worker_proof(two, 2, 200); usize peak = 219; if scenario == 0 { peak = 240; } sh39_assessment_worker_proof(four, 4, peak);
        text selected = d_buffer_text(two);
        if scenario == 2 { sh39_library_replace(changed, selected, "\"byte_exact\":true", "\"byte_exact\":false"); selected = d_buffer_text(changed); }
        if scenario == 3 { sh39_library_replace(changed, selected, "\"compiler_sha256\":\"a", "\"compiler_sha256\":\"b"); selected = d_buffer_text(changed); }
        if scenario == 4 { sh39_library_replace(changed, selected, "\"peak_job_private_bytes\":", "\"missing_peak\":"); selected = d_buffer_text(changed); }
        if scenario == 5 { sh39_library_replace(changed, selected, "\"status\":\"PASS\"", "\"status\":\"FAIL\""); selected = d_buffer_text(changed); }
        bool accepted = sh39_worker_tradeoff_advisory(selected, d_buffer_text(four), 32, 128, report); d_put_byte(report, 125);
        passed = passed && accepted == (scenario < 2) && report.ok && sh39_json_valid(d_buffer_text(report));
        if scenario < 2 {
            usize expected = 0; if scenario == 1 { expected = 3; }
            passed = passed && sh39_json_integer(d_buffer_text(report), "advisory_warning_count") == expected && sh39_library_raw(d_buffer_text(report), "comparison_complete") == "true";
            text threshold = "false"; if scenario == 0 { threshold = "true"; }
            passed = passed && sh39_library_raw(d_buffer_text(report), "historical_threshold_met") == threshold;
        }
        scenario = scenario + 1;
    }
    d_buffer_destroy(two); d_buffer_destroy(four); d_buffer_destroy(changed); d_buffer_destroy(report); return passed;
}

unsafe bool sh39_assessment_request_contracts() {
    text baseline = "{\"schema\":\"openc.sh39.flow_baseline_request.v1\",\"root\":\".\",\"baseline_ref\":\"fd4f630\",\"seed\":\"seed.exe\",\"seed_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"output\":\"fresh\"}";
    text fallback = "{\"schema\":\"openc.sh39.flow_fallback_request.v1\",\"root\":\".\",\"baseline\":\"baseline.exe\",\"candidate\":\"candidate.exe\",\"output\":\"fresh.json\"}";
    DBuffer changed = d_buffer_create(4096);
    bool passed = sh39_flow_baseline_shape(baseline) && sh39_flow_fallback_shape(fallback);
    text[6] fields = {"root", "baseline_ref", "seed", "seed_sha256", "output", "schema"}; usize index = 0;
    while index < 6 {
        DBuffer needle = d_buffer_create(64); cli_json_text(needle, fields[index]); d_put_byte(needle, 58); changed.length = 0;
        sh39_library_replace(changed, baseline, d_buffer_text(needle), "\"unknown\":"); passed = passed && needle.ok && changed.ok && !sh39_flow_baseline_shape(d_buffer_text(changed));
        d_buffer_destroy(needle); index = index + 1;
    }
    text[5] fallback_fields = {"root", "baseline", "candidate", "output", "schema"}; index = 0;
    while index < 5 {
        DBuffer needle = d_buffer_create(64); cli_json_text(needle, fallback_fields[index]); d_put_byte(needle, 58); changed.length = 0;
        sh39_library_replace(changed, fallback, d_buffer_text(needle), "\"unknown\":"); passed = passed && needle.ok && changed.ok && !sh39_flow_fallback_shape(d_buffer_text(changed));
        d_buffer_destroy(needle); index = index + 1;
    }
    changed.length = 0; sh39_library_replace(changed, sh39_parallel_test_request(), "native_parallel_request.v1", "native_parallel_request.v2"); passed = passed && changed.ok && sh39_parallel_shape(d_buffer_text(changed));
    changed.length = 0; sh39_library_replace(changed, sh39_flow_test_request(), "flow_parallel_request.v1", "flow_parallel_request.v2"); passed = passed && changed.ok && sh39_flow_shape(d_buffer_text(changed));
    d_buffer_destroy(changed); return passed;
}

unsafe i32 sh39_assessment_check_command() {
    if process.argument_count() != 2 { return 64; }
    if !sh39_assessment_contracts() || !sh39_assessment_worker_contracts() || !sh39_assessment_request_contracts() { io.error("assessment policy v2: FAIL\n"); return 1; }
    io.println("assessment policy v2: 128 decisions, 6 proof outcomes and 15 request shapes PASS"); return 0;
}
