import system.memory;
import system.text;

unsafe void sh39_benchmark_portfolio_number(ref DBuffer target, f64 value) {
    if value == 0.0 { d_put(target, "0.0"); return; }
    if value != value || value > 1.7976931348623157e308 || value < -1.7976931348623157e308 { target.ok = false; return; }
    if value < 0.0 { d_put_byte(target, 45); value = -value; }
    i32 exponent = 0;
    while value >= 10.0 { value = value / 10.0; exponent = exponent + 1; }
    while value < 1.0 { value = value * 10.0; exponent = exponent - 1; }
    usize digit = 0;
    while digit < 17 {
        usize whole = 0; while value >= 1.0 && whole < 9 { value = value - 1.0; whole = whole + 1; }
        d_put_byte(target, cast(u8, whole + 48)); digit = digit + 1;
        value = value * 10.0;
        if digit == 1 { d_put_byte(target, 46); if value == 0.0 { d_put_byte(target, 48); } }
        if value == 0.0 { break; }
    }
    if exponent != 0 {
        d_put_byte(target, 101);
        if exponent < 0 { d_put_byte(target, 45); d_put_usize(target, cast(usize, -exponent)); }
        else { d_put_usize(target, cast(usize, exponent)); }
    }
}

unsafe bool sh39_benchmark_portfolio_reduce(text results, ref DBuffer qualified) {
    Sh39ReferenceJson document = sh39_jcreate(results);
    bool complete = document.ok && sh39_jkind(document, 0, 1) && sh39_jcount(document, 0) == 4;
    d_put_byte(qualified, 91); usize design = 1; usize selected = 0;
    while design <= 2 {
        bool accepted = true; usize repeat = 1;
        while repeat <= 2 {
            DBuffer key = d_buffer_create(64); d_put(key, sh39_benchmark_portfolio_design(design));
            d_put_byte(key, 45); d_put_usize(key, repeat);
            usize row = sh39_jfield(document, 0, d_buffer_text(key)); d_buffer_destroy(key);
            text state = sh39_jget(document, row, "status");
            usize checks = sh39_jfield(document, row, "checks");
            text checked = sh39_jraw(document, sh39_jfield(document, checks, "cold_gain_above_null"));
            usize summary = sh39_jfield(document, row, "summary");
            bool row_complete = sh39_jraw(document, sh39_jfield(document, row, "evidence_complete")) == "true" &&
                (state == "PASS" || state == "FAIL") &&
                sh39_jkind(document, checks, 1) && sh39_jcount(document, checks) == 1 &&
                ((state == "PASS" && checked == "true") || (state == "FAIL" && checked == "false")) &&
                sh39_jkind(document, summary, 1) && sh39_jcount(document, summary) == 2 &&
                sh39_jkind(document, sh39_jfield(document, summary, "cold"), 1) &&
                sh39_jkind(document, sh39_jfield(document, summary, "null"), 1) &&
                sh39_jfield(document, row, "null_floor_seconds") < document.nodes.length;
            complete = row_complete && complete; accepted = state == "PASS" && row_complete && accepted;
            repeat = repeat + 1;
        }
        if accepted {
            if selected != 0 { d_put_byte(qualified, 44); }
            sh39_json_text(qualified, sh39_benchmark_portfolio_design(design)); selected = selected + 1;
        }
        design = design + 1;
    }
    d_put_byte(qualified, 93); complete = complete && document.ok && qualified.ok;
    sh39_jdestroy(document); return complete;
}

unsafe void sh39_benchmark_portfolio_summary(ref DBuffer report, ptr f64 direct, ptr f64 candidate,
    ptr f64 delta, usize wins) {
    d_put(report, "{\"direct_seconds\":"); sh39_benchmark_portfolio_number(report, sh39_benchmark_portfolio_median(direct, 31));
    d_put(report, ",\"candidate_seconds\":"); sh39_benchmark_portfolio_number(report, sh39_benchmark_portfolio_median(candidate, 31));
    d_put(report, ",\"paired_delta_seconds\":"); sh39_benchmark_portfolio_number(report, sh39_benchmark_portfolio_median(delta, 31));
    d_put(report, ",\"candidate_wins\":"); d_put_usize(report, wins); d_put_byte(report, 125);
}
