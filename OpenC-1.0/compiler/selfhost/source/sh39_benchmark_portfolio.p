import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39BenchmarkPortfolioOptions { text root; text output; }

unsafe bool sh39_benchmark_portfolio_options(ref Sh39BenchmarkPortfolioOptions options) {
    usize seen = 0; usize index = 2;
    while index < process.argument_count() {
        text value = process.argument(index); usize bit = 0;
        if cli_has_prefix(value, "--root=") { bit = 1; options.root = cli_remove_prefix(value, "--root="); }
        else if cli_has_prefix(value, "--output=") { bit = 2; options.output = cli_remove_prefix(value, "--output="); }
        else { return false; }
        if (seen & bit) != 0 { return false; } seen = seen | bit; index = index + 1;
    }
    if seen != 3 { return false; }
    return sh39_benchmark_portfolio_validate_options(options);
}

unsafe bool sh39_benchmark_portfolio_validate_options(ref Sh39BenchmarkPortfolioOptions options) {
    if options.root == "" || options.output == "" || cli_contains_byte(options.root, 0) || cli_contains_byte(options.output, 0) { return false; }
    options.root = sh39_workflow_absolute(options.root); options.output = sh39_workflow_absolute(options.output);
    return options.root != "" && options.output != "" && options.root != options.output;
}

unsafe bool sh39_benchmark_portfolio_record(text output, text name, ref DBuffer contents) {
    text filename = sh39_resources_join(output, name);
    bool passed = contents.ok && sh39_write_new(filename, d_buffer_text(contents));
    sh28_platform_release_text(filename); return passed;
}

unsafe bool sh39_benchmark_portfolio_run(ref Sh39BenchmarkPortfolioOptions options) {
    DBuffer pins = d_buffer_create(8192); DBuffer changes = d_buffer_create(2097152);
    DBuffer manifest = d_buffer_create(2097152); DBuffer project = d_buffer_create(2097152);
    text scripts = sh39_resources_join(options.root, "OpenC-1.0/compiler/selfhost");
    text manifest_path = sh39_resources_join(scripts, "openc.project.json");
    bool passed = sh39_benchmark_portfolio_pin_policy(options.root, pins) &&
        sh39_benchmark_portfolio_git(options.root, "diff --name-only", sh39_benchmark_portfolio_base(),
            " -- OpenC-1.0/compiler/selfhost/source", changes) &&
        sh39_benchmark_portfolio_allowed(d_buffer_text(changes)) &&
        sh39_content_gate_read(manifest_path, 2097152, manifest) &&
        sh39_benchmark_portfolio_project(d_buffer_text(manifest), scripts, project);
    DBuffer inputs = d_buffer_create(4194304); Sh39ContentSet members = sh39_content_gate_set();
    passed = passed && sh39_benchmark_portfolio_walk(scripts, "source", 0, members) && members.count > 0 &&
        sh39_benchmark_portfolio_catalog(scripts, members, inputs);
    DBuffer preflight = d_buffer_create(8388608);
    d_put(preflight, "{\"schema\":\"openc.sh39.cache_portfolio_inputs.v1\",\"authority_pins\":"); d_put(preflight, d_buffer_text(pins));
    d_put(preflight, ",\"baseline_source_commit\":"); sh39_json_text(preflight, sh39_benchmark_portfolio_base());
    d_put(preflight, ",\"changed_paths\":"); sh39_json_text(preflight, d_buffer_text(changes));
    d_put(preflight, ",\"source_files\":"); if inputs.length != 0 { d_put(preflight, d_buffer_text(inputs)); } else { d_put(preflight, "[]"); }
    DBuffer manifest_hash = d_buffer_create(65); winmd_sha256_hex(manifest.data, manifest.length, manifest_hash);
    d_put(preflight, ",\"project_sha256\":"); sh39_json_text(preflight, d_buffer_text(manifest_hash));
    d_put(preflight, ",\"passed\":"); native_put_bool(preflight, passed); d_put(preflight, "}\n");
    passed = sh39_benchmark_portfolio_record(options.output, "inputs.json", preflight) && passed;
    DBuffer compilers = d_buffer_create(16384); d_put_byte(compilers, 123); usize design = 0;
    text baseline_folder = sh39_resources_join(options.output, "baseline");
    text baseline = sh39_benchmark_portfolio_generation(baseline_folder, 3, ".exe");
    while passed && design < 3 {
        text folder = sh39_resources_join(options.output, sh39_benchmark_portfolio_design(design));
        DBuffer catalog = d_buffer_create(4194304);
        passed = sh39_benchmark_portfolio_snapshot(options.root, scripts, folder, design, members, d_buffer_text(project), catalog);
        if passed { passed = sh39_benchmark_portfolio_record(folder, "source-hashes.json", catalog); }
        text seed = baseline;
        if design == 0 { seed = sh39_resources_join(options.root, ".github/bootstrap/openc-stage0.exe"); }
        if design != 0 { d_put_byte(compilers, 44); }
        sh39_json_text(compilers, sh39_benchmark_portfolio_design(design)); d_put_byte(compilers, 58);
        if passed { passed = sh39_benchmark_portfolio_bootstrap(options.root, folder, seed, design, compilers); }
        else { d_put(compilers, "null"); }
        if design == 0 { sh28_platform_release_text(seed); }
        sh28_platform_release_text(folder); d_buffer_destroy(catalog); design = design + 1;
    }
    d_put(compilers, "}\n"); passed = sh39_benchmark_portfolio_record(options.output, "compilers.json", compilers) && passed;
    DBuffer results = d_buffer_create(32768); d_put_byte(results, 123); usize repeat = 1; usize completed = 0; bool all_collected = true;
    while passed && repeat <= 2 {
        usize position = 0;
        while passed && position < 2 {
            usize selected = position + 1; if repeat == 2 { selected = 2 - position; }
            text name = sh39_benchmark_portfolio_design(selected); text folder = sh39_resources_join(options.output, name);
            text compiler = sh39_benchmark_portfolio_generation(folder, 3, ".exe");
            DBuffer report_name = d_buffer_create(128); d_put(report_name, name); d_put(report_name, "-31-");
            d_put_usize(report_name, repeat); d_put(report_name, ".json");
            text report_path = sh39_resources_join(options.output, d_buffer_text(report_name));
            DBuffer work_name = d_buffer_create(128); d_put(work_name, name); d_put_byte(work_name, 45);
            d_put_usize(work_name, repeat); d_put(work_name, "-work"); text work = sh39_resources_join(options.output, d_buffer_text(work_name));
            DBuffer compact = d_buffer_create(8192);
            bool collected = sh39_benchmark_portfolio_pairs(compiler, baseline, work, report_path, compact);
            if completed != 0 { d_put_byte(results, 44); }
            work_name.length = 0; d_put(work_name, name); d_put_byte(work_name, 45); d_put_usize(work_name, repeat);
            sh39_json_text(results, d_buffer_text(work_name)); d_put_byte(results, 58); d_put(results, d_buffer_text(compact));
            completed = completed + 1;
            all_collected = all_collected && collected;
            passed = compact.ok && sh39_json_valid(d_buffer_text(compact)) && passed;
            sh28_platform_release_text(folder); sh28_platform_release_text(compiler); sh28_platform_release_text(report_path); sh28_platform_release_text(work);
            d_buffer_destroy(compact); d_buffer_destroy(work_name); d_buffer_destroy(report_name); position = position + 1;
        }
        repeat = repeat + 1;
    }
    d_put_byte(results, 125); DBuffer qualified = d_buffer_create(256);
    bool reduced = sh39_benchmark_portfolio_reduce(d_buffer_text(results), qualified);
    DBuffer after = d_buffer_create(4194304); DBuffer final_pins = d_buffer_create(8192);
    Sh39ContentSet final_members = sh39_content_gate_set();
    bool unchanged = sh39_benchmark_portfolio_walk(scripts, "source", 0, final_members) &&
        sh39_benchmark_portfolio_catalog(scripts, final_members, after) && sh39_library_same(inputs, after) &&
        sh39_hash_matches(manifest_path, d_buffer_text(manifest_hash)) && sh39_benchmark_portfolio_pin_policy(options.root, final_pins);
    bool complete = passed && all_collected && completed == 4 && reduced && unchanged;
    DBuffer report = d_buffer_create(65536);
    d_put(report, "{\"schema\":\"openc.sh27.cold_cache_portfolio.v1\",\"implementation_language\":\"OpenC\",\"status\":");
    if complete { sh39_json_text(report, "EVIDENCE_COMPLETE"); } else { sh39_json_text(report, "FAIL"); }
    d_put(report, ",\"baseline_source_commit\":"); sh39_json_text(report, sh39_benchmark_portfolio_base());
    d_put(report, ",\"pairs_per_variant_per_repeat\":31,\"observations_per_side\":5,\"null_control\":\"same baseline and cold cache operation\",\"independent_repeats\":2,\"results\":");
    d_put(report, d_buffer_text(results)); d_put(report, ",\"qualified\":");
    if complete { d_put(report, d_buffer_text(qualified)); } else { d_put(report, "[]"); }
    d_put(report, ",\"source_and_authorities_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"production_promotion_authorized\":false,\"qualification_claim\":false,\"python_invoked\":false,\"powershell_invoked\":false,\"git_dependency\":\"revision metadata and source bytes, not a benchmark oracle\",\"profiles\":{\"outer\":{\"private_bytes\":536870912,\"working_set_bytes\":268435456,\"sample_interval_ms\":100,\"timeout_ms\":1500000,\"capture_bytes_per_stream\":8388608},\"baseline_transition\":{\"private_bytes\":536870912,\"working_set_bytes\":268435456,\"sample_interval_ms\":10,\"timeout_ms\":180000,\"capture_bytes_per_stream\":2097152},\"ordinary_generation\":{\"private_bytes\":268435456,\"working_set_bytes\":67108864,\"sample_interval_ms\":10,\"timeout_ms\":180000,\"capture_bytes_per_stream\":2097152},\"ordinary_fixture\":{\"private_bytes\":268435456,\"working_set_bytes\":67108864,\"sample_interval_ms\":10,\"timeout_ms\":120000,\"capture_bytes_per_stream\":1048576}}}\n");
    bool retained = sh39_benchmark_portfolio_record(options.output, "portfolio.json", report);
    d_buffer_destroy(pins); d_buffer_destroy(changes); d_buffer_destroy(manifest); d_buffer_destroy(project); d_buffer_destroy(inputs);
    d_buffer_destroy(preflight); d_buffer_destroy(manifest_hash); d_buffer_destroy(compilers); d_buffer_destroy(results); d_buffer_destroy(qualified);
    d_buffer_destroy(after); d_buffer_destroy(final_pins); d_buffer_destroy(report); sh39_content_gate_set_destroy(reinterpret(ptr byte, &members));
    sh39_content_gate_set_destroy(reinterpret(ptr byte, &final_members));
    sh28_platform_release_text(scripts); sh28_platform_release_text(manifest_path); sh28_platform_release_text(baseline_folder); sh28_platform_release_text(baseline);
    return complete && retained;
}

unsafe i32 sh39_benchmark_portfolio_worker_command() {
    Sh39BenchmarkPortfolioOptions options = Sh39BenchmarkPortfolioOptions{root = "", output = ""};
    if !sh39_benchmark_portfolio_options(options) { return 64; }
    text invocation_path = sh39_resources_join(options.output, "invocation.json"); DBuffer invocation = d_buffer_create(65536);
    bool valid = sh39_content_gate_path_safe(options.output, "invocation.json") && sh39_content_gate_read(invocation_path, 65536, invocation);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(invocation));
    valid = valid && document.ok && sh39_jget(document, 0, "root") == options.root &&
        sh39_jget(document, 0, "output") == options.output && sh39_hash_matches(process.executable_path(), sh39_jget(document, 0, "runner_sha256"));
    sh39_jdestroy(document); d_buffer_destroy(invocation); sh28_platform_release_text(invocation_path);
    if !valid { return 1; }
    if sh39_benchmark_portfolio_run(options) { return 0; } return 1;
}

unsafe i32 sh39_benchmark_portfolio_command() {
    Sh39BenchmarkPortfolioOptions options = Sh39BenchmarkPortfolioOptions{root = "", output = ""};
    if !sh39_benchmark_portfolio_options(options) {
        io.error("usage: openc tool benchmark-portfolio --root=REPOSITORY --output=FRESH-DIRECTORY\n"); return 64;
    }
    return sh39_benchmark_portfolio_execute(options);
}

unsafe i32 sh39_benchmark_portfolio_execute(ref Sh39BenchmarkPortfolioOptions options) {
    cli_release_ensure_directory(path.directory(options.output));
    if sh39_library_attributes(options.output) != 4294967295 || !sh39_library_mkdir(options.output) { return 1; }
    DBuffer identity = d_buffer_create(65); bool ready = cli_workflow_sha256(process.executable_path(), identity);
    DBuffer invocation = d_buffer_create(65536); d_put(invocation, "{\"root\":"); sh39_json_text(invocation, options.root);
    d_put(invocation, ",\"output\":"); sh39_json_text(invocation, options.output);
    d_put(invocation, ",\"runner_sha256\":"); sh39_json_text(invocation, d_buffer_text(identity)); d_put(invocation, "}\n");
    ready = ready && sh39_benchmark_portfolio_record(options.output, "invocation.json", invocation);
    DBuffer command = d_buffer_create(65536); sh39_host_quote(command, process.executable_path()); d_put(command, " tool benchmark-portfolio-worker");
    sh39_content_gate_named(command, "--root=", options.root); sh39_content_gate_named(command, "--output=", options.output);
    Sh39Capture capture = sh39_capture_create(8388608); capture.sample_interval_ms = 100;
    bool ran = ready && command.ok && sh39_process_capture_budget(d_buffer_text(command), options.root, "", 1500000, 536870912, 268435456, capture);
    bool passed = ran && capture.exit_observed && capture.exit_code == 0 && capture.complete && capture.guarded_before_execution &&
        !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded &&
        capture.private_limit == 536870912 && capture.job_private_limit == 536870912 && capture.working_set_limit == 268435456 &&
        capture.sample_interval_ms == 100 && !capture.root_only_process_limit &&
        sh39_hash_matches(process.executable_path(), d_buffer_text(identity));
    DBuffer report = d_buffer_create(67108864); d_put(report, "{\"schema\":\"openc.sh39.cache_portfolio_outer_guard.v1\",\"status\":");
    sh39_put_status(report, passed); d_put(report, ",\"runner_sha256\":"); sh39_json_text(report, d_buffer_text(identity));
    d_put(report, ",\"measurement\":"); sh39_capture_report(report, capture); d_put(report, ",\"qualification_claim\":false}\n");
    passed = sh39_benchmark_portfolio_record(options.output, "outer-guard.json", report) && passed;
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(report); d_buffer_destroy(command); d_buffer_destroy(identity); d_buffer_destroy(invocation);
    if passed { io.println("benchmark-portfolio: EVIDENCE_COMPLETE (no promotion authorized)"); return 0; }
    io.error("benchmark-portfolio: FAIL (partial JSON evidence retained)\n"); return 1;
}


unsafe bool sh39_benchmark_portfolio_ci_request(text source, ref Sh39BenchmarkPortfolioOptions options) {
    if text.byte_length(source) > 65536 || !sh39_release_object(source, "\nschema\nroot\noutput\n", 3) ||
        sh39_library_field(source, "schema") != "openc.sh39.cache_portfolio_request.v1" { return false; }
    options.root = sh39_library_field(source, "root"); options.output = sh39_library_field(source, "output");
    return sh39_benchmark_portfolio_validate_options(options);
}

unsafe bool sh39_benchmark_portfolio_ci_contracts() {
    text source = "{\"schema\":\"openc.sh39.cache_portfolio_request.v1\",\"root\":\".\",\"output\":\"artifacts/portfolio\"}";
    Sh39BenchmarkPortfolioOptions options = Sh39BenchmarkPortfolioOptions{root = "", output = ""};
    if !sh39_benchmark_portfolio_ci_request(source, options) || options.root == options.output { return false; }
    text patterns = "\"output\":\"artifacts/portfolio\"\0\"root\":\".\"\0\"root\":\".\"\0\"root\":\".\"\0\"root\":\".\"\0\"output\":\"artifacts/portfolio\"\0openc.sh39.cache_portfolio_request.v1\0,\"output\":\"artifacts/portfolio\"\0\"output\":\"artifacts/portfolio\"\0";
    text replacements = "\"output\":\"artifacts/portfolio\",\"extra\":0\0\"root\":\".\",\"root\":\".\"\0\"root\":null\0\"root\":\"\"\0\"root\":\"\\u0000\"\0\"output\":\".\"\0other\0\0\"output\":false\0";
    usize index = 0;
    while index < 9 {
        DBuffer changed = d_buffer_create(4096); sh39_library_replace(changed, source, sh39_ci_table_value(patterns, index), sh39_ci_table_value(replacements, index));
        Sh39BenchmarkPortfolioOptions negative = Sh39BenchmarkPortfolioOptions{root = "", output = ""};
        bool rejected = changed.ok && !sh39_benchmark_portfolio_ci_request(d_buffer_text(changed), negative); d_buffer_destroy(changed);
        if !rejected { return false; } index = index + 1;
    }
    return true;
}

unsafe i32 sh39_benchmark_portfolio_ci_command() {
    if process.argument_count() != 3 { return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 65536); ptr byte owner = reinterpret(ptr byte, &request); scope d_buffer_destroy_owner(owner);
    Sh39BenchmarkPortfolioOptions options = Sh39BenchmarkPortfolioOptions{root = "", output = ""};
    if !request.ok || !sh39_benchmark_portfolio_ci_request(d_buffer_text(request), options) { io.error("invalid cache-portfolio CI request; benchmark profiles are fixed\n"); return 64; }
    return sh39_benchmark_portfolio_execute(options);
}
