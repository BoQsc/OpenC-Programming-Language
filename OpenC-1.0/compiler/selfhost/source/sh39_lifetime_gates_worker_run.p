import system.memory;
import system.process;
import system.text;

usize sh39_lifetime_worker_budget(usize started, usize now) {
    if now < started || now - started >= 120000 { return 0; }
    return 120000 - (now - started);
}

unsafe void sh39_lifetime_worker_measurement(ref DBuffer report, ref Sh39Capture result) {
    d_put(report, "{\"launched\":"); native_put_bool(report, result.launched); d_put(report, ",\"complete\":"); native_put_bool(report, result.complete);
    d_put(report, ",\"guarded_before_execution\":"); native_put_bool(report, result.guarded_before_execution); d_put(report, ",\"exit_observed\":"); native_put_bool(report, result.exit_observed);
    d_put(report, ",\"timed_out\":"); native_put_bool(report, result.timed_out); d_put(report, ",\"memory_limit_exceeded\":"); native_put_bool(report, result.memory_exceeded);
    d_put(report, ",\"output_exceeded\":"); native_put_bool(report, result.output_exceeded); d_put(report, ",\"exit_code\":");
    if result.exit_code < 0 { d_put(report, "-"); d_put_usize(report, cast(usize, -cast(i64, result.exit_code))); } else { d_put_usize(report, cast(usize, result.exit_code)); }
    d_put(report, ",\"elapsed_ms\":"); d_put_usize(report, result.elapsed_ms); d_put(report, ",\"elapsed_ticks\":"); d_put_usize(report, result.elapsed_ticks);
    d_put(report, ",\"ticks_per_second\":"); d_put_usize(report, result.ticks_per_second); d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, result.peak_private);
    d_put(report, ",\"private_limit_bytes\":"); d_put_usize(report, result.private_limit); d_put(report, ",\"job_private_limit_bytes\":"); d_put_usize(report, result.job_private_limit);
    d_put(report, ",\"working_set_limit_bytes\":"); d_put_usize(report, result.working_set_limit); d_put(report, ",\"sample_interval_ms\":"); d_put_usize(report, result.sample_interval_ms);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, result.peak_job_private); d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, result.peak_working_set);
    d_put(report, ",\"stdout_bytes\":"); d_put_usize(report, result.output.length); d_put(report, ",\"stderr_bytes\":"); d_put_usize(report, result.errors.length); d_put(report, "}");
}

unsafe bool sh39_lifetime_worker_groups(ref DBuffer bytes, ref usize count) {
    count = 0; usize cursor = 0;
    while cursor < bytes.length {
        bool done = false; usize code = 0; i32 parsed = sh39_lifetime_relay_frame(bytes, cursor, done, code);
        if parsed != 1 { return false; } if done { count = count + 1; } if count > 1104 { return false; }
    }
    return bytes.ok;
}

unsafe bool sh39_lifetime_worker_journal(text filename, ref DBuffer output) {
    DBuffer journal = sh39_library_read(filename, 524288); ptr byte owner = reinterpret(ptr byte, &journal); scope d_buffer_destroy_owner(owner);
    d_put_byte(output, 91); usize cursor = 0; usize start = 0; usize count = 0;
    while journal.ok && cursor < journal.length {
        if *(journal.data + cursor) == cast(byte, 10) {
            text line = sh39_library_slice(d_buffer_text(journal), start, cursor - start); if !sh39_json_valid(line) { break; }
            if count != 0 { d_put_byte(output, 44); } d_put(output, line); count = count + 1; start = cursor + 1;
            if count > 1104 { output.ok = false; break; }
        }
        cursor = cursor + 1;
    }
    d_put_byte(output, 93); return journal.ok && output.ok;
}

unsafe bool sh39_lifetime_worker_exports(text directory, text row) {
    text exports = sh39_library_raw(row, "exports"); if exports == "" { return true; }
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; bool okay = true;
    while !state.failed {
        text item = sh39_library_next(exports, state); if item == "" { break; }
        text filename = sh39_library_field(item, "path");
        if filename != "retained-before.p" && filename != "retained-after.p" { return false; }
        DBuffer actual = sh39_library_read(sh39_library_join(directory, filename), 131072);
        DBuffer expected = d_buffer_create(131073); d_put(expected, sh39_library_field(item, "source"));
        okay = actual.ok && expected.ok && actual.length == 131072 && sh39_library_same(actual, expected) && okay;
        d_buffer_destroy(expected); d_buffer_destroy(actual); count = count + 1;
    }
    return okay && !state.failed && count == 2;
}

unsafe bool sh39_lifetime_worker_run(text compiler, text output, text row, bool admitted, usize suite_started,
    ref usize observed, ref usize cells_observed, ref DBuffer report) {
    text name = sh39_library_field(row, "name"); text directory = sh39_library_join(output, name);
    bool fresh = admitted && sh39_library_mkdir(directory);
    DBuffer requests = d_buffer_create(262144); ptr byte requests_owner = reinterpret(ptr byte, &requests); scope d_buffer_destroy_owner(requests_owner);
    usize request_count = 0; bool request_valid = sh39_lifetime_worker_requests(row, requests, request_count);
    text request_path = sh39_library_join(directory, "requests.bin"); bool written = fresh && request_valid && sh39_library_write(request_path, requests);
    DBuffer request_hash = d_buffer_create(65); ptr byte hash_owner = reinterpret(ptr byte, &request_hash); scope d_buffer_destroy_owner(hash_owner);
    winmd_sha256_hex(requests.data, requests.length, request_hash);
    DBuffer command = d_buffer_create(32768); ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    sh39_host_quote(command, process.executable_path()); d_put(command, " tool worker-resource-relay"); sh39_library_arg(command, compiler);
    sh39_library_arg(command, request_path); sh39_library_arg(command, directory);
    Sh39Capture capture = sh39_capture_create(4194304); ptr byte capture_owner = reinterpret(ptr byte, &capture); scope sh39_capture_destroy_owner(capture_owner);
    capture.sample_interval_ms = 10;
    usize launch_time = process.monotonic_milliseconds(); usize remaining = sh39_lifetime_worker_budget(suite_started, launch_time);
    bool ran = false;
    if written && remaining != 0 && command.ok { ran = sh39_process_capture_budget(d_buffer_text(command), directory, "", remaining, 134217728, 536870912, capture); }
    usize capture_time = process.monotonic_milliseconds();
    if capture.complete { observed = observed + 1; }
    DBuffer raw = sh39_library_read(sh39_library_join(directory, "worker-stdout.bin"), 4194304); ptr byte raw_owner = reinterpret(ptr byte, &raw); scope d_buffer_destroy_owner(raw_owner);
    DBuffer errors = sh39_library_read(sh39_library_join(directory, "worker-stderr.bin"), 4194304); ptr byte errors_owner = reinterpret(ptr byte, &errors); scope d_buffer_destroy_owner(errors_owner);
    DBuffer state = sh39_library_read(sh39_library_join(directory, "relay.json"), 524800); ptr byte state_owner = reinterpret(ptr byte, &state); scope d_buffer_destroy_owner(state_owner);
    text relay = d_buffer_text(state); bool relay_valid = state.ok && sh39_json_valid(relay) && sh39_library_field(relay, "schema") == "openc.sh39.worker_relay.v1";
    DBuffer journal = d_buffer_create(524288); ptr byte journal_owner = reinterpret(ptr byte, &journal); scope d_buffer_destroy_owner(journal_owner);
    bool journal_available = sh39_lifetime_worker_journal(sh39_library_join(directory, "checkpoints.jsonl"), journal);
    usize groups = 0; bool frames = raw.ok && sh39_lifetime_worker_groups(raw, groups); cells_observed = cells_observed + groups;
    usize matched = 0; bool responses = raw.ok && errors.ok && sh39_lifetime_worker_responses(raw, errors, row, matched);
    bool checkpoints = journal_available && sh39_lifetime_worker_checkpoints(row, d_buffer_text(journal));
    bool state_okay = relay_valid && sh39_library_field(relay, "status") == "PASS" &&
        sh39_library_raw(relay, "relay_in_job_before_worker_launch") == "true" && sh39_library_raw(relay, "worker_in_inherited_job") == "true" &&
        sh39_library_raw(relay, "breakaway_requested") == "false" && sh39_json_integer(relay, "creation_flags") == 134217728 &&
        sh39_json_integer(relay, "worker_exit_code") == sh39_json_integer(row, "exit_code") &&
        sh39_library_raw(relay, "worker_exit_code") != "null" && sh39_json_integer(relay, "completed_cells") == groups &&
        sh39_library_raw(relay, "checkpoints") == d_buffer_text(journal);
    bool measurement = ran && capture.launched && capture.complete && capture.guarded_before_execution && capture.exit_observed && capture.exit_code == 0 &&
        !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded && capture.output.ok && capture.errors.ok &&
        capture.private_limit == 134217728 && capture.job_private_limit == 134217728 && capture.working_set_limit == 536870912 && capture.sample_interval_ms == 10 && capture.peak_private > 0 && capture.peak_job_private > 0 &&
        capture.peak_working_set > 0 && capture.peak_private <= 134217728 && capture.peak_job_private <= 134217728 && capture.peak_working_set <= 536870912 &&
        capture.output.length + capture.errors.length <= 4194304;
    bool mirror = raw.ok && errors.ok && sh39_library_same(raw, capture.output) && sh39_library_same(errors, capture.errors);
    bool exports = false; if fresh { exports = sh39_lifetime_worker_exports(directory, row); }
    bool immutable = written && sh39_semantic_bound(request_path, d_buffer_text(request_hash), 262144);
    bool passed = admitted && fresh && remaining != 0 && measurement && state_okay && mirror && frames && responses && checkpoints && exports && immutable &&
        groups == sh39_json_integer(row, "completed_cells");
    d_put(report, "{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"request_count\":"); d_put_usize(report, request_count);
    d_put(report, ",\"request_sha256\":"); sh39_library_json(report, d_buffer_text(request_hash)); d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command));
    DBuffer command_hash = d_buffer_create(65); winmd_sha256_hex(command.data, command.length, command_hash);
    d_put(report, ",\"command_sha256\":"); sh39_library_json(report, d_buffer_text(command_hash)); d_buffer_destroy(command_hash);
    d_put(report, ",\"timeout_ms\":"); d_put_usize(report, remaining); d_put(report, ",\"combined_relay_worker_private_limit_bytes\":134217728,\"additional_working_set_limit_bytes\":536870912");
    d_put(report, ",\"suite_launch_offset_ms\":"); d_put_usize(report, launch_time - suite_started);
    d_put(report, ",\"suite_capture_complete_offset_ms\":"); d_put_usize(report, capture_time - suite_started);
    d_put(report, ",\"measurement\":"); sh39_lifetime_worker_measurement(report, capture);
    DBuffer raw_hash = d_buffer_create(65); if raw.ok { winmd_sha256_hex(raw.data, raw.length, raw_hash); }
    d_put(report, ",\"stdout_sha256\":"); sh39_library_json(report, d_buffer_text(raw_hash)); raw_hash.length = 0;
    if errors.ok { winmd_sha256_hex(errors.data, errors.length, raw_hash); } d_put(report, ",\"stderr_sha256\":"); sh39_library_json(report, d_buffer_text(raw_hash)); d_buffer_destroy(raw_hash);
    d_put(report, ",\"expected_completed_cells\":"); d_put_usize(report, sh39_json_integer(row, "completed_cells")); d_put(report, ",\"completed_cells\":"); d_put_usize(report, groups);
    d_put(report, ",\"matched_cells\":"); d_put_usize(report, matched); d_put(report, ",\"journal_available\":"); native_put_bool(report, journal_available);
    d_put(report, ",\"checkpoints\":"); if journal.ok { d_put(report, d_buffer_text(journal)); } else { d_put(report, "[]"); }
    d_put(report, ",\"relay\":"); if relay_valid { d_put(report, relay); } else { d_put(report, "null"); }
    d_put(report, ",\"assertions\":{\"measurement\":"); native_put_bool(report, measurement); d_put(report, ",\"relay_state\":"); native_put_bool(report, state_okay);
    d_put(report, ",\"raw_streams_mirrored\":"); native_put_bool(report, mirror); d_put(report, ",\"frames\":"); native_put_bool(report, frames);
    d_put(report, ",\"responses\":"); native_put_bool(report, responses); d_put(report, ",\"completion_memory_samples\":"); native_put_bool(report, checkpoints);
    d_put(report, ",\"exports\":"); native_put_bool(report, exports); d_put(report, ",\"requests_unchanged\":"); native_put_bool(report, immutable); d_put(report, "}");
    d_put(report, ",\"executed\":"); native_put_bool(report, capture.launched); d_put(report, ",\"transport_available\":true,\"partial\":"); native_put_bool(report, !capture.complete || groups != sh39_json_integer(row, "completed_cells"));
    d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}"); return passed && report.ok;
}
