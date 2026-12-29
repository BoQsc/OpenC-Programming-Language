import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_parallel_test_request() {
    return "{\"schema\":\"openc.sh39.native_parallel_request.v1\",\"root\":\".\",\"compiler\":\"compiler.exe\",\"output\":\"paired.json\",\"workload\":\"control_flow\",\"pairs\":3,\"source_chunks\":2,\"require_gain\":false}";
}

unsafe bool sh39_parallel_test_samples(text report) {
    if sh39_library_field(report, "status") != "PASS" || sh39_library_raw(report, "partial") != "false" || sh39_json_integer(report, "pairs_completed") != 3 || sh39_library_raw(report, "qualification_claimed") != "false" { return false; }
    text samples = sh39_library_raw(report, "samples"); text expected = sh39_library_field(sh39_library_raw(report, "comparison"), "output_sha256"); if !sh39_digest_valid(expected) { return false; }
    usize side = 0;
    while side < 2 {
        text name = "serial"; text chunks = "--source-chunks=1"; if side == 1 { name = "parallel"; chunks = "--source-chunks=2"; }
        text rows = sh39_library_raw(samples, name); if sh39_release_array_count(rows) != 3 { return false; } JsonState state = JsonState{cursor = 0, failed = false}; usize index = 0;
        while index < 3 {
            text sample = sh39_library_next(rows, state); text guard = sh39_library_raw(sample, "native_guard");
            if state.failed || sh39_library_raw(sample, "passed") != "true" || !native_contains(sh39_library_field(sample, "command"), chunks) || sh39_library_field(sample, "output_sha256") != expected ||
                sh39_library_raw(guard, "guarded_before_execution") != "true" || sh39_json_integer(guard, "private_limit_bytes") != 536870912 || sh39_json_integer(guard, "job_private_limit_bytes") != 536870912 ||
                sh39_json_integer(guard, "working_set_limit_bytes") != 536870912 || sh39_json_integer(guard, "sample_interval_ms") != 10 || sh39_json_integer(guard, "exit_code") != 0 || sh39_library_raw(guard, "timed_out") != "false" || sh39_library_raw(guard, "memory_limit_exceeded") != "false" || sh39_library_raw(guard, "output_limit_exceeded") != "false" { return false; }
            text output = sh39_decoded_field(sample, "output_path"); bool retained = sh39_library_attributes(output) != 4294967295;
            bool valid = output != "" && retained == (index == 0) && sh39_library_raw(sample, "output_exists_at_measurement") == "true";
            if retained { valid = valid && sh39_library_raw(sample, "binary_retained") == "true" && sh39_hash_matches(output, expected); }
            else { valid = valid && sh39_library_raw(sample, "binary_retained") == "false"; }
            sh28_platform_release_text(output); if !valid { return false; } index = index + 1;
        }
        side = side + 1;
    }
    text source = sh39_library_raw(report, "source"); return sh39_json_integer(source, "equivalent_functions") == 256 && sh39_json_integer(source, "executed_functions") == 64 && sh39_json_integer(source, "operations_per_function") == 9 && sh39_json_integer(sh39_library_raw(source, "tree"), "files") == 4 && sh39_library_raw(source, "golden_fixture_verified") == "true";
}

unsafe bool sh39_parallel_tests(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-native-parallel-contracts", false);
    sh39_gate_assert(gate, "native-parallel-and-shared-statistics-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_benchmark_parallel.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_benchmark_parallel_tests.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_benchmark_revision_model.p"));
    text request = sh39_parallel_test_request(); sh39_gate_case(gate, "parallel-eight-field-native-request", sh39_parallel_shape(request));
    text[15] before = {"\"pairs\":3", "\"pairs\":3", "\"pairs\":3", "\"pairs\":3", "\"source_chunks\":2", "\"source_chunks\":2", "\"source_chunks\":2", "\"source_chunks\":2", "\"require_gain\":false", "\"require_gain\":false", "control_flow", "\"root\":\".\"", "\"output\":", "\"pairs\":3", "\"pairs\":3"};
    text[15] after = {"\"pairs\":2", "\"pairs\":32", "\"pairs\":3.5", "\"pairs\":\"3\"", "\"source_chunks\":1", "\"source_chunks\":8", "\"source_chunks\":\"2\"", "\"source_chunks\":null", "\"require_gain\":\"false\"", "\"require_gain\":null", "unknown_workload", "\"root\":true", "\"unexpected\":", "\"pairs\":3,\"pairs\":3", "\"pairs\":3,\"unknown\":0"};
    usize index = 0;
    while index < 15 {
        DBuffer changed = d_buffer_create(4096); sh39_library_replace(changed, request, before[index], after[index]); DBuffer name = d_buffer_create(64); d_put(name, "parallel-request-rejection-"); d_put_usize(name, index);
        sh39_gate_case(gate, d_buffer_text(name), changed.ok && d_buffer_text(changed) != request && !sh39_parallel_shape(d_buffer_text(changed))); d_buffer_destroy(name); d_buffer_destroy(changed); index = index + 1;
    }
    ptr byte metrics = memory.alloc(1984); bool allocated = metrics != null; if allocated { usize offset = 0; while offset < 1984 { write_usize(metrics, offset, 0); offset = offset + 8; } }
    DBuffer comparison = d_buffer_create(65536); bool gain = false; bool reduced = false;
    if allocated { index = 0; while index < 3 { *reinterpret(ptr f64, metrics + index * 32) = cast(f64, index + 1); *reinterpret(ptr f64, metrics + (31 + index) * 32) = cast(f64, index + 1) - 0.1; index = index + 1; } reduced = sh39_parallel_comparison(3, metrics, 3, true, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", comparison, gain); }
    sh39_gate_case(gate, "paired-median-majority-deltas-and-original-role-names", allocated && reduced && gain && sh39_json_integer(d_buffer_text(comparison), "parallel_wins") == 3 && sh39_json_integer(sh39_library_raw(d_buffer_text(comparison), "serial"), "runs") == 3 && sh39_library_raw(d_buffer_text(comparison), "candidate") == "");
    comparison.length = 0; reduced = false; if allocated { reduced = sh39_parallel_comparison(3, metrics, 2, true, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", comparison, gain); }
    sh39_gate_case(gate, "incomplete-pairs-cannot-produce-gain-or-completion", allocated && !reduced && !gain);
    comparison.length = 0; reduced = false; if allocated { index = 0; while index < 3 { *reinterpret(ptr f64, metrics + (31 + index) * 32) = cast(f64, index + 1); index = index + 1; } reduced = sh39_parallel_comparison(3, metrics, 3, true, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", comparison, gain); }
    sh39_gate_case(gate, "timing-ties-do-not-count-as-parallel-wins", allocated && reduced && !gain && sh39_json_integer(d_buffer_text(comparison), "ties") == 3); memory.free(metrics); d_buffer_destroy(comparison);
    text result_path = sh39_library_join(gate.output, "paired.json"); text request_path = sh39_library_join(gate.output, "request.json");
    DBuffer actual_request = d_buffer_create(16384); d_put(actual_request, "{\"schema\":\"openc.sh39.native_parallel_request.v1\",\"root\":"); cli_json_text(actual_request, root); d_put(actual_request, ",\"compiler\":"); cli_json_text(actual_request, compiler); d_put(actual_request, ",\"output\":"); cli_json_text(actual_request, result_path); d_put(actual_request, ",\"workload\":\"control_flow\",\"pairs\":3,\"source_chunks\":2,\"require_gain\":false}");
    bool prepared = actual_request.ok && sh39_write_new(request_path, d_buffer_text(actual_request));
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool benchmark-parallel "); sh39_host_quote(command, request_path);
    DBuffer observed = d_buffer_create(1048576); DBuffer errors = d_buffer_create(1048576); bool executed = prepared && sh39_gate_run(gate, "actual-six-native-guarded-compiles", command, root, "", 0, 120000, observed, errors);
    DBuffer result = sh39_library_read(result_path, 16777216);
    sh39_gate_case(gate, "actual-three-pair-control-flow-exact-output-guards-golden-input-and-retention", executed && errors.length == 0 && result.ok && sh39_parallel_test_samples(d_buffer_text(result)));
    DBuffer digest = d_buffer_create(65); bool hashed = result.ok && cli_workflow_sha256(result_path, digest);
    observed.length = 0; errors.length = 0; bool refused = prepared && sh39_gate_run(gate, "actual-reused-result-refused", command, root, "", 1, 120000, observed, errors);
    sh39_gate_case(gate, "actual-reused-benchmark-output-not-overwritten", hashed && refused && sh39_hash_matches(result_path, d_buffer_text(digest)));
    d_buffer_destroy(actual_request); d_buffer_destroy(command); d_buffer_destroy(observed); d_buffer_destroy(errors); d_buffer_destroy(result); d_buffer_destroy(digest); sh28_platform_release_text(result_path); sh28_platform_release_text(request_path);
    bool complete = sh39_gate_finish(gate, 21, report); sh39_gate_destroy(gate); return complete;
}

unsafe i32 sh39_parallel_check_command() {
    if process.argument_count() != 4 { io.error("usage: openc tool benchmark-parallel-check ROOT FRESH_OUTPUT\n"); return 64; }
    text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3));
    if root == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if output != "" { sh28_platform_release_text(output); } return 64; }
    DBuffer report = d_buffer_create(1048576); bool complete = sh39_parallel_tests(process.executable_path(), root, output, report); io.print(d_buffer_text(report));
    d_buffer_destroy(report); sh28_platform_release_text(root); sh28_platform_release_text(output); if complete { return 0; } return 1;
}
