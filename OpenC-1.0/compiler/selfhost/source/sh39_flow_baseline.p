import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_flow_baseline_shape(text request) {
    return sh39_release_object(request, "\nschema\nroot\nbaseline_ref\nseed\nseed_sha256\noutput\n", 6) &&
        sh39_library_field(request, "schema") == "openc.sh39.flow_baseline_request.v1" && sh39_library_field(request, "root") != "" &&
        sh39_library_field(request, "baseline_ref") != "" && text.byte_length(sh39_library_field(request, "baseline_ref")) <= 255 &&
        sh39_library_field(request, "seed") != "" && sh39_digest_valid(sh39_library_field(request, "seed_sha256")) && sh39_library_field(request, "output") != "";
}

unsafe bool sh39_flow_baseline_run(text request, ref DBuffer report) {
    if !sh39_flow_baseline_shape(request) { return false; }
    text root_input = sh39_decoded_field(request, "root"); text seed_input = sh39_decoded_field(request, "seed"); text output_input = sh39_decoded_field(request, "output"); text reference = sh39_decoded_field(request, "baseline_ref");
    text root = sh39_workflow_absolute(root_input); text seed = sh39_workflow_absolute(seed_input); text output = sh39_workflow_absolute(output_input);
    sh28_platform_release_text(root_input); sh28_platform_release_text(seed_input); sh28_platform_release_text(output_input);
    if root == "" || seed == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if seed != "" { sh28_platform_release_text(seed); } if output != "" { sh28_platform_release_text(output); } sh28_platform_release_text(reference); return false; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(seed); scope sh28_platform_release_text(output); scope sh28_platform_release_text(reference);
    if sh39_library_attributes(output) != 4294967295 { return false; }
    text seed_hash = sh39_library_field(request, "seed_sha256"); DBuffer executor = d_buffer_create(65); DBuffer commit = d_buffer_create(64);
    Sh39BenchmarkRevisionOptions options = Sh39BenchmarkRevisionOptions{root = root, seed = seed, baseline = reference, output = output, workload = "", pairs = 3, allow_difference = false, require_gain = false, started = process.monotonic_milliseconds()};
    bool admitted = sh39_hash_matches(seed, seed_hash) && cli_workflow_sha256(process.executable_path(), executor) &&
        sh39_library_hash(sh39_reference_path(root, "OpenC-1.0/compiler/selfhost/prepare_sh27_flow_baseline.py"), "5b6d19cbed93872465a9c06acf0d14db11b76be64834e2d554aa5e8c804c8655") &&
        sh39_benchmark_revision_resolve(options, reference, commit);
    bool created = admitted && cli_release_ensure_directory(path.directory(output)) && sh39_library_mkdir(output);
    text checkout = sh39_reference_path(output, "checkout"); text project_root = sh39_reference_path(checkout, "OpenC-1.0");
    scope sh28_platform_release_text(checkout); scope sh28_platform_release_text(project_root);
    DBuffer compiler = d_buffer_create(32768); DBuffer compiler_hash = d_buffer_create(65); DBuffer bootstrap = d_buffer_create(33554432);
    bool restored = created && sh39_benchmark_revision_restore(options, checkout, d_buffer_text(commit));
    bool built = restored && sh39_benchmark_revision_bootstrap(options, project_root, output, "baseline", compiler, compiler_hash, bootstrap);
    bool removed = true; if created && sh39_library_attributes(checkout) != 4294967295 { removed = sh39_benchmark_portfolio_remove_tree(output, "checkout", 0); }
    bool unchanged = admitted && sh39_hash_matches(seed, seed_hash) && sh39_hash_matches(process.executable_path(), d_buffer_text(executor));
    bool passed = built && removed && unchanged && compiler.length != 0 && sh39_hash_matches(d_buffer_text(compiler), d_buffer_text(compiler_hash));
    d_put(report, "{\"schema\":\"openc.sh27.flow_baseline.v1\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"operating_system_dependency\":\"Windows\",\"external_tool_dependency\":\"Git (local object checkout only)\",\"executing_tool_sha256\":"); cli_json_text(report, d_buffer_text(executor));
    d_put(report, ",\"baseline_commit\":"); cli_json_text(report, d_buffer_text(commit)); d_put(report, ",\"seed_sha256\":"); cli_json_text(report, seed_hash);
    d_put(report, ",\"compiler\":"); cli_json_text(report, d_buffer_text(compiler)); d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(compiler_hash)); d_put(report, ",\"bootstrap\":");
    if bootstrap.ok && sh39_json_valid(d_buffer_text(bootstrap)) { d_put(report, d_buffer_text(bootstrap)); } else { d_put(report, "null"); }
    d_put(report, ",\"owned_checkout_removed\":"); native_put_bool(report, removed); d_put(report, ",\"inputs_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = created && report.ok && sh39_write_new(sh39_reference_path(output, "baseline.json"), d_buffer_text(report));
    d_buffer_destroy(executor); d_buffer_destroy(commit); d_buffer_destroy(compiler); d_buffer_destroy(compiler_hash); d_buffer_destroy(bootstrap); return passed && written;
}

unsafe i32 sh39_flow_baseline_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool flow-baseline REQUEST.json\n"); return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 1048576); DBuffer report = d_buffer_create(33554432);
    if !request.ok || !sh39_flow_baseline_shape(d_buffer_text(request)) { d_buffer_destroy(request); d_buffer_destroy(report); return 64; }
    bool passed = sh39_flow_baseline_run(d_buffer_text(request), report); io.print(d_buffer_text(report)); d_buffer_destroy(request); d_buffer_destroy(report); if passed { return 0; } return 1;
}
