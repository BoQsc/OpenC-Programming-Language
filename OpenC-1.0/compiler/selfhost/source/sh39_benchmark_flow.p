import system.io;
import system.memory;
import system.numeric;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_flow_regression_limit(text raw, ref f64 percent) {
    if raw == "null" { percent = 0.0; return true; }
    if raw == "" || byte_at_or_zero(raw, 0) == 34 || !sh39_json_valid(raw) { return false; }
    f64 number; status parsed = numeric.parse_f64(raw, out number); if !parsed.ok { return false; }
    if number != number || number < 0.0 || number > 100.0 { return false; } percent = number; return true;
}

unsafe bool sh39_flow_shape(text request) {
    text workload = sh39_library_field(request, "workload"); text chunks = sh39_library_raw(request, "source_chunks"); usize pairs = sh39_release_positive(request, "pairs"); f64 percent = 0.0;
    text gain = sh39_library_raw(request, "require_gain"); text difference = sh39_library_raw(request, "allow_binary_difference");
    text schema = sh39_library_field(request, "schema");
    return sh39_release_object(request, "\nschema\nroot\nbaseline\ncandidate\noutput\nworkload\npairs\nsource_chunks\nrequire_gain\nallow_binary_difference\nmax_regression_percent\n", 11) && (schema == "openc.sh39.flow_parallel_request.v1" || schema == "openc.sh39.flow_parallel_request.v2") &&
        sh39_library_field(request, "root") != "" && sh39_library_field(request, "baseline") != "" && sh39_library_field(request, "candidate") != "" && sh39_library_field(request, "output") != "" &&
        (workload == "selfhost" || workload == "large_functions" || workload == "control_flow") && pairs >= 3 && pairs <= 31 && (chunks == "2" || chunks == "4" || chunks == "\"auto\"") &&
        (gain == "true" || gain == "false") && (difference == "true" || difference == "false") && sh39_flow_regression_limit(sh39_library_raw(request, "max_regression_percent"), percent);
}

unsafe bool sh39_flow_nonregression(ptr byte metrics, usize count, bool bounded, f64 percent) {
    if metrics == null || count < 3 || count > 31 || percent != percent || percent < 0.0 || percent > 100.0 { return false; }
    f64[31] baseline = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0}; f64[31] deltas = baseline; usize index = 0;
    while index < count {
        f64 first = *reinterpret(ptr f64, metrics + index * 32); f64 second = *reinterpret(ptr f64, metrics + (31 + index) * 32); i64 micros = 0;
        if first != first || first <= 0.0 || first > 1200.0 || !sh39_benchmark_revision_round6(second - first, micros) { return false; }
        baseline[index] = first; deltas[index] = cast(f64, micros) / 1000000.0; index = index + 1;
    }
    f64 first_median = sh39_benchmark_portfolio_median(reinterpret(ptr f64, &baseline), count); f64 delta_median = sh39_benchmark_portfolio_median(reinterpret(ptr f64, &deltas), count);
    return !bounded || delta_median <= first_median * percent / 100.0;
}

bool sh39_flow_accept(bool builds, bool stable, bool selfhost, bool exact, bool allowed, bool executed, bool timing, bool require_gain, bool gain, bool regression) {
    return builds && stable && timing && (selfhost || exact || (allowed && executed)) && (!require_gain || gain) && regression;
}

unsafe bool sh39_flow_execute(text root, text program, ref DBuffer report) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, program); Sh39Capture capture = sh39_capture_create(65536); capture.sample_interval_ms = 10;
    bool passed = command.ok && sh39_process_capture_budget(d_buffer_text(command), root, "", 30000, 536870912, 536870912, capture) && sh39_benchmark_portfolio_capture_valid(capture, 536870912, 536870912) && capture.exit_code == 0 && capture.output.length == 0 && capture.errors.length == 0;
    sh39_capture_report(report, capture); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command); return passed && report.ok;
}

unsafe bool sh39_flow_run(text request, ref DBuffer report) {
    if !sh39_flow_shape(request) { return false; }
    text root_input = sh39_decoded_field(request, "root"); text baseline_input = sh39_decoded_field(request, "baseline"); text candidate_input = sh39_decoded_field(request, "candidate"); text output_input = sh39_decoded_field(request, "output");
    text root = sh39_workflow_absolute(root_input); text baseline_path = sh39_workflow_absolute(baseline_input); text candidate_path = sh39_workflow_absolute(candidate_input); text output = sh39_workflow_absolute(output_input);
    sh28_platform_release_text(root_input); sh28_platform_release_text(baseline_input); sh28_platform_release_text(candidate_input); sh28_platform_release_text(output_input);
    if root == "" || baseline_path == "" || candidate_path == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if baseline_path != "" { sh28_platform_release_text(baseline_path); } if candidate_path != "" { sh28_platform_release_text(candidate_path); } if output != "" { sh28_platform_release_text(output); } return false; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(baseline_path); scope sh28_platform_release_text(candidate_path); scope sh28_platform_release_text(output);
    text workload = sh39_library_field(request, "workload"); text chunks = sh39_library_raw(request, "source_chunks"); if chunks == "\"auto\"" { chunks = "auto"; }
    usize pairs = sh39_release_positive(request, "pairs"); bool allow_difference = sh39_library_raw(request, "allow_binary_difference") == "true"; bool require_gain = sh39_library_raw(request, "require_gain") == "true"; bool bounded = sh39_library_raw(request, "max_regression_percent") != "null"; f64 percent = 0.0;
    DBuffer baseline_image = d_buffer_create(65); DBuffer candidate_image = d_buffer_create(65); DBuffer executor = d_buffer_create(65); DBuffer timestamp = d_buffer_create(64); DBuffer stamp = d_buffer_create(64); DBuffer host = d_buffer_create(4096); DBuffer bindings = d_buffer_create(65536);
    bool ready = sh39_library_attributes(output) == 4294967295 && cli_release_ensure_directory(path.directory(output)) && cli_workflow_sha256(baseline_path, baseline_image) && cli_workflow_sha256(candidate_path, candidate_image) && cli_workflow_sha256(process.executable_path(), executor) && !sh39_library_same(baseline_image, candidate_image) &&
        sh39_flow_regression_limit(sh39_library_raw(request, "max_regression_percent"), percent) && sh39_benchmark_revision_clock(timestamp, stamp, host) && sh39_library_hash(sh39_reference_path(root, "compiler/selfhost/benchmark_sh27_flow_parallel.py"), "1b0ce026d0db69fd9b1b035a634865552ed41fbd45fce66e961d82f419a53718");
    text run_root = sh39_benchmark_revision_run_directory(output, d_buffer_text(stamp)); text checkpoint = text.concat(output, ".checkpoint.json"); scope sh28_platform_release_text(run_root); scope sh28_platform_release_text(checkpoint);
    ready = ready && sh39_library_attributes(checkpoint) == 4294967295 && sh39_library_mkdir(run_root);
    text project = text.from_utf8(null, 0); text fixture = text.from_utf8(null, 0); DBuffer golden = d_buffer_create(1048576); usize workload_index = 2; if workload == "control_flow" { workload_index = 3; }
    if workload == "selfhost" { project = sh39_reference_path(root, "compiler/selfhost/openc.project.json"); }
    else {
        text golden_path = sh39_reference_path(root, "tests/sh39/retention/source-golden.json"); DBuffer loaded = sh39_library_read(golden_path, 1048576); d_buffer_destroy(golden); golden = loaded;
        fixture = sh39_library_join(run_root, "sources"); ready = ready && golden.ok && sh39_retention_sources(root, golden_path) && sh39_retention_generate(fixture, workload_index) && sh39_retention_input_valid(fixture, d_buffer_text(golden), workload_index);
        project = sh39_library_join(fixture, "openc.project.json");
    }
    ready = ready && sh39_library_hash_input(project, 131072, bindings); ptr byte metrics = memory.alloc(1984); if metrics == null { ready = false; } else { usize offset = 0; while offset < 1984 { write_usize(metrics, offset, 0); offset = offset + 8; } }
    DBuffer baseline_samples = d_buffer_create(8388608); DBuffer candidate_samples = d_buffer_create(8388608); DBuffer baseline_hash = d_buffer_create(65); DBuffer candidate_hash = d_buffer_create(65);
    text[2] retained = {"", ""}; usize[2] counts = {0, 0}; usize completed = 0; usize pair = 0; bool all = ready; bool stable = true; bool timing = true;
    while all && pair < pairs {
        usize position = 0;
        while all && position < 2 {
            bool candidate_side = pair % 2 == 1; if position == 1 { candidate_side = !candidate_side; }
            usize side = 0; text name = "baseline"; text compiler = baseline_path; if candidate_side { side = 1; name = "candidate"; compiler = candidate_path; }
            DBuffer relative = d_buffer_create(128); d_put(relative, "pairs/pair-"); sh39_retention_pad(relative, pair + 1, 2); d_put_byte(relative, 47); d_put(relative, name); text directory = sh39_library_join(run_root, d_buffer_text(relative));
            DBuffer digest = d_buffer_create(65); DBuffer sample_record = d_buffer_create(16777216); Sh39BenchmarkRevisionSample sample = sh39_parallel_sample(root, compiler, project, directory, chunks, pair == 0, digest, sample_record);
            if pair == 0 { retained[side] = sh39_library_join(directory, "program.exe"); }
            if candidate_side {
                if counts[1] != 0 { d_put_byte(candidate_samples, 44); } d_put(candidate_samples, d_buffer_text(sample_record)); counts[1] = counts[1] + 1;
                if candidate_hash.length == 0 { d_put(candidate_hash, d_buffer_text(digest)); } stable = stable && digest.length == 64 && sh39_library_same(candidate_hash, digest);
                timing = timing && sh39_chunks_accounting(sh39_library_raw(d_buffer_text(sample_record), "compiler_timings"), true, chunks);
            } else {
                if counts[0] != 0 { d_put_byte(baseline_samples, 44); } d_put(baseline_samples, d_buffer_text(sample_record)); counts[0] = counts[0] + 1;
                if baseline_hash.length == 0 { d_put(baseline_hash, d_buffer_text(digest)); } stable = stable && digest.length == 64 && sh39_library_same(baseline_hash, digest);
            }
            usize at = (side * 31 + pair) * 32; if metrics != null { *reinterpret(ptr f64, metrics + at) = sample.seconds; write_usize(metrics, at + 8, sample.private_bytes); write_usize(metrics, at + 16, sample.job_bytes); write_usize(metrics, at + 24, sample.working_bytes); }
            all = sample.passed && sample_record.ok && baseline_samples.ok && candidate_samples.ok && baseline_hash.ok && candidate_hash.ok; d_buffer_destroy(relative); d_buffer_destroy(digest); d_buffer_destroy(sample_record); sh28_platform_release_text(directory); position = position + 1;
        }
        if all {
            completed = completed + 1; DBuffer progress = d_buffer_create(16777216); d_put(progress, "{\"schema\":\"openc.sh27.flow_parallel_checkpoint.v1\",\"pairs_completed\":"); d_put_usize(progress, completed); d_put(progress, ",\"samples\":{\"baseline\":["); d_put(progress, d_buffer_text(baseline_samples)); d_put(progress, "],\"candidate\":["); d_put(progress, d_buffer_text(candidate_samples)); d_put(progress, "]}}\n");
            if pair == 0 { all = progress.ok && sh39_write_new(checkpoint, d_buffer_text(progress)); } else { all = progress.ok && sh39_library_put_file(checkpoint, d_buffer_text(progress)); } d_buffer_destroy(progress);
        }
        pair = pair + 1;
    }
    bool exact = baseline_hash.length == 64 && sh39_library_same(baseline_hash, candidate_hash); DBuffer executions = d_buffer_create(1048576); bool semantic = false;
    if all && completed == pairs && allow_difference && workload != "selfhost" {
        d_put(executions, "\"baseline\":"); bool first = sh39_flow_execute(root, retained[0], executions); d_put(executions, ",\"candidate\":"); bool second = sh39_flow_execute(root, retained[1], executions); semantic = first && second;
    }
    Sh39BenchmarkRevisionOptions options = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = pairs, allow_difference = allow_difference, require_gain = require_gain, started = 0};
    DBuffer comparison = d_buffer_create(65536); bool gain = false; bool reduced = false; bool regression = false;
    if completed != 0 && metrics != null { reduced = sh39_benchmark_revision_comparison(options, metrics, completed, exact, d_buffer_text(baseline_hash), comparison, gain); regression = sh39_flow_nonregression(metrics, completed, bounded, percent); }
    bool unchanged = ready && sh39_hash_matches(baseline_path, d_buffer_text(baseline_image)) && sh39_hash_matches(candidate_path, d_buffer_text(candidate_image)) && sh39_hash_matches(process.executable_path(), d_buffer_text(executor)) && sh39_platform_unchanged(bindings);
    if fixture != "" { unchanged = unchanged && sh39_retention_input_valid(fixture, d_buffer_text(golden), workload_index); }
    bool builds = all && completed == pairs && reduced && unchanged; bool passed = sh39_flow_accept(builds, stable, workload == "selfhost", exact, allow_difference, semantic, timing, require_gain, gain, regression);
    bool advisory = sh39_library_field(request, "schema") == "openc.sh39.flow_parallel_request.v2";
    bool functional = sh39_flow_accept(builds, stable, workload == "selfhost", exact, allow_difference, semantic, timing, false, gain, true);
    bool historical = passed;
    passed = sh39_assessment_accept(functional, historical, advisory);
    d_put(report, "{\"schema\":"); if advisory { cli_json_text(report, "openc.sh39.flow_parallel_paired.v2"); sh39_assessment_json(report); } else { cli_json_text(report, "openc.sh27.flow_parallel_paired.v1"); }
    d_put(report, ",\"historical_threshold_met\":"); native_put_bool(report, historical); d_put(report, ",\"advisory_warning_count\":"); usize warning_count = 0; if advisory && functional && !historical { warning_count = 1; } d_put_usize(report, warning_count);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"measured_at_utc\":"); cli_json_text(report, d_buffer_text(timestamp)); d_put(report, ",\"host\":"); if host.ok && sh39_json_valid(d_buffer_text(host)) { d_put(report, d_buffer_text(host)); } else { d_put(report, "null"); }
    d_put(report, ",\"baseline\":{\"path\":"); cli_json_text(report, baseline_path); d_put(report, ",\"sha256\":"); cli_json_text(report, d_buffer_text(baseline_image)); d_put(report, "},\"candidate\":{\"path\":"); cli_json_text(report, candidate_path); d_put(report, ",\"sha256\":"); cli_json_text(report, d_buffer_text(candidate_image)); d_put(report, "},\"executing_tool_sha256\":"); cli_json_text(report, d_buffer_text(executor));
    d_put(report, ",\"workload\":"); cli_json_text(report, workload); d_put(report, ",\"project\":"); cli_json_text(report, project); d_put(report, ",\"source_chunks\":"); d_put(report, sh39_library_raw(request, "source_chunks")); d_put(report, ",\"pairs\":"); d_put_usize(report, pairs); d_put(report, ",\"pairs_completed\":"); d_put_usize(report, completed);
    d_put(report, ",\"checks\":{\"all_bounded_builds_passed\":"); native_put_bool(report, builds); d_put(report, ",\"each_revision_output_stable\":"); native_put_bool(report, stable && completed == pairs); d_put(report, ",\"cross_revision_output_exact\":"); native_put_bool(report, exact);
    d_put(report, ",\"cross_revision_semantic_equivalence\":"); native_put_bool(report, semantic); d_put(report, ",\"binary_difference_allowed\":"); native_put_bool(report, allow_difference); d_put(report, ",\"candidate_flow_policy_valid\":"); native_put_bool(report, timing && completed == pairs); d_put(report, ",\"parallel_gain_required\":"); native_put_bool(report, require_gain); d_put(report, ",\"parallel_gain_passed\":"); native_put_bool(report, gain); d_put(report, ",\"max_regression_percent\":"); d_put(report, sh39_library_raw(request, "max_regression_percent")); d_put(report, ",\"nonregression_passed\":"); native_put_bool(report, regression); d_put(report, "},\"comparison\":"); if comparison.length != 0 { d_put(report, d_buffer_text(comparison)); } else { d_put(report, "null"); }
    d_put(report, ",\"samples\":{\"baseline\":["); d_put(report, d_buffer_text(baseline_samples)); d_put(report, "],\"candidate\":["); d_put(report, d_buffer_text(candidate_samples)); d_put(report, "]},\"executions\":{"); d_put(report, d_buffer_text(executions)); d_put(report, "},\"inputs_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(output, d_buffer_text(report));
    if retained[0] != "" { sh28_platform_release_text(retained[0]); } if retained[1] != "" { sh28_platform_release_text(retained[1]); } if fixture != "" { sh28_platform_release_text(fixture); } if project != "" { sh28_platform_release_text(project); }
    memory.free(metrics); d_buffer_destroy(baseline_image); d_buffer_destroy(candidate_image); d_buffer_destroy(executor); d_buffer_destroy(timestamp); d_buffer_destroy(stamp); d_buffer_destroy(host); d_buffer_destroy(bindings); d_buffer_destroy(golden); d_buffer_destroy(baseline_samples); d_buffer_destroy(candidate_samples); d_buffer_destroy(baseline_hash); d_buffer_destroy(candidate_hash); d_buffer_destroy(executions); d_buffer_destroy(comparison); return passed && written;
}

unsafe i32 sh39_flow_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool benchmark-flow REQUEST.json\n"); return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 1048576); DBuffer report = d_buffer_create(33554432);
    if !request.ok || !sh39_flow_shape(d_buffer_text(request)) { d_buffer_destroy(request); d_buffer_destroy(report); return 64; }
    bool passed = sh39_flow_run(d_buffer_text(request), report); d_buffer_destroy(request); d_buffer_destroy(report); if passed { return 0; } return 1;
}
