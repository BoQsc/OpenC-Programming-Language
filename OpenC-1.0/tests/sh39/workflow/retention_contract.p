import system.io;

unsafe void sh39_retention_fixture_measurement(ref DBuffer report, usize ticks, usize mutation, bool runtime) {
    d_put(report, "{\"launched\":true,\"supervision_complete\":true,\"guarded_before_execution\":true,\"timed_out\":false,\"memory_limit_exceeded\":false,\"output_limit_exceeded\":false,\"exit_code\":");
    if mutation == 7 { d_put(report, "null"); } else { d_put(report, "0"); }
    d_put(report, ",\"elapsed_ticks\":"); d_put_usize(report, ticks); d_put(report, ",\"ticks_per_second\":");
    if mutation == 4 { d_put(report, "0"); } else { d_put(report, "10000000"); }
    if mutation != 34 {
        d_put(report, ",\"sample_interval_ms\":");
        if mutation == 33 { d_put(report, "5"); } else if mutation == 35 { d_put(report, "0"); }
        else if mutation == 36 { d_put(report, "1001"); } else if mutation == 37 { d_put(report, "1000"); }
        else if mutation == 38 { d_put(report, "1"); } else { d_put(report, "10"); }
    }
    if mutation != 19 {
        d_put(report, ",\"private_limit_bytes\":");
        if mutation == 17 { d_put(report, "268435456"); } else if mutation == 25 { d_put(report, "1073741824"); } else { d_put(report, "536870912"); }
    }
    if mutation != 40 { d_put(report, ",\"job_private_limit_bytes\":536870912"); }
    d_put(report, ",\"root_only_process_limit\":"); if mutation == 39 { d_put(report, "true"); } else { d_put(report, "false"); }
    d_put(report, ",\"private_limit_enforcement\":");
    if mutation == 39 { cli_json_text(report, "sampled-root-only"); } else { cli_json_text(report, "hard-inherited-process-before-resume"); }
    d_put(report, ",\"job_limit_enforcement\":\"hard-job-before-resume\"");
    if mutation != 20 {
        d_put(report, ",\"working_set_limit_bytes\":");
        if mutation == 18 { d_put(report, "67108864"); } else if mutation == 25 { d_put(report, "1073741824"); } else { d_put(report, "536870912"); }
    }
    d_put(report, ",\"sampled_peak_private_bytes\":");
    if mutation == 11 { d_put(report, "536870913"); } else if mutation == 32 { d_put(report, "536870912"); } else { d_put(report, "300000000"); }
    d_put(report, ",\"peak_job_private_bytes\":");
    if mutation == 27 { d_put(report, "536870913"); } else if mutation == 32 { d_put(report, "536870912"); } else { d_put(report, "400000000"); }
    d_put(report, ",\"peak_working_set_bytes\":");
    if mutation == 26 { d_put(report, "536870913"); } else if mutation == 32 { d_put(report, "536870912"); } else { d_put(report, "71000000"); }
    d_put(report, ",\"stdout_hex\":");
    if runtime { d_put(report, "\"534832375f52554e54494d455f4f4b0a\""); } else { d_put(report, "\"\""); }
    d_put(report, ",\"stderr_hex\":\"\"}");
}

unsafe void sh39_retention_fixture_compile(ref DBuffer report, usize ticks, usize mutation) {
    d_put(report, "{\"compile_passed\":true,\"execution_pending\":true,\"output_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\",\"measurement\":");
    if mutation == 12 { d_put(report, "{}"); } else { sh39_retention_fixture_measurement(report, ticks, mutation, false); } d_put(report, "}");
}

unsafe void sh39_retention_fixture_execution(ref DBuffer report, usize mutation, bool runtime) {
    d_put(report, "{\"passed\":true,\"executable_unchanged\":true,\"payload_matches\":true,\"execution_pending\":");
    if mutation == 13 { d_put(report, "true"); } else { d_put(report, "false"); }
    d_put(report, ",\"measurement\":"); sh39_retention_fixture_measurement(report, 10, mutation, runtime); d_put(report, "}");
}

unsafe DBuffer sh39_retention_fixture_report(usize mutation) {
    DBuffer report = d_buffer_create(2097152);
    d_put(report, "{\"schema\":\"openc.sh39.native_retention.v1\",\"status\":\"PASS\",\"partial\":false,\"historical_measurements_reused\":false,\"source_and_compiler_unchanged\":");
    if mutation == 8 { d_put(report, "false"); } else { d_put(report, "true"); }
    d_put(report, ",\"required_workloads\":5,\"completed_workloads\":5,\"passed_workloads\":5,\"pairs_per_workload\":31,\"baseline_sha256\":");
    if mutation == 9 { cli_json_text(report, "wrong"); } else { cli_json_text(report, sh39_retention_baseline_digest()); }
    if mutation != 16 {
        if mutation != 28 {
            d_put(report, ",\"effective_private_limit_bytes\":"); if mutation == 21 { d_put(report, "268435456"); } else { d_put(report, "536870912"); }
        }
        if mutation != 29 {
            d_put(report, ",\"effective_working_set_limit_bytes\":"); if mutation == 22 { d_put(report, "67108864"); } else { d_put(report, "536870912"); }
        }
        if mutation != 30 {
            d_put(report, ",\"original_private_limit_bytes\":"); if mutation == 23 { d_put(report, "268435456"); } else { d_put(report, "536870912"); }
        }
        if mutation != 31 {
            d_put(report, ",\"original_working_set_limit_bytes\":"); if mutation == 24 { d_put(report, "67108864"); } else { d_put(report, "536870912"); }
        }
    }
    d_put(report, ",\"workloads\":["); usize workload = 0;
    while workload < 5 {
        if workload != 0 { d_put(report, ","); }
        d_put(report, "{\"name\":"); usize selected = workload; if mutation == 14 { selected = 0; } cli_json_text(report, sh39_retention_name(selected));
        d_put(report, ",\"status\":\"PASS\",\"golden_inputs_match\":true,\"inputs_unchanged\":true,\"required_pairs\":");
        if mutation == 1 { d_put(report, "30"); } else { d_put(report, "31"); }
        d_put(report, ",\"completed_pairs\":31,\"passed_pairs\":31,\"ticks_per_second\":10000000,\"maximum_ratio\":1.05,\"noise_floor_waiver\":");
        if mutation == 15 { d_put(report, "true"); } else { d_put(report, "false"); }
        d_put(report, ",\"baseline_median_ticks\":100,\"candidate_median_ticks\":");
        if mutation == 5 { d_put(report, "106"); } else if mutation == 6 { d_put(report, "104"); } else { d_put(report, "105"); }
        d_put(report, ",\"pairs\":["); usize pair = 0; usize pairs = 31; if mutation == 2 { pairs = 30; }
        while pair < pairs {
            if pair != 0 { d_put(report, ","); }
            d_put(report, "{\"pair\":"); d_put_usize(report, pair + 1); d_put(report, ",\"order\":");
            if pair % 2 == 0 || mutation == 3 { d_put(report, "[\"baseline\",\"candidate\"]"); } else { d_put(report, "[\"candidate\",\"baseline\"]"); }
            d_put(report, ",\"passed\":"); if mutation == 10 && pair == 30 { d_put(report, "false"); } else { d_put(report, "true"); }
            d_put(report, ",\"both_compiled_before_either_execution\":true,\"execution_pending\":false,\"baseline_compile\":"); sh39_retention_fixture_compile(report, 100, mutation);
            d_put(report, ",\"candidate_compile\":"); sh39_retention_fixture_compile(report, 105, mutation);
            d_put(report, ",\"baseline_execution\":"); sh39_retention_fixture_execution(report, mutation, workload == 4);
            d_put(report, ",\"candidate_execution\":"); sh39_retention_fixture_execution(report, mutation, workload == 4);
            d_put(report, "}"); pair = pair + 1;
        }
        d_put(report, "]}"); workload = workload + 1;
    }
    d_put(report, "]}"); return report;
}

unsafe bool sh39_retention_fixture_contract() {
    usize mutation = 0;
    while mutation < 41 {
        DBuffer report = sh39_retention_fixture_report(mutation);
        bool valid = report.ok && sh39_retention_report_valid(d_buffer_text(report)); d_buffer_destroy(report);
        if valid != (mutation == 0 || mutation == 32) { io.print("retention report mutation failed: "); io.println(mutation); return false; }
        mutation = mutation + 1;
    }
    return true;
}
