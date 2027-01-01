import system.io;
import system.memory;
import system.process;
import system.text;

unsafe void sh39_worker_tradeoff_test_case(usize mib, ref DBuffer row) {
    d_put(row, "{\"byte_exact\":true,\"serial\":{\"output_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"},\"chunked\":{\"peak_job_private_bytes\":"); d_put_usize(row, mib * 1048576); d_put(row, "}}");
}

unsafe bool sh39_worker_tradeoff_contracts() {
    usize[12] two_values = {96, 128, 64, 65, 96, 0, 0, 128, 129, 128, 128, 160}; usize[12] four_values = {128, 129, 64, 64, 129, 0, 32, 160, 160, 128, 127, 160};
    bool[12] expected = {true, false, true, false, true, true, true, true, false, true, false, false};
    DBuffer two = d_buffer_create(4096); DBuffer four = d_buffer_create(4096); DBuffer report = d_buffer_create(4096); bool valid = true; usize index = 0;
    while index < 12 {
        two.length = 0; four.length = 0; report.length = 0; sh39_worker_tradeoff_test_case(two_values[index], two); sh39_worker_tradeoff_test_case(four_values[index], four);
        bool accepted = sh39_worker_tradeoff_case(d_buffer_text(two), d_buffer_text(four), 33554432, 134217728, true, report);
        valid = two.ok && four.ok && report.ok && accepted == expected[index] && sh39_json_valid(d_buffer_text(report)) && valid; index = index + 1;
    }
    two.length = 0; four.length = 0; sh39_worker_tradeoff_test_case(96, two); sh39_worker_tradeoff_test_case(128, four);
    text before = "\"byte_exact\":true\0\"byte_exact\":true\0\"peak_job_private_bytes\":100663296\0\"peak_job_private_bytes\":100663296\0\"peak_job_private_bytes\":100663296\0\"peak_job_private_bytes\":100663296\0aaaaaaaa\0\"output_sha256\":\0\"byte_exact\":true\0";
    text after = "\"byte_exact\":false\0\"byte_exact\":\"true\"\0\"peak_job_private_bytes\":\"100663296\"\0\"peak_job_private_bytes\":-1\0\"peak_job_private_bytes\":1.5\0\"missing_peak\":100663296\0bbbbbbbb\0\"missing_sha256\":\0\"byte_exact\":null\0";
    DBuffer changed = d_buffer_create(4096); index = 0;
    while index < 9 {
        changed.length = 0; report.length = 0; sh39_library_replace(changed, d_buffer_text(two), sh39_ci_table_value(before, index), sh39_ci_table_value(after, index));
        valid = changed.ok && d_buffer_text(changed) != d_buffer_text(two) && !sh39_worker_tradeoff_case(d_buffer_text(changed), d_buffer_text(four), 33554432, 134217728, true, report) && report.ok && valid; index = index + 1;
    }
    d_buffer_destroy(two); d_buffer_destroy(four); d_buffer_destroy(report); d_buffer_destroy(changed); return valid;
}

unsafe i32 sh39_worker_tradeoff_check_command() {
    if process.argument_count() != 2 { return 64; }
    bool passed = sh39_worker_tradeoff_contracts(); if passed { io.println("native worker RAM tradeoff: 21 cases PASS"); return 0; } io.error("native worker RAM tradeoff: FAIL\n"); return 1;
}
