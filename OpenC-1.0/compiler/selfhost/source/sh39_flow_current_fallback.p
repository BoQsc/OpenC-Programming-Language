import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_flow_current_fallback_shape(text request) {
    return sh39_release_object(request, "\nschema\nroot\ncompiler\noutput\n", 4) && sh39_library_field(request, "schema") == "openc.sh39.flow_fallback_request.v2" &&
        sh39_library_field(request, "root") != "" && sh39_library_field(request, "compiler") != "" && sh39_library_field(request, "output") != "";
}

unsafe bool sh39_flow_current_fallback_run(text request, ref DBuffer report) {
    if !sh39_flow_current_fallback_shape(request) { return false; }
    text root_input = sh39_decoded_field(request, "root"); text compiler_input = sh39_decoded_field(request, "compiler"); text output_input = sh39_decoded_field(request, "output");
    text root = sh39_workflow_absolute(root_input); text compiler = sh39_workflow_absolute(compiler_input); text output = sh39_workflow_absolute(output_input);
    sh28_platform_release_text(root_input); sh28_platform_release_text(compiler_input); sh28_platform_release_text(output_input);
    if root == "" || compiler == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if compiler != "" { sh28_platform_release_text(compiler); } if output != "" { sh28_platform_release_text(output); } return false; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(compiler); scope sh28_platform_release_text(output);
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    DBuffer original = d_buffer_create(65536); bool existed = false;
    DBuffer digest = d_buffer_create(65); DBuffer executor = d_buffer_create(65); DBuffer timestamp = d_buffer_create(64); DBuffer stamp = d_buffer_create(64); DBuffer information = d_buffer_create(4096);
    bool ready = host.ok && sh39_library_attributes(output) == 4294967295 && cli_release_ensure_directory(path.directory(output)) && cli_workflow_sha256(compiler, digest) && cli_workflow_sha256(process.executable_path(), executor) &&
        sh39_files_environment_get(host, "OPENC_FLOW_THREADS", original, existed) && sh39_benchmark_revision_clock(timestamp, stamp, information);
    text run_root = sh39_benchmark_revision_run_directory(output, d_buffer_text(stamp)); text fixture = sh39_reference_path(run_root, "sources"); text project = sh39_reference_path(fixture, "openc.project.json"); text golden_path = sh39_reference_path(root, "tests/sh39/retention/source-golden.json");
    scope sh28_platform_release_text(run_root); scope sh28_platform_release_text(fixture); scope sh28_platform_release_text(project); scope sh28_platform_release_text(golden_path);
    DBuffer golden = sh39_library_read(golden_path, 1048576); ready = ready && golden.ok && sh39_retention_sources(root, golden_path) && sh39_library_mkdir(run_root) && sh39_retention_generate(fixture, 3) && sh39_retention_input_valid(fixture, d_buffer_text(golden), 3);
    DBuffer fallback_hash = d_buffer_create(65); DBuffer threaded_hash = d_buffer_create(65); DBuffer fallback = d_buffer_create(16777216); DBuffer threaded = d_buffer_create(16777216); DBuffer executions = d_buffer_create(1048576);
    text fallback_directory = sh39_reference_path(run_root, "fallback"); text threaded_directory = sh39_reference_path(run_root, "threaded"); scope sh28_platform_release_text(fallback_directory); scope sh28_platform_release_text(threaded_directory);
    bool sampled = false; bool restored = false; ptr byte disabled = sh28_platform_utf16("off");
    if ready && disabled != null {
        bool configured = sh39_files_environment_set(host, "OPENC_FLOW_THREADS", disabled);
        if configured {
            Sh39BenchmarkRevisionSample first = sh39_parallel_sample(root, compiler, project, fallback_directory, "auto", true, fallback_hash, fallback);
            bool enabled = sh39_files_environment_set(host, "OPENC_FLOW_THREADS", null);
            if enabled { Sh39BenchmarkRevisionSample second = sh39_parallel_sample(root, compiler, project, threaded_directory, "auto", true, threaded_hash, threaded); sampled = first.passed && second.passed; }
        }
        ptr byte previous = null; if existed { previous = original.data; }
        restored = sh39_files_environment_set(host, "OPENC_FLOW_THREADS", previous);
        DBuffer after = d_buffer_create(65536); bool now_exists = false;
        restored = restored && sh39_files_environment_get(host, "OPENC_FLOW_THREADS", after, now_exists) && now_exists == existed && sh39_library_same(original, after); d_buffer_destroy(after);
    }
    memory.free(disabled);
    text first_timing = sh39_library_raw(d_buffer_text(fallback), "compiler_timings"); text second_timing = sh39_library_raw(d_buffer_text(threaded), "compiler_timings");
    bool exact = fallback_hash.length == 64 && sh39_library_same(fallback_hash, threaded_hash);
    bool policy = sh39_json_integer(first_timing, "parallel_source_chunks") == 4 && sh39_json_integer(first_timing, "parallel_flow_workers") == 2 && sh39_library_raw(first_timing, "flow_threads_launched") == "false" && sh39_json_integer(second_timing, "parallel_source_chunks") == 4 && sh39_json_integer(second_timing, "parallel_flow_workers") == 2 && sh39_library_raw(second_timing, "flow_threads_launched") == "true";
    bool ran = false;
    if sampled && exact && policy && restored { d_put(executions, "\"fallback\":"); bool first_run = sh39_flow_execute(root, sh39_reference_path(fallback_directory, "program.exe"), executions); d_put(executions, ",\"threaded\":"); bool second_run = sh39_flow_execute(root, sh39_reference_path(threaded_directory, "program.exe"), executions); ran = first_run && second_run; }
    bool unchanged = ready && sh39_retention_input_valid(fixture, d_buffer_text(golden), 3) && sh39_hash_matches(compiler, d_buffer_text(digest)) && sh39_hash_matches(process.executable_path(), d_buffer_text(executor));
    bool passed = sampled && exact && policy && restored && ran && unchanged;
    d_put(report, "{\"schema\":\"openc.sh39.flow_fallback.v2\",\"implementation_language\":\"OpenC\",\"method\":\"same compiler; explicit OPENC_FLOW_THREADS=off versus ordinary threaded launch\",\"historical_bootstrap_reproduced\":false,\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(digest)); d_put(report, ",\"executing_tool_sha256\":"); cli_json_text(report, d_buffer_text(executor));
    d_put(report, ",\"fallback\":"); if fallback.length != 0 { d_put(report, d_buffer_text(fallback)); } else { d_put(report, "null"); } d_put(report, ",\"threaded\":"); if threaded.length != 0 { d_put(report, d_buffer_text(threaded)); } else { d_put(report, "null"); }
    d_put(report, ",\"byte_exact\":"); native_put_bool(report, exact); d_put(report, ",\"threaded_and_fallback_policies_observed\":"); native_put_bool(report, policy); d_put(report, ",\"process_environment_restored\":"); native_put_bool(report, restored); d_put(report, ",\"inputs_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"executions\":{"); d_put(report, d_buffer_text(executions)); d_put(report, "},\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = ready && report.ok && sh39_write_new(output, d_buffer_text(report));
    d_buffer_destroy(original); d_buffer_destroy(digest); d_buffer_destroy(executor); d_buffer_destroy(timestamp); d_buffer_destroy(stamp); d_buffer_destroy(information); d_buffer_destroy(golden); d_buffer_destroy(fallback_hash); d_buffer_destroy(threaded_hash); d_buffer_destroy(fallback); d_buffer_destroy(threaded); d_buffer_destroy(executions); return passed && written;
}
