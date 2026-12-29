import system.file;
import system.memory;
import system.text;

text sh39_benchmark_portfolio_module(usize index) {
    if index == 0 { return "alpha"; } if index == 1 { return "beta"; }
    if index == 2 { return "gamma"; } return "zapp";
}

unsafe bool sh39_benchmark_portfolio_fixture(text directory, ref DBuffer identity) {
    bool passed = sh39_library_mkdir(directory); DBuffer project = d_buffer_create(8192);
    d_put(project, "{\"name\":\"native-cache-medium\",\"version\":\"0.1.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{");
    usize module = 0;
    while passed && module < 4 {
        if module != 0 { d_put_byte(project, 44); }
        sh39_json_text(project, sh39_benchmark_portfolio_module(module)); d_put(project, ":["); usize file_index = 0;
        while passed && file_index < 6 {
            DBuffer name = d_buffer_create(64); d_put_byte(name, 109); d_put_usize(name, module);
            d_put_byte(name, 95); d_put_usize(name, file_index); d_put(name, ".p");
            if file_index != 0 { d_put_byte(project, 44); } sh39_json_text(project, d_buffer_text(name));
            DBuffer source = d_buffer_create(32768);
            if module == 3 && file_index == 0 {
                d_put(source, "import alpha; import beta; import gamma;\ni32 main() { return alpha.f0_0_0(1) + beta.f1_0_0(1) + gamma.f2_0_0(1) + f3_0_0(1); }\n");
            }
            usize function = 0;
            while function < 128 {
                d_put(source, "export i32 f"); d_put_usize(source, module); d_put_byte(source, 95);
                d_put_usize(source, file_index); d_put_byte(source, 95); d_put_usize(source, function);
                d_put(source, "(i32 x) { i32 a = x + 1; i32 b = a * 2; return b + 2; }\n"); function = function + 1;
            }
            text filename = sh39_resources_join(directory, d_buffer_text(name));
            passed = source.ok && name.ok && sh39_write_new(filename, d_buffer_text(source));
            sh28_platform_release_text(filename); d_buffer_destroy(source); d_buffer_destroy(name); file_index = file_index + 1;
        }
        d_put_byte(project, 93); module = module + 1;
    }
    d_put(project, "}}\n"); text manifest_path = sh39_resources_join(directory, "openc.project.json");
    passed = passed && project.ok && sh39_write_new(manifest_path, d_buffer_text(project));
    sh28_platform_release_text(manifest_path); d_buffer_destroy(project);
    return passed && sh39_benchmark_portfolio_fixture_catalog(directory, identity);
}

unsafe bool sh39_benchmark_portfolio_fixture_catalog(text directory, ref DBuffer identity) {
    Sh39ContentSet members = sh39_content_gate_set();
    DBuffer files = d_buffer_create(8192); DBuffer directories = d_buffer_create(8192);
    bool passed = sh39_content_gate_listing(directory, files, directories) && directories.length == 0;
    usize cursor = 0;
    while passed && cursor < files.length {
        usize first = cursor; while cursor < files.length && *(files.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        passed = sh39_content_gate_add(members, project_slice(d_buffer_text(files), first, cursor - first)); cursor = cursor + 1;
    }
    passed = passed && members.count == 25 && sh39_benchmark_portfolio_catalog(directory, members, identity);
    sh39_content_gate_set_destroy(reinterpret(ptr byte, &members)); d_buffer_destroy(files); d_buffer_destroy(directories); return passed;
}

struct Sh39BenchmarkPortfolioSample {
    f64 seconds;
    usize private_bytes;
    usize working_bytes;
    usize job_bytes;
    usize groups;
    bool passed;
}

unsafe Sh39BenchmarkPortfolioSample sh39_benchmark_portfolio_sample(text compiler, text fixture, text work,
    usize number, bool cached, usize groups, text expected_hash, ref DBuffer digest, ref DBuffer report) {
    Sh39BenchmarkPortfolioSample sample = Sh39BenchmarkPortfolioSample{seconds = 0.0, private_bytes = 0,
        working_bytes = 0, job_bytes = 0, groups = 0, passed = false};
    DBuffer name = d_buffer_create(64); d_put(name, "sample-"); d_put_usize(name, number);
    text directory = sh39_resources_join(work, d_buffer_text(name));
    text output = sh39_resources_join(directory, "program.exe"); text timings = sh39_resources_join(directory, "timings.json");
    text project = sh39_resources_join(fixture, "openc.project.json");
    bool ready = sh39_library_attributes(directory) == 4294967295 && sh39_library_mkdir(directory);
    DBuffer command = d_buffer_create(65536); sh39_host_quote(command, compiler); d_put(command, " build");
    sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", output);
    sh39_content_gate_named(command, "--timings=", timings); if !cached { d_put(command, " --no-cache"); }
    Sh39Capture capture = sh39_capture_create(1048576); capture.sample_interval_ms = 10;
    bool passed = ready && command.ok && sh39_process_capture(d_buffer_text(command), work, "", 120000, capture) &&
        sh39_benchmark_portfolio_capture_valid(capture, 268435456, 67108864) &&
        capture.elapsed_ticks > 0 && capture.ticks_per_second > 0;
    DBuffer timing = d_buffer_create(2097152);
    passed = passed && cli_workflow_sha256(output, digest) && sh39_content_gate_read(timings, 2097152, timing);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(timing)); passed = passed && document.ok;
    usize cache = sh39_jfield(document, 0, "object_cache");
    if passed && cached {
        usize hits = sh39_jnumber(document, cache, "hits"); usize misses = sh39_jnumber(document, cache, "misses");
        usize failures = sh39_jnumber(document, cache, "publish_failures");
        passed = document.ok && hits == 0 && failures == 0 && misses >= 2 && (groups == 0 || groups == misses);
        sample.groups = misses;
    }
    if expected_hash != "" { passed = passed && expected_hash == d_buffer_text(digest); }
    if capture.ticks_per_second != 0 { sample.seconds = cast(f64, capture.elapsed_ticks) / cast(f64, capture.ticks_per_second); }
    sample.private_bytes = capture.peak_private; sample.working_bytes = capture.peak_working_set; sample.job_bytes = capture.peak_job_private;
    d_put(report, "{\"command\":"); sh39_json_text(report, d_buffer_text(command));
    d_put(report, ",\"measurement\":{\"elapsed_seconds\":"); sh39_benchmark_portfolio_number(report, sample.seconds);
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, sample.private_bytes);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, sample.working_bytes);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, sample.job_bytes);
    d_put(report, ",\"exit_code\":");
    if capture.exit_observed { sh39_workflow_put_i32(report, capture.exit_code); } else { d_put(report, "null"); }
    d_put(report, ",\"memory_limit_exceeded\":"); native_put_bool(report, capture.memory_exceeded);
    d_put(report, ",\"timed_out\":"); native_put_bool(report, capture.timed_out);
    d_put(report, ",\"stdout_truncated\":"); native_put_bool(report, capture.output_exceeded && capture.output.length == capture.output.capacity);
    d_put(report, ",\"stderr_truncated\":"); native_put_bool(report, capture.output_exceeded && capture.errors.length == capture.errors.capacity);
    d_put(report, ",\"native_guard\":"); sh39_capture_report(report, capture); d_put(report, "},\"sha256\":");
    sh39_json_text(report, d_buffer_text(digest)); d_put(report, ",\"cache\":");
    if document.ok && sh39_jkind(document, cache, 1) { d_put(report, sh39_jraw(document, cache)); } else { d_put(report, "{}"); }
    d_put(report, ",\"frontend\":"); usize frontend = sh39_jfield(document, 0, "frontend_cache");
    if document.ok && sh39_jkind(document, frontend, 1) { d_put(report, sh39_jraw(document, frontend)); } else { d_put(report, "{}"); }
    d_put(report, ",\"phases_ms\":"); usize phases = sh39_jfield(document, 0, "phases_ms");
    if document.ok && phases < document.nodes.length { d_put(report, sh39_jraw(document, phases)); } else { d_put(report, "null"); }
    bool removed = ready && sh39_benchmark_portfolio_remove_tree(work, d_buffer_text(name), 0);
    passed = passed && removed && report.ok;
    d_put(report, ",\"owned_payloads_removed\":"); native_put_bool(report, removed);
    d_put(report, ",\"passed\":"); native_put_bool(report, passed); d_put_byte(report, 125); sample.passed = passed && report.ok;
    if !report.ok {
        report.length = 0; report.ok = true;
        d_put(report, "{\"passed\":false,\"evidence_complete\":false,\"error\":\"bounded native observation report capacity exceeded\"}");
        sample.passed = false;
    }
    sh39_jdestroy(document); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
    d_buffer_destroy(timing); d_buffer_destroy(name); d_buffer_destroy(command);
    sh28_platform_release_text(directory); sh28_platform_release_text(output); sh28_platform_release_text(timings); sh28_platform_release_text(project);
    return sample;
}
