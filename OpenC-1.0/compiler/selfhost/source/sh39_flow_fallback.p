import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_flow_fallback_shape(text request) {
    return sh39_release_object(request, "\nschema\nroot\nbaseline\ncandidate\noutput\n", 5) && sh39_library_field(request, "schema") == "openc.sh39.flow_fallback_request.v1" &&
        sh39_library_field(request, "root") != "" && sh39_library_field(request, "baseline") != "" && sh39_library_field(request, "candidate") != "" && sh39_library_field(request, "output") != "";
}

unsafe bool sh39_flow_fallback_run(text request, ref DBuffer report) {
    if !sh39_flow_fallback_shape(request) { return false; }
    text root_input = sh39_decoded_field(request, "root"); text baseline_input = sh39_decoded_field(request, "baseline"); text candidate_input = sh39_decoded_field(request, "candidate"); text output_input = sh39_decoded_field(request, "output");
    text root = sh39_workflow_absolute(root_input); text baseline = sh39_workflow_absolute(baseline_input); text candidate = sh39_workflow_absolute(candidate_input); text output = sh39_workflow_absolute(output_input);
    sh28_platform_release_text(root_input); sh28_platform_release_text(baseline_input); sh28_platform_release_text(candidate_input); sh28_platform_release_text(output_input);
    if root == "" || baseline == "" || candidate == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if baseline != "" { sh28_platform_release_text(baseline); } if candidate != "" { sh28_platform_release_text(candidate); } if output != "" { sh28_platform_release_text(output); } return false; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(baseline); scope sh28_platform_release_text(candidate); scope sh28_platform_release_text(output);
    DBuffer baseline_hash = d_buffer_create(65); DBuffer candidate_hash = d_buffer_create(65); DBuffer executor = d_buffer_create(65); DBuffer timestamp = d_buffer_create(64); DBuffer stamp = d_buffer_create(64); DBuffer host = d_buffer_create(4096);
    bool ready = sh39_library_attributes(output) == 4294967295 && cli_release_ensure_directory(path.directory(output)) && cli_workflow_sha256(baseline, baseline_hash) && cli_workflow_sha256(candidate, candidate_hash) &&
        !sh39_library_same(baseline_hash, candidate_hash) && cli_workflow_sha256(process.executable_path(), executor) && sh39_benchmark_revision_clock(timestamp, stamp, host) &&
        sh39_library_hash(sh39_reference_path(root, "compiler/selfhost/verify_sh27_flow_fallback.py"), "a9df9a7b8c109c29228cb5b83ad86458ba09dfbf2a7eea76b96cd774a4aabba9");
    text run_root = sh39_benchmark_revision_run_directory(output, d_buffer_text(stamp)); text transition_directory = sh39_reference_path(run_root, "transition"); text transition = sh39_reference_path(transition_directory, "openc.exe"); text project = sh39_reference_path(root, "compiler/selfhost/openc.project.json");
    scope sh28_platform_release_text(run_root); scope sh28_platform_release_text(transition_directory); scope sh28_platform_release_text(transition); scope sh28_platform_release_text(project);
    DBuffer before = d_buffer_create(4194304); DBuffer after = d_buffer_create(4194304); DBuffer transition_hash = d_buffer_create(65);
    ready = ready && sh39_benchmark_revision_inputs(root, before) && sh39_library_mkdir(run_root) && sh39_library_mkdir(transition_directory);
    DBuffer command = d_buffer_create(65536); sh39_host_quote(command, baseline); d_put(command, " build"); sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", transition); sh39_content_gate_named(command, "--timings=", sh39_reference_path(transition_directory, "timings.json"));
    Sh39Capture capture = sh39_capture_create(2097152); capture.sample_interval_ms = 10;
    bool transition_built = ready && command.ok && sh39_process_capture_budget(d_buffer_text(command), root, "", 180000, 536870912, 536870912, capture) && sh39_benchmark_portfolio_capture_valid(capture, 536870912, 536870912) && capture.exit_code == 0 && cli_workflow_sha256(transition, transition_hash);
    text fixture = sh39_reference_path(run_root, "sources"); text golden_path = sh39_reference_path(root, "tests/sh39/retention/source-golden.json"); text source_project = sh39_reference_path(fixture, "openc.project.json"); scope sh28_platform_release_text(fixture); scope sh28_platform_release_text(golden_path); scope sh28_platform_release_text(source_project);
    DBuffer golden = sh39_library_read(golden_path, 1048576); bool prepared = transition_built && golden.ok && sh39_retention_sources(root, golden_path) && sh39_retention_generate(fixture, 3) && sh39_retention_input_valid(fixture, d_buffer_text(golden), 3);
    DBuffer fallback_hash = d_buffer_create(65); DBuffer threaded_hash = d_buffer_create(65); DBuffer fallback = d_buffer_create(16777216); DBuffer threaded = d_buffer_create(16777216);
    bool sampled = false;
    if prepared {
        Sh39BenchmarkRevisionSample first = sh39_parallel_sample(root, transition, source_project, sh39_reference_path(run_root, "fallback"), "auto", true, fallback_hash, fallback);
        Sh39BenchmarkRevisionSample second = sh39_parallel_sample(root, candidate, source_project, sh39_reference_path(run_root, "threaded"), "auto", true, threaded_hash, threaded);
        sampled = first.passed && second.passed;
    }
    text first_timing = sh39_library_raw(d_buffer_text(fallback), "compiler_timings"); text second_timing = sh39_library_raw(d_buffer_text(threaded), "compiler_timings");
    bool exact = fallback_hash.length == 64 && sh39_library_same(fallback_hash, threaded_hash);
    bool policy = sh39_json_integer(first_timing, "parallel_source_chunks") == 4 && sh39_json_integer(first_timing, "parallel_flow_workers") == 2 && sh39_library_raw(first_timing, "flow_threads_launched") == "false" &&
        sh39_json_integer(second_timing, "parallel_source_chunks") == 4 && sh39_json_integer(second_timing, "parallel_flow_workers") == 2 && sh39_library_raw(second_timing, "flow_threads_launched") == "true";
    bool unchanged = prepared && sh39_benchmark_revision_inputs(root, after) && sh39_library_same(before, after) && sh39_retention_input_valid(fixture, d_buffer_text(golden), 3) && sh39_hash_matches(baseline, d_buffer_text(baseline_hash)) && sh39_hash_matches(candidate, d_buffer_text(candidate_hash)) && sh39_hash_matches(transition, d_buffer_text(transition_hash)) && sh39_hash_matches(process.executable_path(), d_buffer_text(executor));
    bool passed = sampled && exact && policy && unchanged;
    d_put(report, "{\"schema\":\"openc.sh27.flow_fallback.v1\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"executing_tool_sha256\":"); cli_json_text(report, d_buffer_text(executor)); d_put(report, ",\"baseline_sha256\":"); cli_json_text(report, d_buffer_text(baseline_hash)); d_put(report, ",\"candidate_sha256\":"); cli_json_text(report, d_buffer_text(candidate_hash)); d_put(report, ",\"transition_sha256\":"); cli_json_text(report, d_buffer_text(transition_hash));
    d_put(report, ",\"transition_build\":{\"passed\":"); native_put_bool(report, transition_built); d_put(report, ",\"command\":"); cli_json_text(report, d_buffer_text(command)); d_put(report, ",\"measurement\":"); sh39_capture_report(report, capture); d_put(report, "},\"fallback\":"); if fallback.length != 0 { d_put(report, d_buffer_text(fallback)); } else { d_put(report, "null"); }
    d_put(report, ",\"threaded\":"); if threaded.length != 0 { d_put(report, d_buffer_text(threaded)); } else { d_put(report, "null"); } d_put(report, ",\"byte_exact\":"); native_put_bool(report, exact); d_put(report, ",\"threaded_and_fallback_policies_observed\":"); native_put_bool(report, policy); d_put(report, ",\"inputs_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = ready && report.ok && sh39_write_new(output, d_buffer_text(report));
    d_buffer_destroy(baseline_hash); d_buffer_destroy(candidate_hash); d_buffer_destroy(executor); d_buffer_destroy(timestamp); d_buffer_destroy(stamp); d_buffer_destroy(host); d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(transition_hash); d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(golden); d_buffer_destroy(fallback_hash); d_buffer_destroy(threaded_hash); d_buffer_destroy(fallback); d_buffer_destroy(threaded); return passed && written;
}

unsafe i32 sh39_flow_fallback_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool flow-fallback REQUEST.json\n"); return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 1048576); DBuffer report = d_buffer_create(33554432);
    if request.ok && sh39_flow_current_fallback_shape(d_buffer_text(request)) {
        bool current = sh39_flow_current_fallback_run(d_buffer_text(request), report); io.print(d_buffer_text(report)); d_buffer_destroy(request); d_buffer_destroy(report); if current { return 0; } return 1;
    }
    io.error("error[OPENC-TOOL-DEFERRED]: historical fallback reproduction is deferred; use flow_fallback_request.v2 for current same-image validation\n");
    d_buffer_destroy(request); d_buffer_destroy(report); return 64;
}
