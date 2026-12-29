import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_flow_test_request() {
    return "{\"schema\":\"openc.sh39.flow_parallel_request.v1\",\"root\":\".\",\"baseline\":\"baseline.exe\",\"candidate\":\"candidate.exe\",\"output\":\"flow.json\",\"workload\":\"control_flow\",\"pairs\":3,\"source_chunks\":2,\"require_gain\":false,\"allow_binary_difference\":true,\"max_regression_percent\":null}";
}

unsafe bool sh39_flow_limit_contracts() {
    text[13] values = {"null", "0", "100", "-0", "5.5", "1e2", "-1", "100.001", "\"5\"", "true", "NaN", "1e999", ""}; bool passed = true; usize index = 0;
    while index < 13 { f64 percent = 0.0; bool accepted = sh39_flow_regression_limit(values[index], percent); passed = accepted == (index < 6) && passed; index = index + 1; } return passed;
}

bool sh39_flow_accept_contracts() {
    usize mask = 0; bool passed = true;
    while mask < 1024 {
        bool builds = (mask & 1) != 0; bool stable = (mask & 2) != 0; bool selfhost = (mask & 4) != 0; bool exact = (mask & 8) != 0; bool allowed = (mask & 16) != 0; bool executed = (mask & 32) != 0; bool timing = (mask & 64) != 0; bool required = (mask & 128) != 0; bool gain = (mask & 256) != 0; bool regression = (mask & 512) != 0;
        bool expected = false;
        if builds && stable && timing && regression { if selfhost || exact || (allowed && executed) { if !required || gain { expected = true; } } }
        passed = sh39_flow_accept(builds, stable, selfhost, exact, allowed, executed, timing, required, gain, regression) == expected && passed; mask = mask + 1;
    } return passed;
}

unsafe bool sh39_flow_statistics_contracts() {
    ptr byte metrics = memory.alloc(1984); if metrics == null { return false; } scope memory.free(metrics); usize offset = 0; while offset < 1984 { write_usize(metrics, offset, 0); offset = offset + 8; }
    usize index = 0; while index < 3 { *reinterpret(ptr f64, metrics + index * 32) = 1.0; *reinterpret(ptr f64, metrics + (31 + index) * 32) = 1.05; index = index + 1; }
    bool passed = sh39_flow_nonregression(metrics, 3, true, 5.0) && !sh39_flow_nonregression(metrics, 3, true, 4.999) && sh39_flow_nonregression(metrics, 3, false, 0.0) && !sh39_flow_nonregression(metrics, 2, false, 0.0) && !sh39_flow_nonregression(metrics, 3, true, 100.001);
    *reinterpret(ptr f64, metrics) = 0.0; return !sh39_flow_nonregression(metrics, 3, false, 0.0) && passed;
}

unsafe bool sh39_flow_actual_valid(text document) {
    if sh39_library_field(document, "status") != "PASS" || sh39_json_integer(document, "pairs_completed") != 3 || sh39_library_raw(document, "inputs_unchanged") != "true" || sh39_library_raw(document, "qualification_claimed") != "false" { return false; }
    text checks = sh39_library_raw(document, "checks"); text executions = sh39_library_raw(document, "executions");
    if sh39_library_raw(checks, "all_bounded_builds_passed") != "true" || sh39_library_raw(checks, "each_revision_output_stable") != "true" || sh39_library_raw(checks, "candidate_flow_policy_valid") != "true" || sh39_library_raw(checks, "cross_revision_semantic_equivalence") != "true" { return false; }
    text[2] names = {"baseline", "candidate"}; usize side = 0;
    while side < 2 {
        text rows = sh39_library_raw(sh39_library_raw(document, "samples"), names[side]); if sh39_release_array_count(rows) != 3 { return false; } JsonState state = JsonState{cursor = 0, failed = false}; usize index = 0;
        while index < 3 {
            text sample = sh39_library_next(rows, state); text guard = sh39_library_raw(sample, "native_guard");
            if state.failed || sh39_library_raw(sample, "passed") != "true" || !native_contains(sh39_library_field(sample, "command"), "--source-chunks=2") || sh39_json_integer(guard, "private_limit_bytes") != 536870912 || sh39_json_integer(guard, "job_private_limit_bytes") != 536870912 || sh39_json_integer(guard, "working_set_limit_bytes") != 536870912 || sh39_json_integer(guard, "sample_interval_ms") != 10 || sh39_json_integer(guard, "exit_code") != 0 || sh39_library_raw(guard, "memory_limit_exceeded") != "false" || sh39_library_raw(guard, "timed_out") != "false" { return false; }
            text output = sh39_decoded_field(sample, "output_path"); bool exists = sh39_library_attributes(output) != 4294967295; sh28_platform_release_text(output); if exists != (index == 0) { return false; } index = index + 1;
        }
        text execution = sh39_library_raw(executions, names[side]); if sh39_json_integer(execution, "exit_code") != 0 || sh39_library_raw(execution, "guarded_before_execution") != "true" || sh39_library_field(execution, "stdout_utf8") != "" || sh39_library_field(execution, "stderr_utf8") != "" { return false; } side = side + 1;
    } return true;
}

unsafe bool sh39_flow_tests(text compiler, text baseline, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-flow-parallel-contracts", false);
    sh39_gate_assert(gate, "native-flow-controller-shared-sampling-and-accounting-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_benchmark_flow.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_benchmark_flow_tests.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_benchmark_parallel.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_chunks_accounting.p"));
    text request = sh39_flow_test_request(); sh39_gate_case(gate, "strict-eleven-field-flow-request", sh39_flow_shape(request));
    text[14] before = {"\"pairs\":3", "\"pairs\":3", "\"pairs\":3", "\"source_chunks\":2", "\"source_chunks\":2", "\"source_chunks\":2", "\"require_gain\":false", "\"allow_binary_difference\":true", "\"max_regression_percent\":null", "\"max_regression_percent\":null", "control_flow", "\"root\":\".\"", "\"pairs\":3", "\"output\":"};
    text[14] after = {"\"pairs\":2", "\"pairs\":32", "\"pairs\":\"3\"", "\"source_chunks\":1", "\"source_chunks\":\"2\"", "\"source_chunks\":null", "\"require_gain\":\"false\"", "\"allow_binary_difference\":\"true\"", "\"max_regression_percent\":-1", "\"max_regression_percent\":101", "many_files", "\"root\":true", "\"pairs\":3,\"pairs\":3", "\"unknown\":"}; usize index = 0;
    while index < 14 { DBuffer changed = d_buffer_create(4096); sh39_library_replace(changed, request, before[index], after[index]); DBuffer name = d_buffer_create(64); d_put(name, "flow-request-rejection-"); d_put_usize(name, index); sh39_gate_case(gate, d_buffer_text(name), changed.ok && d_buffer_text(changed) != request && !sh39_flow_shape(d_buffer_text(changed))); d_buffer_destroy(changed); d_buffer_destroy(name); index = index + 1; }
    sh39_gate_case(gate, "thirteen-null-finite-boundary-and-malformed-regression-limits", sh39_flow_limit_contracts()); sh39_gate_case(gate, "all-1024-flow-acceptance-policy-combinations", sh39_flow_accept_contracts()); sh39_gate_case(gate, "six-rounded-paired-delta-and-raw-baseline-regression-boundaries", sh39_flow_statistics_contracts());
    text result_path = sh39_reference_path(gate.output, "flow.json"); text request_path = sh39_reference_path(gate.output, "request.json");
    DBuffer actual = d_buffer_create(16384); d_put(actual, "{\"schema\":\"openc.sh39.flow_parallel_request.v1\",\"root\":"); cli_json_text(actual, root); d_put(actual, ",\"baseline\":"); cli_json_text(actual, baseline); d_put(actual, ",\"candidate\":"); cli_json_text(actual, compiler); d_put(actual, ",\"output\":"); cli_json_text(actual, result_path); d_put(actual, ",\"workload\":\"control_flow\",\"pairs\":3,\"source_chunks\":2,\"require_gain\":false,\"allow_binary_difference\":true,\"max_regression_percent\":null}");
    bool prepared = actual.ok && sh39_write_new(request_path, d_buffer_text(actual)); DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool benchmark-flow "); sh39_host_quote(command, request_path); DBuffer observed = d_buffer_create(1048576); DBuffer errors = d_buffer_create(1048576);
    bool executed = prepared && sh39_gate_run(gate, "actual-six-flow-builds-and-two-corpus-executions", command, root, "", 0, 120000, observed, errors); DBuffer result = sh39_library_read(result_path, 16777216);
    sh39_gate_case(gate, "actual-alternating-guards-stable-outputs-candidate-timing-and-both-executions", executed && errors.length == 0 && result.ok && sh39_flow_actual_valid(d_buffer_text(result)));
    DBuffer digest = d_buffer_create(65); bool hashed = result.ok && cli_workflow_sha256(result_path, digest); observed.length = 0; errors.length = 0;
    bool refused = prepared && sh39_gate_run(gate, "actual-reused-flow-output-refused", command, root, "", 1, 120000, observed, errors); sh39_gate_case(gate, "actual-reused-flow-report-never-overwritten", hashed && refused && sh39_hash_matches(result_path, d_buffer_text(digest)));
    d_buffer_destroy(actual); d_buffer_destroy(command); d_buffer_destroy(observed); d_buffer_destroy(errors); d_buffer_destroy(result); d_buffer_destroy(digest); bool complete = sh39_gate_finish(gate, 20, report); sh39_gate_destroy(gate); return complete;
}

unsafe i32 sh39_flow_check_command() {
    if process.argument_count() != 5 { io.error("usage: openc tool benchmark-flow-check ROOT FRESH_OUTPUT BASELINE\n"); return 64; }
    text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3)); text baseline = sh39_workflow_absolute(process.argument(4));
    if root == "" || output == "" || baseline == "" { if root != "" { sh28_platform_release_text(root); } if output != "" { sh28_platform_release_text(output); } if baseline != "" { sh28_platform_release_text(baseline); } return 64; }
    DBuffer report = d_buffer_create(1048576); bool complete = sh39_flow_tests(process.executable_path(), baseline, root, output, report); io.print(d_buffer_text(report)); d_buffer_destroy(report); sh28_platform_release_text(root); sh28_platform_release_text(output); sh28_platform_release_text(baseline); if complete { return 0; } return 1;
}
