import system.file;
import system.memory;
import system.text;

unsafe text sh39_benchmark_portfolio_generation(text folder, usize generation, text suffix) {
    DBuffer name = d_buffer_create(64); d_put_byte(name, 99); d_put_usize(name, generation); d_put(name, suffix);
    text result = sh39_resources_join(folder, d_buffer_text(name)); d_buffer_destroy(name); return result;
}

unsafe bool sh39_benchmark_portfolio_bootstrap(text root, text folder, text seed, usize design, ref DBuffer record) {
    DBuffer previous = d_buffer_create(65); DBuffer seed_hash = d_buffer_create(65);
    text project = sh39_resources_join(folder, "openc.project.json");
    DBuffer project_hash = d_buffer_create(65);
    bool passed = cli_workflow_sha256(seed, seed_hash) && cli_workflow_sha256(project, project_hash); text current = seed;
    d_put(record, "{\"seed_sha256\":"); sh39_json_text(record, d_buffer_text(seed_hash));
    d_put(record, ",\"project_sha256\":"); sh39_json_text(record, d_buffer_text(project_hash)); d_put(record, ",\"generations\":[");
    usize generation = 1;
    text working = sh39_resources_join(root, "OpenC-1.0");
    while passed && generation <= 3 {
        text binary = sh39_benchmark_portfolio_generation(folder, generation, ".exe");
        text timings = sh39_benchmark_portfolio_generation(folder, generation, "-timings.json");
        text measurement = sh39_benchmark_portfolio_generation(folder, generation, ".json");
        bool transition = design == 0 && generation == 1;
        DBuffer command = d_buffer_create(65536); sh39_host_quote(command, current); d_put(command, " build");
        sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", binary);
        sh39_content_gate_named(command, "--timings=", timings); if !transition { d_put(command, " --no-cache"); }
        Sh39Capture capture = sh39_capture_create(2097152); capture.sample_interval_ms = 10;
        usize private_limit = 268435456; usize working_limit = 67108864;
        if transition { private_limit = 536870912; working_limit = 268435456; }
        passed = command.ok && sh39_process_capture_budget(d_buffer_text(command), working, "", 180000,
            private_limit, working_limit, capture) && sh39_benchmark_portfolio_capture_valid(capture, private_limit, working_limit);
        DBuffer digest = d_buffer_create(65); usize bytes = 0;
        passed = passed && sh39_executable_identity(binary, digest, bytes);
        DBuffer observation = d_buffer_create(16777216);
        d_put(observation, "{\"command\":"); sh39_json_text(observation, d_buffer_text(command));
        d_put(observation, ",\"profile\":");
        if transition { sh39_json_text(observation, "original-baseline-transition-512-256"); }
        else { sh39_json_text(observation, "original-ordinary-256-64"); }
        d_put(observation, ",\"measurement\":"); sh39_capture_report(observation, capture);
        d_put(observation, ",\"sha256\":"); sh39_json_text(observation, d_buffer_text(digest));
        d_put(observation, ",\"size_bytes\":"); d_put_usize(observation, bytes); sh39_bootstrap_size_json(observation, bytes);
        d_put(observation, ",\"passed\":"); native_put_bool(observation, passed); d_put(observation, "}\n");
        passed = sh39_write_new(measurement, d_buffer_text(observation)) && observation.ok && passed;
        if generation != 1 { d_put_byte(record, 44); }
        sh39_json_text(record, d_buffer_text(digest));
        if generation == 3 {
            passed = passed && d_buffer_text(digest) == d_buffer_text(previous) &&
                (design != 0 || d_buffer_text(digest) == sh39_benchmark_portfolio_baseline_hash());
        }
        previous.length = 0; d_put(previous, d_buffer_text(digest));
        if current != seed { sh28_platform_release_text(current); } current = binary;
        sh28_platform_release_text(timings); sh28_platform_release_text(measurement);
        sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(digest); d_buffer_destroy(command);
        d_buffer_destroy(observation); generation = generation + 1;
    }
    Sh39ContentSet members = sh39_content_gate_set(); DBuffer actual = d_buffer_create(4194304); DBuffer expected = d_buffer_create(4194304);
    text catalog_path = sh39_resources_join(folder, "source-hashes.json");
    bool unchanged = sh39_benchmark_portfolio_walk(folder, "source", 0, members) &&
        sh39_benchmark_portfolio_catalog(folder, members, actual) && sh39_content_gate_read(catalog_path, 4194304, expected) &&
        sh39_library_same(actual, expected) && sh39_hash_matches(project, d_buffer_text(project_hash)) &&
        sh39_hash_matches(seed, d_buffer_text(seed_hash));
    passed = passed && unchanged;
    d_put(record, "],\"source_snapshot_unchanged\":"); native_put_bool(record, unchanged);
    d_put(record, ",\"sha256\":"); sh39_json_text(record, d_buffer_text(previous));
    d_put(record, ",\"fixed_point\":"); native_put_bool(record, passed && generation == 4); d_put_byte(record, 125);
    if passed {
        usize discard = 1;
        while discard <= 2 {
            text binary = sh39_benchmark_portfolio_generation(folder, discard, ".exe");
            passed = sh39_library_remove(binary) && passed; sh28_platform_release_text(binary); discard = discard + 1;
        }
    }
    if current != seed { sh28_platform_release_text(current); }
    sh28_platform_release_text(project); sh28_platform_release_text(working);
    d_buffer_destroy(previous); d_buffer_destroy(seed_hash); d_buffer_destroy(project_hash); d_buffer_destroy(actual); d_buffer_destroy(expected);
    sh39_content_gate_set_destroy(reinterpret(ptr byte, &members)); sh28_platform_release_text(catalog_path); return passed && record.ok;
}
