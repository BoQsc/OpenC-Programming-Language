import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_parallel_shape(text request) {
    text workload = sh39_library_field(request, "workload"); text chunks = sh39_library_raw(request, "source_chunks"); usize pairs = sh39_release_positive(request, "pairs");
    text schema = sh39_library_field(request, "schema");
    return sh39_release_object(request, "\nschema\nroot\ncompiler\noutput\nworkload\npairs\nsource_chunks\nrequire_gain\n", 8) && (schema == "openc.sh39.native_parallel_request.v1" || schema == "openc.sh39.native_parallel_request.v2") &&
        sh39_library_field(request, "root") != "" && sh39_library_field(request, "compiler") != "" && sh39_library_field(request, "output") != "" && pairs >= 3 && pairs <= 31 &&
        (workload == "selfhost" || workload == "many_files" || workload == "large_functions" || workload == "control_flow") &&
        (chunks == "2" || chunks == "4" || chunks == "\"auto\"") && (sh39_library_raw(request, "require_gain") == "true" || sh39_library_raw(request, "require_gain") == "false");
}

unsafe Sh39BenchmarkRevisionSample sh39_parallel_sample(text root, text compiler, text project, text directory, text chunks, bool retained, ref DBuffer hash, ref DBuffer report) {
    Sh39BenchmarkRevisionSample sample = Sh39BenchmarkRevisionSample{seconds = 0.0, private_bytes = 0, job_bytes = 0, working_bytes = 0, passed = false};
    usize free_bytes = 0; bool ready = cli_release_ensure_directory(path.directory(directory)) && sh39_retention_headroom(path.directory(directory), free_bytes) && sh39_library_mkdir(directory);
    text output = sh39_library_join(directory, "program.exe"); text timing = sh39_library_join(directory, "timings.json"); text artifact = sh39_library_join(directory, "artifact.json");
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " artifact --kind=exe"); sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", output);
    sh39_content_gate_named(command, "--timings=", timing); sh39_content_gate_named(command, "--report=", artifact); sh39_content_gate_named(command, "--source-chunks=", chunks);
    Sh39Capture capture = sh39_capture_create(2097152); capture.sample_interval_ms = 10;
    bool ran = ready && command.ok && sh39_process_capture_budget(d_buffer_text(command), root, "", 180000, 536870912, 536870912, capture) && sh39_benchmark_portfolio_capture_valid(capture, 536870912, 536870912);
    DBuffer timings = sh39_library_read(timing, 2097152); usize output_bytes = 0; usize observed_bytes; status measured = sh39_file_size(output, out observed_bytes); if measured.ok { output_bytes = observed_bytes; }
    bool exists = measured.ok; bool passed = ran && capture.exit_code == 0 && timings.ok && sh39_json_valid(d_buffer_text(timings)) && sh39_library_field(d_buffer_text(timings), "status") == "PASS" && exists && cli_workflow_sha256(output, hash);
    if capture.ticks_per_second != 0 { sample.seconds = cast(f64, capture.elapsed_ticks) / cast(f64, capture.ticks_per_second); }
    sample.private_bytes = capture.peak_private; sample.job_bytes = capture.peak_job_private; sample.working_bytes = capture.peak_working_set;
    d_put(report, "{\"command\":"); cli_json_text(report, d_buffer_text(command)); d_put(report, ",\"elapsed_seconds\":"); sh39_benchmark_portfolio_number(report, sample.seconds);
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, sample.private_bytes); d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, sample.job_bytes); d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, sample.working_bytes);
    d_put(report, ",\"native_guard\":"); sh39_capture_report(report, capture); sh39_benchmark_revision_flat(report, capture, "");
    d_put(report, ",\"disk_free_bytes_before\":"); d_put_usize(report, free_bytes); d_put(report, ",\"output_exists_at_measurement\":"); native_put_bool(report, exists); d_put(report, ",\"output_sha256\":"); if hash.length == 64 { cli_json_text(report, d_buffer_text(hash)); } else { d_put(report, "null"); }
    d_put(report, ",\"output_bytes\":"); if exists { d_put_usize(report, output_bytes); } else { d_put(report, "null"); } d_put(report, ",\"output_path\":"); cli_json_text(report, output); d_put(report, ",\"compiler_timings\":"); if timings.ok && sh39_json_valid(d_buffer_text(timings)) { d_put(report, d_buffer_text(timings)); } else { d_put(report, "null"); }
    bool removed = true; if passed && !retained { removed = sh39_content_gate_path_safe(directory, "program.exe") && sh39_library_remove(output); }
    d_put(report, ",\"binary_retained\":"); native_put_bool(report, retained || !passed); d_put(report, ",\"passed\":"); native_put_bool(report, passed && removed); d_put_byte(report, 125);
    text measurement = sh39_library_join(directory, "measurement.json"); bool written = report.ok && sh39_write_new(measurement, d_buffer_text(report));
    sample.passed = passed && removed && written; sh28_platform_release_text(measurement); sh28_platform_release_text(output); sh28_platform_release_text(timing); sh28_platform_release_text(artifact); d_buffer_destroy(command); d_buffer_destroy(timings); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); return sample;
}

unsafe bool sh39_parallel_comparison(usize requested, ptr byte metrics, usize count, bool identical, text hash, ref DBuffer report, ref bool gain) {
    if count == 0 { d_put(report, "null"); gain = false; return false; }
    Sh39BenchmarkRevisionOptions options = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = requested, allow_difference = false, require_gain = false, started = 0};
    DBuffer comparison = d_buffer_create(65536); bool complete = sh39_benchmark_revision_comparison(options, metrics, count, identical, hash, comparison, gain);
    text value = d_buffer_text(comparison); d_put(report, "{\"serial\":"); d_put(report, sh39_library_raw(value, "baseline")); d_put(report, ",\"parallel\":"); d_put(report, sh39_library_raw(value, "candidate"));
    d_put(report, ",\"parallel_minus_serial_seconds\":"); d_put(report, sh39_library_raw(value, "candidate_minus_baseline_seconds")); d_put(report, ",\"median_paired_delta_seconds\":"); d_put(report, sh39_library_raw(value, "median_paired_delta_seconds"));
    d_put(report, ",\"parallel_wins\":"); d_put(report, sh39_library_raw(value, "candidate_wins")); d_put(report, ",\"ties\":"); d_put(report, sh39_library_raw(value, "ties")); d_put(report, ",\"parallel_losses\":"); d_put(report, sh39_library_raw(value, "candidate_losses"));
    d_put(report, ",\"output_sha256\":"); d_put(report, sh39_library_raw(value, "output_sha256")); d_put_byte(report, 125); d_buffer_destroy(comparison); return complete && report.ok;
}

unsafe bool sh39_parallel_run(text request, ref DBuffer report) {
    if !sh39_parallel_shape(request) { return false; }
    text root_input = sh39_decoded_field(request, "root"); text compiler_input = sh39_decoded_field(request, "compiler"); text output_input = sh39_decoded_field(request, "output");
    text root = sh39_workflow_absolute(root_input); text compiler = sh39_workflow_absolute(compiler_input); text output = sh39_workflow_absolute(output_input);
    sh28_platform_release_text(root_input); sh28_platform_release_text(compiler_input); sh28_platform_release_text(output_input);
    if root == "" || compiler == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if compiler != "" { sh28_platform_release_text(compiler); } if output != "" { sh28_platform_release_text(output); } return false; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(compiler); scope sh28_platform_release_text(output);
    usize pairs = sh39_release_positive(request, "pairs"); text workload = sh39_library_field(request, "workload"); text chunks = sh39_library_raw(request, "source_chunks"); if chunks == "\"auto\"" { chunks = "auto"; }
    bool require_gain = sh39_library_raw(request, "require_gain") == "true";
    DBuffer timestamp = d_buffer_create(64); DBuffer stamp = d_buffer_create(64); DBuffer host = d_buffer_create(4096); DBuffer image = d_buffer_create(65); DBuffer bindings = d_buffer_create(65536);
    bool ready = sh39_library_attributes(output) == 4294967295 && sh39_benchmark_revision_clock(timestamp, stamp, host) && cli_workflow_sha256(compiler, image) && cli_release_ensure_directory(path.directory(output));
    text run_root = sh39_benchmark_revision_run_directory(output, d_buffer_text(stamp)); text checkpoint = text.concat(output, ".checkpoint.json");
    scope sh28_platform_release_text(run_root); scope sh28_platform_release_text(checkpoint);
    ready = ready && sh39_library_attributes(checkpoint) == 4294967295 && sh39_library_mkdir(run_root) &&
        sh39_library_hash(sh39_library_join(root, "compiler/selfhost/benchmark_sh27_native_parallel.py"), "cec2551848beddd161779de96d19a468f61b3fd99243c4d55c0dfb61f9ef7d21") &&
        sh39_library_hash(sh39_library_join(root, "compiler/selfhost/benchmark_sh27_production.py"), "253303caea3ee1099b74647a905596cba4a5458d433c5330660bbaaa1da85dcd") &&
        sh39_library_hash(sh39_library_join(root, "compiler/selfhost/windows_process_measure.py"), "0f4ea55d2ed830779c82b8e4518d44e9b7e31cf94c10e2b4fdcdba6db249ba8c");
    text project = text.from_utf8(null, 0); text fixture = text.from_utf8(null, 0); DBuffer golden = d_buffer_create(1048576); usize workload_index = 0;
    if workload == "selfhost" { project = sh39_library_join(root, "compiler/selfhost/openc.project.json"); }
    else {
        workload_index = 1; while workload_index < 4 && sh39_retention_name(workload_index) != workload { workload_index = workload_index + 1; }
        text golden_path = sh39_library_join(root, "tests/sh39/retention/source-golden.json"); DBuffer loaded = sh39_library_read(golden_path, 1048576); d_buffer_destroy(golden); golden = loaded;
        fixture = sh39_library_join(run_root, "sources"); ready = ready && workload_index < 4 && golden.ok && sh39_retention_sources(root, golden_path) && sh39_retention_generate(fixture, workload_index) && sh39_retention_input_valid(fixture, d_buffer_text(golden), workload_index);
        project = sh39_library_join(fixture, "openc.project.json"); sh28_platform_release_text(golden_path);
    }
    DBuffer source = d_buffer_create(65536); d_put(source, "{\"project\":"); cli_json_text(source, project);
    if workload != "selfhost" {
        DBuffer tree = d_buffer_create(8192); ready = ready && sh39_benchmark_source_tree(fixture, sh39_retention_files(workload_index), tree);
        d_put(source, ",\"directory\":"); cli_json_text(source, fixture); d_put(source, ",\"sources\":["); usize source_index = 0;
        while source_index < sh39_retention_files(workload_index) { if source_index != 0 { d_put_byte(source, 44); } text relative_name = sh39_retention_filename(source_index); text source_path = sh39_library_join(fixture, relative_name); cli_json_text(source, source_path); sh28_platform_release_text(relative_name); sh28_platform_release_text(source_path); source_index = source_index + 1; }
        d_put(source, "],\"tree\":"); if tree.ok && sh39_json_valid(d_buffer_text(tree)) { d_put(source, d_buffer_text(tree)); } else { d_put(source, "null"); }
        d_put(source, ",\"equivalent_functions\":"); d_put_usize(source, sh39_retention_files(workload_index) * sh39_retention_functions(workload_index)); d_put(source, ",\"operations_per_function\":"); d_put_usize(source, sh39_retention_operations(workload_index));
        d_put(source, ",\"executed_functions\":"); d_put_usize(source, sh39_retention_functions(workload_index)); d_put(source, ",\"expected_exit_code\":0,\"golden_fixture_verified\":"); native_put_bool(source, ready); d_buffer_destroy(tree);
    }
    d_put_byte(source, 125); ready = ready && source.ok && sh39_library_hash_input(project, 131072, bindings);
    ptr byte metrics = memory.alloc(1984); if metrics == null { ready = false; } else { usize offset = 0; while offset < 1984 { write_usize(metrics, offset, 0); offset = offset + 8; } }
    DBuffer serial = d_buffer_create(8388608); DBuffer parallel = d_buffer_create(8388608); DBuffer first_hash = d_buffer_create(65); usize[2] sample_counts = {0, 0};
    bool all = ready; bool exact = true; usize pair = 0; usize completed = 0;
    while all && pair < pairs {
        usize position = 0;
        while all && position < 2 {
            bool parallel_side = pair % 2 == 1; if position == 1 { parallel_side = !parallel_side; } usize side = 0; text name = "serial"; text selected_chunks = "1";
            if parallel_side { side = 1; name = "parallel"; selected_chunks = chunks; }
            DBuffer relative = d_buffer_create(128); d_put(relative, "pairs/pair-"); sh39_retention_pad(relative, pair + 1, 2); d_put_byte(relative, 47); d_put(relative, name);
            text directory = sh39_library_join(run_root, d_buffer_text(relative)); DBuffer digest = d_buffer_create(65); DBuffer sample_record = d_buffer_create(16777216);
            Sh39BenchmarkRevisionSample sample = sh39_parallel_sample(root, compiler, project, directory, selected_chunks, pair == 0, digest, sample_record);
            if parallel_side { if sample_counts[1] != 0 { d_put_byte(parallel, 44); } d_put(parallel, d_buffer_text(sample_record)); sample_counts[1] = sample_counts[1] + 1; }
            else { if sample_counts[0] != 0 { d_put_byte(serial, 44); } d_put(serial, d_buffer_text(sample_record)); sample_counts[0] = sample_counts[0] + 1; }
            if first_hash.length == 0 { d_put(first_hash, d_buffer_text(digest)); } exact = exact && digest.length == 64 && d_buffer_text(digest) == d_buffer_text(first_hash);
            usize at = (side * 31 + pair) * 32; if metrics != null { *reinterpret(ptr f64, metrics + at) = sample.seconds; write_usize(metrics, at + 8, sample.private_bytes); write_usize(metrics, at + 16, sample.job_bytes); write_usize(metrics, at + 24, sample.working_bytes); }
            all = sample.passed && sample_record.ok && serial.ok && parallel.ok && first_hash.ok; d_buffer_destroy(relative); d_buffer_destroy(digest); d_buffer_destroy(sample_record); sh28_platform_release_text(directory); position = position + 1;
        }
        if all {
            completed = completed + 1; DBuffer progress = d_buffer_create(33554432); d_put(progress, "{\"schema\":\"openc.sh27.native_parallel_checkpoint.v1\",\"compiler_sha256\":"); cli_json_text(progress, d_buffer_text(image));
            d_put(progress, ",\"workload\":"); cli_json_text(progress, workload); d_put(progress, ",\"source_chunks\":"); d_put(progress, sh39_library_raw(request, "source_chunks")); d_put(progress, ",\"pairs_requested\":"); d_put_usize(progress, pairs); d_put(progress, ",\"pairs_completed\":"); d_put_usize(progress, completed);
            d_put(progress, ",\"samples\":{\"serial\":["); d_put(progress, d_buffer_text(serial)); d_put(progress, "],\"parallel\":["); d_put(progress, d_buffer_text(parallel)); d_put(progress, "]}}\n");
            if pair == 0 { all = progress.ok && sh39_write_new(checkpoint, d_buffer_text(progress)); } else { all = progress.ok && sh39_library_put_file(checkpoint, d_buffer_text(progress)); } d_buffer_destroy(progress);
        }
        pair = pair + 1;
    }
    DBuffer comparison = d_buffer_create(65536); bool gain = false; bool reduced = sh39_parallel_comparison(pairs, metrics, completed, exact, d_buffer_text(first_hash), comparison, gain);
    bool unchanged = ready && sh39_hash_matches(compiler, d_buffer_text(image)) && sh39_platform_unchanged(bindings);
    if fixture != "" { unchanged = unchanged && sh39_retention_input_valid(fixture, d_buffer_text(golden), workload_index); }
    bool advisory = sh39_library_field(request, "schema") == "openc.sh39.native_parallel_request.v2";
    bool functional = all && completed == pairs && reduced && exact && unchanged;
    bool historical = functional && (!require_gain || gain);
    bool complete = sh39_assessment_accept(functional, historical, advisory);
    d_put(report, "{\"schema\":"); if advisory { cli_json_text(report, "openc.sh39.native_parallel_paired.v2"); sh39_assessment_json(report); } else { cli_json_text(report, "openc.sh27.native_parallel_paired.v1"); }
    d_put(report, ",\"historical_threshold_met\":"); native_put_bool(report, historical); d_put(report, ",\"advisory_warning_count\":"); usize warning_count = 0; if advisory && functional && !historical { warning_count = 1; } d_put_usize(report, warning_count);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"measured_at_utc\":"); cli_json_text(report, d_buffer_text(timestamp)); d_put(report, ",\"host\":"); if host.ok && sh39_json_valid(d_buffer_text(host)) { d_put(report, d_buffer_text(host)); } else { d_put(report, "null"); }
    d_put(report, ",\"compiler\":{\"path\":"); cli_json_text(report, compiler); d_put(report, ",\"sha256\":"); cli_json_text(report, d_buffer_text(image)); d_put(report, "},\"workload\":"); cli_json_text(report, workload); d_put(report, ",\"source\":"); d_put(report, d_buffer_text(source)); d_put(report, ",\"pairs\":"); d_put_usize(report, pairs); d_put(report, ",\"pairs_completed\":"); d_put_usize(report, completed);
    d_put(report, ",\"source_chunks\":"); d_put(report, sh39_library_raw(request, "source_chunks")); d_put(report, ",\"binary_retention\":\"first pair retained; later hashes recorded before removal\",\"checks\":{\"all_outputs_byte_exact\":"); native_put_bool(report, exact && completed == pairs);
    d_put(report, ",\"all_bounded_builds_passed\":"); native_put_bool(report, all && completed == pairs); d_put(report, ",\"parallel_gain_required\":"); native_put_bool(report, require_gain); d_put(report, ",\"parallel_gain_passed\":"); native_put_bool(report, gain); d_put(report, ",\"inputs_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, "},\"comparison\":"); d_put(report, d_buffer_text(comparison)); d_put(report, ",\"samples\":{\"serial\":["); d_put(report, d_buffer_text(serial)); d_put(report, "],\"parallel\":["); d_put(report, d_buffer_text(parallel)); d_put(report, "]},\"partial\":"); native_put_bool(report, completed != pairs); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(output, d_buffer_text(report));
    memory.free(metrics); d_buffer_destroy(timestamp); d_buffer_destroy(stamp); d_buffer_destroy(host); d_buffer_destroy(image); d_buffer_destroy(bindings); d_buffer_destroy(source); d_buffer_destroy(golden); d_buffer_destroy(serial); d_buffer_destroy(parallel); d_buffer_destroy(first_hash); d_buffer_destroy(comparison); sh28_platform_release_text(project); sh28_platform_release_text(fixture); return complete && written;
}

unsafe i32 sh39_parallel_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool benchmark-parallel REQUEST.json\n"); return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 1048576); DBuffer report = d_buffer_create(33554432);
    if !request.ok || !sh39_parallel_shape(d_buffer_text(request)) { d_buffer_destroy(request); d_buffer_destroy(report); return 64; }
    bool passed = sh39_parallel_run(d_buffer_text(request), report); d_buffer_destroy(request); d_buffer_destroy(report); if passed { return 0; } return 1;
}
