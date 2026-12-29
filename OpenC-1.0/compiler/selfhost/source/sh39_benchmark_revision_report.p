import system.memory;
import system.text;

unsafe void sh39_benchmark_revision_rounded(ref DBuffer report, f64 seconds) {
    i64 micros = 0;
    if !sh39_benchmark_revision_round6(seconds, micros) { report.ok = false; return; }
    sh39_benchmark_portfolio_number(report, cast(f64, micros) / 1000000.0);
}

unsafe void sh39_benchmark_revision_flat(ref DBuffer report, ref Sh39Capture capture, text prefix) {
    d_put(report, ",\""); d_put(report, prefix); d_put(report, "exit_code\":");
    if capture.exit_observed { sh39_workflow_put_i32(report, capture.exit_code); } else { d_put(report, "null"); }
    d_put(report, ",\""); d_put(report, prefix); d_put(report, "timed_out\":"); native_put_bool(report, capture.timed_out);
    d_put(report, ",\""); d_put(report, prefix); d_put(report, "memory_limit_exceeded\":"); native_put_bool(report, capture.memory_exceeded);
    d_put(report, ",\""); d_put(report, prefix); d_put(report, "stdout_truncated\":"); native_put_bool(report, capture.output_exceeded && capture.output.length == capture.output.capacity);
    d_put(report, ",\""); d_put(report, prefix); d_put(report, "stderr_truncated\":"); native_put_bool(report, capture.output_exceeded && capture.errors.length == capture.errors.capacity);
}

unsafe void sh39_benchmark_revision_summary(ref DBuffer report, ptr byte metrics, usize side, usize count) {
    if count == 0 { d_put(report, "{\"runs\":0}"); return; }
    ptr f64 values = reinterpret(ptr f64, memory.alloc(31 * 8)); if values == null { report.ok = false; return; }
    scope memory.free(reinterpret(ptr byte, values)); usize index = 0; usize private_bytes = 0; usize job_bytes = 0; usize working_bytes = 0;
    while index < count {
        usize offset = (side * 31 + index) * 32; *(values + index) = *reinterpret(ptr f64, metrics + offset);
        usize measured = read_usize(metrics, offset + 8); if measured > private_bytes { private_bytes = measured; }
        measured = read_usize(metrics, offset + 16); if measured > job_bytes { job_bytes = measured; }
        measured = read_usize(metrics, offset + 24); if measured > working_bytes { working_bytes = measured; }
        index = index + 1;
    }
    f64 median = sh39_benchmark_portfolio_median(values, count);
    d_put(report, "{\"runs\":"); d_put_usize(report, count); d_put(report, ",\"minimum_seconds\":"); sh39_benchmark_revision_rounded(report, *values);
    d_put(report, ",\"median_seconds\":"); sh39_benchmark_revision_rounded(report, median);
    d_put(report, ",\"p95_seconds\":"); sh39_benchmark_revision_rounded(report, *(values + (count * 95 + 99) / 100 - 1));
    d_put(report, ",\"maximum_seconds\":"); sh39_benchmark_revision_rounded(report, *(values + count - 1));
    d_put(report, ",\"raw_seconds\":["); index = 0;
    while index < count {
        if index != 0 { d_put_byte(report, 44); }
        sh39_benchmark_portfolio_number(report, *reinterpret(ptr f64, metrics + (side * 31 + index) * 32)); index = index + 1;
    }
    d_put(report, "],\"peak_private_bytes\":"); d_put_usize(report, private_bytes);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, job_bytes);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, working_bytes); d_put_byte(report, 125);
}

unsafe bool sh39_benchmark_revision_comparison(ref Sh39BenchmarkRevisionOptions options, ptr byte metrics, usize count,
    bool same, text image_hash, ref DBuffer report, ref bool gain) {
    ptr f64 deltas = reinterpret(ptr f64, memory.alloc(31 * 8)); if deltas == null { return false; }
    scope memory.free(reinterpret(ptr byte, deltas)); usize index = 0; usize wins = 0; usize ties = 0; bool valid = count == options.pairs;
    DBuffer raw = d_buffer_create(4096);
    while index < count {
        f64 baseline = *reinterpret(ptr f64, metrics + index * 32);
        f64 candidate = *reinterpret(ptr f64, metrics + (31 + index) * 32); i64 micros = 0;
        valid = sh39_benchmark_revision_round6(candidate - baseline, micros) && valid;
        *(deltas + index) = cast(f64, micros) / 1000000.0;
        if micros < 0 { wins = wins + 1; } else if micros == 0 { ties = ties + 1; }
        if index != 0 { d_put_byte(raw, 44); } sh39_benchmark_portfolio_number(raw, *(deltas + index)); index = index + 1;
    }
    f64 median = sh39_benchmark_portfolio_median(deltas, count); gain = valid && sh39_benchmark_revision_gain(median, wins, options.pairs);
    d_put(report, "{\"pairs\":"); d_put_usize(report, options.pairs); d_put(report, ",\"completed_pairs\":"); d_put_usize(report, count);
    d_put(report, ",\"baseline\":"); sh39_benchmark_revision_summary(report, metrics, 0, count);
    d_put(report, ",\"candidate\":"); sh39_benchmark_revision_summary(report, metrics, 1, count);
    d_put(report, ",\"candidate_minus_baseline_seconds\":["); d_put(report, d_buffer_text(raw)); d_put(report, "],\"median_paired_delta_seconds\":");
    sh39_benchmark_revision_rounded(report, median); d_put(report, ",\"candidate_wins\":"); d_put_usize(report, wins);
    d_put(report, ",\"ties\":"); d_put_usize(report, ties); d_put(report, ",\"candidate_losses\":"); d_put_usize(report, count - wins - ties);
    d_put(report, ",\"output_sha256\":"); if same && count != 0 { sh39_json_text(report, image_hash); } else { d_put(report, "null"); } d_put_byte(report, 125);
    d_buffer_destroy(raw); return valid && report.ok;
}
