import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_benchmark_revision_write(text root, text name, ref DBuffer data) {
    text filename = sh39_resources_join(root, name); bool passed = data.ok && sh39_write_new(filename, d_buffer_text(data));
    sh28_platform_release_text(filename); return passed;
}

unsafe bool sh39_benchmark_revision_git(ref Sh39BenchmarkRevisionOptions options, ref DBuffer command, ref DBuffer output) {
    usize timeout = sh39_benchmark_revision_remaining(options, 0); Sh39Capture capture = sh39_capture_create(2097152); capture.sample_interval_ms = 10;
    bool passed = timeout != 0 && command.ok && sh39_process_capture(d_buffer_text(command), options.root, "", timeout, capture) &&
        sh39_benchmark_portfolio_capture_valid(capture, 268435456, 67108864) && sh28_utf8_valid(d_buffer_text(capture.output));
    if passed { d_put(output, d_buffer_text(capture.output)); }
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); return passed && output.ok;
}

unsafe bool sh39_benchmark_revision_resolve(ref Sh39BenchmarkRevisionOptions options, text refname, ref DBuffer commit) {
    DBuffer command = d_buffer_create(65536); DBuffer expression = d_buffer_create(2048); DBuffer output = d_buffer_create(1024);
    d_put(expression, refname); d_put(expression, "^{commit}");
    sh39_host_quote(command, "git"); d_put(command, " rev-parse --verify --end-of-options "); sh39_host_quote(command, d_buffer_text(expression));
    bool passed = expression.ok && sh39_benchmark_revision_git(options, command, output);
    while output.length != 0 && (cast(u8, *(output.data + output.length - 1)) == 10 || cast(u8, *(output.data + output.length - 1)) == 13) { output.length = output.length - 1; }
    passed = passed && output.length == 40; usize index = 0;
    while passed && index < output.length {
        u8 digit = cast(u8, *(output.data + index)); passed = is_digit(digit) || (digit >= 97 && digit <= 102); index = index + 1;
    }
    if passed { d_put(commit, d_buffer_text(output)); }
    d_buffer_destroy(command); d_buffer_destroy(expression); d_buffer_destroy(output); return passed && commit.ok;
}

unsafe bool sh39_benchmark_revision_restore(ref Sh39BenchmarkRevisionOptions options, text directory, text commit) {
    if sh39_library_attributes(directory) != 4294967295 || !sh39_library_mkdir(directory) { return false; }
    DBuffer command = d_buffer_create(65536); DBuffer output = d_buffer_create(2097152);
    sh39_host_quote(command, "git"); sh39_content_gate_named(command, "--work-tree=", directory);
    d_put(command, " restore"); sh39_content_gate_named(command, "--source=", commit); d_put(command, " --worktree -- OpenC-1.0");
    bool passed = sh39_benchmark_revision_git(options, command, output);
    d_buffer_destroy(command); d_buffer_destroy(output); return passed;
}

unsafe bool sh39_benchmark_revision_clock(ref DBuffer iso, ref DBuffer stamp, ref DBuffer host) {
    ptr byte data = memory.alloc(512); if data == null { return false; } scope memory.free(data);
    usize returned = 0; usize[1] arguments = {sh28_address(data)};
    status timed = sh39_host_call("GetSystemTime", reinterpret(ptr byte, &arguments), 1, returned); if !timed.ok { return false; }
    usize[6] fields = {sh39_host_number(data, 0, 2), sh39_host_number(data, 2, 2), sh39_host_number(data, 6, 2), sh39_host_number(data, 8, 2), sh39_host_number(data, 10, 2), sh39_host_number(data, 12, 2)};
    usize index = 0;
    while index < 6 {
        if index != 0 {
            if index < 3 { d_put_byte(iso, 45); } else if index == 3 { d_put_byte(iso, 84); } else { d_put_byte(iso, 58); }
        }
        if index == 3 { d_put_byte(stamp, 84); }
        if index != 0 && fields[index] < 10 { d_put_byte(iso, 48); d_put_byte(stamp, 48); }
        d_put_usize(iso, fields[index]); d_put_usize(stamp, fields[index]); index = index + 1;
    }
    d_put(iso, "+00:00"); d_put_byte(stamp, 90);
    status system = sh39_host_call("GetNativeSystemInfo", reinterpret(ptr byte, &arguments), 1, returned); if !system.ok { return false; }
    usize cpus = sh39_host_number(data, 32, 4); usize architecture = sh39_host_number(data, 0, 2);
    usize library; status opened = sh28_platform_library_open("ntdll.dll", out library); if !opened.ok { return false; } scope sh28_platform_library_close(library);
    usize procedure; status resolved = sh28_platform_symbol(library, "RtlGetVersion", out procedure); if !resolved.ok { return false; }
    sh28_u32(data, 0, 284); if sh28_platform_call(procedure, reinterpret(ptr byte, &arguments), 1) != 0 { return false; }
    d_put(host, "{\"system\":\"Windows\",\"machine\":"); if architecture == 9 { sh39_json_text(host, "AMD64"); } else { sh39_json_text(host, "other"); }
    d_put(host, ",\"release\":\""); d_put_usize(host, sh39_host_number(data, 4, 4)); d_put_byte(host, 46);
    d_put_usize(host, sh39_host_number(data, 8, 4)); d_put_byte(host, 46); d_put_usize(host, sh39_host_number(data, 12, 4));
    d_put(host, "\",\"release_source\":\"RtlGetVersion\",\"logical_cpus\":"); d_put_usize(host, cpus);
    text image = sh39_benchmark_revision_environment("ImageVersion"); d_put(host, ",\"runner_image_version\":");
    if image == "" { d_put(host, "null"); } else { sh39_json_text(host, image); sh28_platform_release_text(image); }
    d_put_byte(host, 125); return cpus != 0 && iso.ok && stamp.ok && host.ok;
}

unsafe bool sh39_benchmark_revision_capture(ref Sh39BenchmarkRevisionOptions options, ref DBuffer command, text directory,
    usize maximum, ref Sh39Capture capture) {
    usize timeout = sh39_benchmark_revision_remaining(options, maximum); capture.sample_interval_ms = 10;
    return timeout != 0 && command.ok && sh39_process_capture_budget(d_buffer_text(command), directory, "", timeout, 536870912, 536870912, capture) &&
        sh39_benchmark_portfolio_capture_valid(capture, 536870912, 536870912);
}

unsafe bool sh39_benchmark_revision_bootstrap(ref Sh39BenchmarkRevisionOptions options, text project_root, text run_root,
    text name, ref DBuffer compiler, ref DBuffer compiler_hash, ref DBuffer record) {
    text bootstrap = sh39_resources_join(run_root, "bootstrap");
    if sh39_library_attributes(bootstrap) == 4294967295 { if !sh39_library_mkdir(bootstrap) { sh28_platform_release_text(bootstrap); return false; } }
    text folder = sh39_resources_join(bootstrap, name); text project = sh39_resources_join(project_root, "compiler/selfhost/openc.project.json");
    bool passed = sh39_library_mkdir(folder); text current = options.seed; DBuffer previous = d_buffer_create(65);
    DBuffer before = d_buffer_create(4194304); passed = passed && sh39_benchmark_revision_inputs(project_root, before) &&
        sh39_benchmark_revision_write(folder, "source-inputs.json", before);
    d_put(record, "{\"project\":"); sh39_json_text(record, project); d_put(record, ",\"samples\":["); usize generation = 1;
    while passed && generation <= 3 {
        DBuffer stage_name = d_buffer_create(32); d_put(stage_name, "stage"); d_put_usize(stage_name, generation);
        text stage = sh39_resources_join(folder, d_buffer_text(stage_name)); usize free_bytes = 0;
        passed = sh39_retention_headroom(folder, free_bytes) && sh39_library_mkdir(stage);
        text output = sh39_resources_join(stage, "openc.exe"); text timing = sh39_resources_join(stage, "timings.json");
        DBuffer command = d_buffer_create(65536); sh39_host_quote(command, current); d_put(command, " build");
        sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", output); sh39_content_gate_named(command, "--timings=", timing);
        Sh39Capture capture = sh39_capture_create(2097152);
        passed = passed && sh39_benchmark_revision_capture(options, command, project_root, 180000, capture);
        DBuffer digest = d_buffer_create(65); usize bytes = 0; bool exists = sh39_executable_identity(output, digest, bytes); passed = passed && exists;
        DBuffer sample = d_buffer_create(16777216); d_put(sample, "{\"stage\":"); d_put_usize(sample, generation);
        d_put(sample, ",\"command\":"); sh39_json_text(sample, d_buffer_text(command)); d_put(sample, ",\"profile\":\"original-paired-revision-bootstrap-512-512\",\"measurement\":");
        sh39_capture_report(sample, capture); d_put(sample, ",\"disk_free_bytes_before\":"); d_put_usize(sample, free_bytes);
        d_put(sample, ",\"output_exists\":"); native_put_bool(sample, exists); d_put(sample, ",\"output_sha256\":"); sh39_json_text(sample, d_buffer_text(digest));
        d_put(sample, ",\"output_bytes\":"); d_put_usize(sample, bytes); sh39_bootstrap_size_json(sample, bytes);
        d_put(sample, ",\"passed\":"); native_put_bool(sample, passed); d_put_byte(sample, 125);
        bool retained = sh39_benchmark_revision_write(stage, "measurement.json", sample); passed = passed && retained;
        if generation != 1 { d_put_byte(record, 44); } d_put(record, d_buffer_text(sample));
        if generation == 3 {
            DBuffer older = sh39_library_read(current, 33554432); DBuffer newer = sh39_library_read(output, 33554432);
            passed = passed && d_buffer_text(previous) == d_buffer_text(digest) && sh39_library_same(older, newer);
            d_buffer_destroy(older); d_buffer_destroy(newer);
        }
        previous.length = 0; d_put(previous, d_buffer_text(digest));
        if current != options.seed { sh28_platform_release_text(current); } current = output;
        sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(digest); d_buffer_destroy(sample); d_buffer_destroy(command); d_buffer_destroy(stage_name);
        sh28_platform_release_text(stage); sh28_platform_release_text(timing); generation = generation + 1;
    }
    DBuffer after = d_buffer_create(4194304); bool unchanged = sh39_benchmark_revision_inputs(project_root, after) && sh39_library_same(before, after);
    passed = passed && unchanged && generation == 4;
    d_put(record, "],\"source_inputs_unchanged\":"); native_put_bool(record, unchanged);
    d_put(record, ",\"stage2_stage3_byte_exact\":"); native_put_bool(record, passed);
    d_put(record, ",\"stage3_sha256\":"); sh39_json_text(record, d_buffer_text(previous)); d_put_byte(record, 125);
    if passed {
        d_put(compiler, current); d_put(compiler_hash, d_buffer_text(previous)); usize discard = 1;
        while discard <= 2 {
            DBuffer path_name = d_buffer_create(64); d_put(path_name, "stage"); d_put_usize(path_name, discard); d_put(path_name, "/openc.exe");
            text payload = sh39_resources_join(folder, d_buffer_text(path_name)); passed = sh39_library_remove(payload) && passed;
            sh28_platform_release_text(payload); d_buffer_destroy(path_name); discard = discard + 1;
        }
    }
    if current != options.seed { sh28_platform_release_text(current); }
    d_buffer_destroy(previous); d_buffer_destroy(before); d_buffer_destroy(after); sh28_platform_release_text(bootstrap); sh28_platform_release_text(folder); sh28_platform_release_text(project);
    return passed && compiler.ok && record.ok;
}
