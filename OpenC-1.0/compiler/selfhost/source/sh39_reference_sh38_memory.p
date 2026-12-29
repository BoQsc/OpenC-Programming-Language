import system.file;
import system.memory;
import system.text;

text sh39_contract38_memory_name(usize index) {
    text[30] names = {"test_hash_streams_full_content_in_one_mib_chunks", "test_empty_hash", "test_padded_fixture_preserves_prefix_and_zero_tail", "test_zero_and_exact_prefix_fixture", "test_oversized_prefix_rejected", "test_pe_reader_reads_only_offset_and_section_count", "test_truncated_pe_rejected", "test_packed_percentiles_exactly_match_previous_statistics", "test_empty_percentiles_rejected", "test_fragmented_header_and_body", "test_coalesced_response_remains_available", "test_bad_status_wrong_length_bad_body_and_early_eof_rejected", "test_header_limit_is_enforced", "test_single_pair_even_and_odd_exact_percentiles", "test_seeded_random_exact_percentiles_across_flush_boundaries", "test_random_finite_binary64_values_preserve_exact_radix_order", "test_monotonic_and_reverse_samples_are_not_capped", "test_duplicates_and_late_tail_observations_are_all_counted", "test_extreme_finite_values_and_adjacent_doubles", "test_negative_zero_is_normalized_in_buffer_summary_and_storage", "test_invalid_values_do_not_change_observations", "test_empty_summary_raises_without_closing_live_spool", "test_real_temporary_spool_has_bounded_reads_writes_and_buffer", "test_repeated_summary_and_append_after_summary_keep_all_observations", "test_context_closes_on_normal_exit_and_caller_exception", "test_context_closes_on_summary_io_failure", "test_close_is_idempotent_and_closed_append_cannot_change_count", "test_compiler_command_requests_original_limits_and_keeps_measurement", "test_failed_resource_observation_never_becomes_a_build_result", "test_compiler_identity_change_rejected"};
    if index < 30 { return names[index]; } return "";
}

unsafe text sh39_contract38_memory_path(ref Sh39ReferenceGate gate, text name, usize index) {
    DBuffer label = d_buffer_create(128); d_put(label, name); d_put_usize(label, index); d_put(label, ".bin");
    text result = sh39_reference_path(gate.output, d_buffer_text(label)); d_buffer_destroy(label); return result;
}

unsafe bool sh39_contract38_memory_vectors(ref Sh39ReferenceGate gate, usize mode) {
    bool valid = true; usize index = 0;
    if mode == 0 {
        usize[8] counts = {1, 2, 3, 7, 16, 31, 128, 513};
        while index < 32 {
            usize vector_mode = index % 4; if vector_mode == 3 { vector_mode = 4; }
            valid = sh39_latency_vector(sh39_contract38_memory_path(gate, "packed-", index), counts[index / 4], vector_mode) && valid; index = index + 1;
        }
    } else if mode == 1 {
        usize[7] counts = {19, 100, 513, 4095, 4096, 4097, 8193};
        while index < 7 { valid = sh39_latency_vector(sh39_contract38_memory_path(gate, "cross-flush-", index), counts[index], 2) && valid; index = index + 1; }
    } else {
        while index < 6 { valid = sh39_latency_vector(sh39_contract38_memory_path(gate, "short-vector-", index), index + 1, index % 3) && valid; index = index + 1; }
    }
    return valid;
}

unsafe bool sh39_contract38_memory_guard(ref Sh39ReferenceGate gate, usize mode) {
    if mode == 2 {
        text filename = sh39_reference_path(gate.output, "changed-identity.bin");
        if !sh39_gate_write(filename, "before") { return false; }
        DBuffer digest = d_buffer_create(64); bool hashed = cli_workflow_sha256(filename, digest);
        bool identity_valid = hashed && sh39_hash_matches(filename, d_buffer_text(digest)) && sh39_gate_write(filename, "after") && !sh39_hash_matches(filename, d_buffer_text(digest));
        d_buffer_destroy(digest); return identity_valid;
    }
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, gate.compiler); d_put(command, " --version");
    Sh39Capture capture = sh39_capture_create(65536);
    bool observed = command.ok && sh39_process_capture(d_buffer_text(command), gate.root, "", 17000, capture);
    bool valid = observed && sh39_gate_capture_ok(capture) && capture.exit_code == 0 && capture.output.length != 0 &&
        capture.private_limit == 268435456 && capture.job_private_limit == 268435456 && capture.working_set_limit == 67108864 &&
        sh39_hash_matches(gate.compiler, d_buffer_text(gate.compiler_sha));
    if mode == 1 && valid {
        capture.timed_out = true; valid = !sh39_gate_capture_ok(capture) && valid; capture.timed_out = false;
        capture.memory_exceeded = true; valid = !sh39_gate_capture_ok(capture) && valid; capture.memory_exceeded = false;
        capture.output_exceeded = true; valid = !sh39_gate_capture_ok(capture) && valid; capture.output_exceeded = false;
        capture.output.ok = false; valid = !sh39_gate_capture_ok(capture) && valid; capture.output.ok = true;
        capture.errors.ok = false; valid = !sh39_gate_capture_ok(capture) && valid; capture.errors.ok = true;
        capture.complete = false; valid = !sh39_gate_capture_ok(capture) && valid; capture.complete = true;
        capture.guarded_before_execution = false; valid = !sh39_gate_capture_ok(capture) && valid; capture.guarded_before_execution = true;
    }
    sh39_gate_row_begin(gate, text.concat("memory-guard-capture:", sh39_contract38_memory_name(27 + mode)), valid);
    d_put(gate.rows, ",\"command\":"); sh39_json_text(gate.rows, d_buffer_text(command)); d_put(gate.rows, ",\"guard_observation\":"); sh39_capture_report(gate.rows, capture); d_put_byte(gate.rows, 125);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command); return valid;
}

unsafe void sh39_contract38_memory(ref Sh39ReferenceGate gate) {
    DBuffer authority = sh39_gate_read(sh39_reference_path(gate.root, "docs/sh38/test_harness_memory.py"), 131072);
    bool inventoried = authority.ok && sh39_gate_bind(gate, "docs/sh38/test_harness_memory.py"); usize index = 0;
    while index < 30 { inventoried = native_contains(d_buffer_text(authority), text.concat(text.concat("    def ", sh39_contract38_memory_name(index)), "(self):")) && inventoried; index = index + 1; }
    usize offset = 0; usize declared = 0;
    while offset < authority.length { if starts_with_ascii(d_buffer_text(authority), offset, "    def test_") { declared = declared + 1; } offset = offset + 1; }
    inventoried = inventoried && declared == 30;
    sh39_gate_assert(gate, "all-thirty-retained-memory-contract-identities-bound", inventoried); d_buffer_destroy(authority);
    usize before = gate.failures; index = 0;
    while index < 30 {
        bool valid = false; text filename = sh39_contract38_memory_path(gate, "memory-", index);
        if index < 2 { valid = sh39_stream_hash_contract(filename, index == 1); }
        else if index < 5 { valid = sh39_stream_padding_contract(gate.output, index - 2); }
        else if index < 7 { valid = sh39_stream_pe_contract(gate.output, index == 6); }
        else if index == 7 { valid = sh39_contract38_memory_vectors(gate, 0); }
        else if index == 8 { valid = sh39_latency_empty(filename); }
        else if index == 9 { valid = sh39_network_fragment_contract(1) && sh39_network_fragment_contract(2) && sh39_network_fragment_contract(7) && sh39_network_fragment_contract(4096); }
        else if index == 10 { valid = sh39_network_coalesced_contract(); }
        else if index == 11 { valid = sh39_network_invalid_contract(); }
        else if index == 12 { valid = sh39_network_header_limit_contract(); }
        else if index == 13 { valid = sh39_contract38_memory_vectors(gate, 2); }
        else if index == 14 { valid = sh39_contract38_memory_vectors(gate, 1); }
        else if index == 15 { valid = sh39_latency_vector(filename, 5003, 3); }
        else if index == 16 { valid = sh39_latency_vector(filename, 50003, 0) && sh39_latency_vector(sh39_contract38_memory_path(gate, "reverse-", index), 50003, 1); }
        else if index == 17 { valid = sh39_latency_vector(filename, 16385, 4); }
        else if index == 18 { valid = sh39_latency_extremes(filename) && sh39_latency_maximum_pair(sh39_contract38_memory_path(gate, "maximum-", index)); }
        else if index == 19 { valid = sh39_latency_negative_zero(filename); }
        else if index == 20 { valid = sh39_latency_invalid(filename); }
        else if index == 21 { valid = sh39_latency_empty(filename); }
        else if index == 22 { valid = sh39_latency_temporary(filename); }
        else if index == 23 { valid = sh39_latency_repeated(filename); }
        else if index == 24 { valid = sh39_latency_scope_test(filename, false) && sh39_latency_scope_test(sh39_contract38_memory_path(gate, "early-", index), true); }
        else if index == 25 { valid = sh39_latency_io_failure(filename, true) && sh39_latency_io_failure(sh39_contract38_memory_path(gate, "write-failure-", index), false); }
        else if index == 26 { valid = sh39_latency_closed(filename); }
        else { valid = sh39_contract38_memory_guard(gate, index - 27); }
        sh39_gate_case(gate, text.concat("harness-memory:", sh39_contract38_memory_name(index)), valid); index = index + 1;
    }
    sh39_gate_case(gate, "contract38:test_retained_harness_memory_unit_suite", inventoried && gate.failures == before);
}
