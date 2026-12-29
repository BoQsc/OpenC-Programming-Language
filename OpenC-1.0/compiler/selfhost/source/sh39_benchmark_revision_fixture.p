import system.file;
import system.memory;
import system.path;
import system.text;

unsafe text sh39_benchmark_revision_filename(usize index) {
    DBuffer name = d_buffer_create(64); d_put(name, "source_");
    name.ok = sh39_benchmark_revision_integer(name.data, name.capacity, name.length, index, 4) && name.ok;
    d_put(name, ".p"); return d_buffer_text(name);
}

unsafe bool sh39_benchmark_revision_tree(text directory, bool control, ref DBuffer tree) {
    usize files = 8; if control { files = 4; } return sh39_benchmark_source_tree(directory, files, tree);
}

unsafe bool sh39_benchmark_source_tree(text directory, usize files, ref DBuffer tree) {
    if files == 0 || files > 32768 { return false; } usize index = 0; usize total = 0;
    DBuffer records = d_buffer_create(files * 128 + 32); DBuffer combined = d_buffer_create(files * 80 + 32); bool passed = true;
    while passed && index < files {
        text name = sh39_benchmark_revision_filename(index); text filename = sh39_resources_join(directory, name);
        DBuffer digest = d_buffer_create(65); usize measured_bytes; status sized = sh39_file_size(filename, out measured_bytes);
        usize bytes = 0; if sized.ok { bytes = measured_bytes; }
        passed = sized.ok && sh39_content_gate_path_safe(directory, name) && cli_workflow_sha256(filename, digest);
        if index != 0 { d_put_byte(records, 44); }
        d_put(records, "{\"path\":"); sh39_json_text(records, name); d_put(records, ",\"bytes\":"); d_put_usize(records, bytes);
        d_put(records, ",\"sha256\":"); sh39_json_text(records, d_buffer_text(digest)); d_put_byte(records, 125);
        d_put(combined, name); d_put_byte(combined, 0); d_put(combined, d_buffer_text(digest)); d_put_byte(combined, 10); total = total + bytes;
        d_buffer_destroy(digest); sh28_platform_release_text(name); sh28_platform_release_text(filename); index = index + 1;
    }
    DBuffer hash = d_buffer_create(65); if passed { winmd_sha256_hex(combined.data, combined.length, hash); }
    d_put(tree, "{\"files\":"); d_put_usize(tree, files); d_put(tree, ",\"bytes\":"); d_put_usize(tree, total);
    d_put(tree, ",\"sha256\":"); sh39_json_text(tree, d_buffer_text(hash)); d_put(tree, ",\"records\":["); d_put(tree, d_buffer_text(records)); d_put(tree, "]}");
    passed = passed && records.ok && combined.ok && hash.ok && tree.ok;
    d_buffer_destroy(hash); d_buffer_destroy(records); d_buffer_destroy(combined); return passed;
}

unsafe bool sh39_benchmark_revision_fixture(text run_root, bool control, ref DBuffer project_path, ref DBuffer tree) {
    text corpus = sh39_resources_join(run_root, "corpus"); text directory = sh39_resources_join(corpus, "openc");
    bool passed = sh39_library_mkdir(corpus) && sh39_library_mkdir(directory); usize files = 8; if control { files = 4; }
    DBuffer project = d_buffer_create(8192);
    d_put(project, "{\n  \"name\": \"sh27-"); if control { d_put(project, "control_flow"); } else { d_put(project, "large_functions"); }
    d_put(project, "\",\n  \"version\": \"1.0.0\",\n  \"edition\": \"OpenC 1.0\",\n  \"profile\": \"standard\",\n  \"target\": \"windows-x86_64\",\n  \"modules\": {\n");
    usize index = 0;
    while passed && index < files {
        text name = sh39_benchmark_revision_filename(index); text filename = sh39_resources_join(directory, name);
        DBuffer source = d_buffer_create(1048576);
        passed = sh39_benchmark_revision_source(control, index, source.data, source.capacity, source.length) &&
            sh39_write_new(filename, d_buffer_text(source));
        if index != 0 { d_put(project, ",\n"); } d_put(project, "    \"sh27.source_");
        project.ok = sh39_benchmark_revision_integer(project.data, project.capacity, project.length, index, 4) && project.ok;
        d_put(project, "\": [\n      "); sh39_json_text(project, name); d_put(project, "\n    ]");
        d_buffer_destroy(source); sh28_platform_release_text(name); sh28_platform_release_text(filename); index = index + 1;
    }
    d_put(project, "\n  },\n  \"output_directory\": \"build\"\n}\n"); text manifest = sh39_resources_join(directory, "openc.project.json");
    passed = passed && project.ok && sh39_write_new(manifest, d_buffer_text(project)) && sh39_benchmark_revision_tree(directory, control, tree);
    if passed { d_put(project_path, manifest); }
    d_buffer_destroy(project); sh28_platform_release_text(corpus); sh28_platform_release_text(directory); sh28_platform_release_text(manifest); return passed && project_path.ok;
}

struct Sh39BenchmarkRevisionSample { f64 seconds; usize private_bytes; usize job_bytes; usize working_bytes; bool passed; }

unsafe Sh39BenchmarkRevisionSample sh39_benchmark_revision_sample(ref Sh39BenchmarkRevisionOptions options, text compiler,
    text project, text directory, ref DBuffer hash, ref DBuffer report) {
    Sh39BenchmarkRevisionSample sample = Sh39BenchmarkRevisionSample{seconds = 0.0, private_bytes = 0, job_bytes = 0, working_bytes = 0, passed = false};
    cli_release_ensure_directory(path.directory(directory)); usize free_bytes = 0;
    bool ready = sh39_retention_headroom(path.directory(directory), free_bytes) && sh39_library_mkdir(directory);
    text output = sh39_resources_join(directory, "program.exe"); text timing = sh39_resources_join(directory, "openc-timings.json");
    DBuffer command = d_buffer_create(65536); sh39_host_quote(command, compiler); d_put(command, " build");
    sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", output); sh39_content_gate_named(command, "--timings=", timing);
    Sh39Capture compiled = sh39_capture_create(2097152); Sh39Capture executed = sh39_capture_create(2097152);
    bool built = ready && sh39_benchmark_revision_capture(options, command, directory, 0, compiled);
    usize bytes = 0; bool exists = sh39_executable_identity(output, hash, bytes); built = built && exists;
    DBuffer timings = d_buffer_create(2097152); bool timing_valid = true;
    if sh39_library_attributes(timing) != 4294967295 { timing_valid = sh39_content_gate_read(timing, 2097152, timings) && sh39_json_valid(d_buffer_text(timings)); }
    bool ran = false; bool unchanged = false; DBuffer execution = d_buffer_create(32768); sh39_host_quote(execution, output);
    if built && timing_valid && sh39_hash_matches(output, d_buffer_text(hash)) {
        ran = sh39_benchmark_revision_capture(options, execution, directory, 30000, executed);
        unchanged = sh39_hash_matches(output, d_buffer_text(hash));
    }
    if compiled.ticks_per_second != 0 { sample.seconds = cast(f64, compiled.elapsed_ticks) / cast(f64, compiled.ticks_per_second); }
    sample.private_bytes = compiled.peak_private; sample.job_bytes = compiled.peak_job_private; sample.working_bytes = compiled.peak_working_set;
    sample.passed = built && timing_valid && ran && unchanged;
    d_put(report, "{\"command\":"); sh39_json_text(report, d_buffer_text(command)); d_put(report, ",\"elapsed_seconds\":"); sh39_benchmark_portfolio_number(report, sample.seconds);
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, sample.private_bytes); d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, sample.job_bytes);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, sample.working_bytes); d_put(report, ",\"disk_free_bytes_before\":"); d_put_usize(report, free_bytes);
    d_put(report, ",\"output_exists\":"); native_put_bool(report, exists); d_put(report, ",\"output_bytes\":"); d_put_usize(report, bytes);
    d_put(report, ",\"output_sha256\":"); if exists { sh39_json_text(report, d_buffer_text(hash)); } else { d_put(report, "null"); }
    d_put(report, ",\"output_path\":"); sh39_json_text(report, output); d_put(report, ",\"compiler_timings\":");
    if timing_valid && timings.length != 0 { d_put(report, d_buffer_text(timings)); } else { d_put(report, "null"); }
    d_put(report, ",\"compiler_measurement\":"); sh39_capture_report(report, compiled);
    d_put(report, ",\"program_measurement\":"); sh39_capture_report(report, executed);
    sh39_benchmark_revision_flat(report, compiled, ""); sh39_benchmark_revision_flat(report, executed, "program_");
    d_put(report, ",\"program_elapsed_seconds\":");
    if executed.ticks_per_second != 0 { sh39_benchmark_portfolio_number(report, cast(f64, executed.elapsed_ticks) / cast(f64, executed.ticks_per_second)); } else { d_put(report, "null"); }
    d_put(report, ",\"program_peak_private_bytes\":"); d_put_usize(report, executed.peak_private);
    d_put(report, ",\"program_peak_job_private_bytes\":"); d_put_usize(report, executed.peak_job_private);
    d_put(report, ",\"program_peak_working_set_bytes\":"); d_put_usize(report, executed.peak_working_set);
    d_put(report, ",\"compiler_configuration_verified\":true,\"execution_pending\":false,\"program_silence_required\":false,\"program_output_matches\":"); native_put_bool(report, ran);
    d_put(report, ",\"program_output_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"program_sha256_before_execution\":"); if built { sh39_json_text(report, d_buffer_text(hash)); } else { d_put(report, "null"); }
    d_put(report, ",\"program_sha256_after_execution\":"); if unchanged { sh39_json_text(report, d_buffer_text(hash)); } else { d_put(report, "null"); }
    d_put(report, ",\"profile\":\"original-paired-revision-512-512\",\"original_compile_timeout_seconds\":null,\"workflow_deadline_ms\":1200000,\"program_timeout_ms\":30000,\"passed\":");
    native_put_bool(report, sample.passed); d_put_byte(report, 125);
    if !report.ok { report.length = 0; report.ok = true; d_put(report, "{\"passed\":false,\"error\":\"bounded revision sample report overflow\"}"); sample.passed = false; }
    bool retained = sh39_benchmark_revision_write(directory, "program.exe.measurement.json", report);
    sample.passed = sample.passed && retained;
    if exists && sh39_content_gate_path_safe(directory, "program.exe") { sample.passed = sh39_library_remove(output) && sample.passed; }
    sh39_capture_destroy_owner(reinterpret(ptr byte, &compiled)); sh39_capture_destroy_owner(reinterpret(ptr byte, &executed));
    d_buffer_destroy(command); d_buffer_destroy(execution); d_buffer_destroy(timings); sh28_platform_release_text(output); sh28_platform_release_text(timing); return sample;
}
