import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe text sh39_benchmark_revision_run_directory(text output, text stamp) {
    text name = sh39_audit_basename(output); usize length = text.byte_length(name); usize stem = length; usize index = 1;
    while index < length { if byte_at_or_zero(name, index) == 46 { stem = index; } index = index + 1; }
    DBuffer filename = d_buffer_create(length + 64); d_put(filename, project_slice(name, 0, stem)); d_put(filename, "-runs-"); d_put(filename, stamp);
    text result = sh39_resources_join(path.directory(output), d_buffer_text(filename)); d_buffer_destroy(filename); return result;
}

unsafe bool sh39_benchmark_revision_run(ref Sh39BenchmarkRevisionOptions options) {
    bool fresh = sh39_library_attributes(options.output) == 4294967295; if !fresh { return false; }
    DBuffer pins = d_buffer_create(8192); DBuffer selected = d_buffer_create(4096);
    DBuffer baseline_commit = d_buffer_create(64); DBuffer candidate_commit = d_buffer_create(64);
    DBuffer seed_hash = d_buffer_create(65); usize seed_bytes = 0;
    DBuffer iso = d_buffer_create(64); DBuffer stamp = d_buffer_create(64); DBuffer host = d_buffer_create(4096);
    bool ready = sh39_benchmark_revision_pins(options.root, pins) && sh39_benchmark_revision_corpus(options.root, options.workload, selected) &&
        sh39_benchmark_revision_resolve(options, options.baseline, baseline_commit) && sh39_benchmark_revision_resolve(options, "HEAD", candidate_commit) &&
        d_buffer_text(baseline_commit) != d_buffer_text(candidate_commit) && sh39_executable_identity(options.seed, seed_hash, seed_bytes) &&
        sh39_benchmark_revision_clock(iso, stamp, host);
    text run_root = sh39_benchmark_revision_run_directory(options.output, d_buffer_text(stamp));
    text project_root = sh39_resources_join(options.root, "OpenC-1.0"); text checkout = sh39_resources_join(run_root, "checkout");
    text baseline_root = sh39_resources_join(checkout, "OpenC-1.0");
    usize free_bytes = 0; ready = ready && sh39_retention_headroom(path.directory(options.output), free_bytes) && sh39_library_mkdir(run_root);
    DBuffer dirty = d_buffer_create(2097152); DBuffer git = d_buffer_create(65536);
    sh39_host_quote(git, "git"); d_put(git, " status --porcelain --untracked-files=normal -- OpenC-1.0/compiler/selfhost OpenC-1.0/runtime OpenC-1.0/standard_library");
    ready = ready && sh39_benchmark_revision_git(options, git, dirty);
    DBuffer inputs = d_buffer_create(4194304); ready = ready && sh39_benchmark_revision_inputs(project_root, inputs) &&
        sh39_benchmark_revision_write(run_root, "candidate-inputs.json", inputs) && sh39_benchmark_revision_write(run_root, "authority-pins.json", pins);
    bool baseline_attempted = ready;
    ready = ready && sh39_benchmark_revision_restore(options, checkout, d_buffer_text(baseline_commit));
    DBuffer baseline = d_buffer_create(24000); DBuffer candidate = d_buffer_create(24000);
    DBuffer baseline_hash = d_buffer_create(65); DBuffer candidate_hash = d_buffer_create(65);
    DBuffer baseline_bootstrap = d_buffer_create(33554432); DBuffer candidate_bootstrap = d_buffer_create(33554432);
    bool baseline_fixed = ready && sh39_benchmark_revision_bootstrap(options, baseline_root, run_root, "baseline", baseline, baseline_hash, baseline_bootstrap);
    bool candidate_fixed = baseline_fixed && sh39_benchmark_revision_bootstrap(options, project_root, run_root, "candidate", candidate, candidate_hash, candidate_bootstrap);
    ready = ready && baseline_fixed && candidate_fixed;
    DBuffer project = d_buffer_create(24000); DBuffer tree = d_buffer_create(8192);
    bool control = options.workload == "control_flow"; ready = ready && sh39_benchmark_revision_fixture(run_root, control, project, tree);
    DBuffer project_hash = d_buffer_create(65); ready = ready && cli_workflow_sha256(d_buffer_text(project), project_hash);
    DBuffer baseline_samples = d_buffer_create(16777216); DBuffer candidate_samples = d_buffer_create(16777216);
    DBuffer image_hash = d_buffer_create(65); bool same = true; bool all_passed = ready; usize pair = 0;
    ptr byte metrics = memory.alloc(62 * 32); if metrics == null { ready = false; all_passed = false; }
    usize offset = 0; while metrics != null && offset < 1984 { write_usize(metrics, offset, 0); offset = offset + 8; }
    while ready && pair < options.pairs && sh39_benchmark_revision_remaining(options, 0) != 0 {
        usize position = 0;
        while position < 2 {
            bool candidate_side = sh39_benchmark_revision_candidate_first(pair); if position == 1 { candidate_side = !candidate_side; }
            text compiler = d_buffer_text(baseline); text name = "baseline"; usize side = 0;
            if candidate_side { compiler = d_buffer_text(candidate); name = "candidate"; side = 1; }
            DBuffer relative = d_buffer_create(128); d_put(relative, "pairs/pair-");
            relative.ok = sh39_benchmark_revision_integer(relative.data, relative.capacity, relative.length, pair + 1, 2) && relative.ok;
            d_put_byte(relative, 47); d_put(relative, name); text directory = sh39_resources_join(run_root, d_buffer_text(relative));
            DBuffer digest = d_buffer_create(65); DBuffer sample_record = d_buffer_create(16777216);
            Sh39BenchmarkRevisionSample sample = sh39_benchmark_revision_sample(options, compiler, d_buffer_text(project), directory, digest, sample_record);
            if candidate_side { if pair != 0 { d_put_byte(candidate_samples, 44); } d_put(candidate_samples, d_buffer_text(sample_record)); }
            else { if pair != 0 { d_put_byte(baseline_samples, 44); } d_put(baseline_samples, d_buffer_text(sample_record)); }
            if image_hash.length == 0 { d_put(image_hash, d_buffer_text(digest)); }
            same = same && digest.length == 64 && d_buffer_text(image_hash) == d_buffer_text(digest);
            all_passed = sample.passed && sample_record.ok && all_passed;
            usize slot = (side * 31 + pair) * 32; *reinterpret(ptr f64, metrics + slot) = sample.seconds;
            write_usize(metrics, slot + 8, sample.private_bytes); write_usize(metrics, slot + 16, sample.job_bytes); write_usize(metrics, slot + 24, sample.working_bytes);
            sh28_platform_release_text(directory); d_buffer_destroy(relative); d_buffer_destroy(digest); d_buffer_destroy(sample_record); position = position + 1;
        }
        ready = baseline_samples.ok && candidate_samples.ok; pair = pair + 1;
    }
    bool removed = true; if baseline_attempted { removed = sh39_benchmark_portfolio_remove_tree(run_root, "checkout", 0); }
    DBuffer after = d_buffer_create(4194304); DBuffer final_pins = d_buffer_create(8192); DBuffer final_commit = d_buffer_create(64);
    DBuffer fixture_after = d_buffer_create(8192); bool stable = ready && sh39_benchmark_revision_inputs(project_root, after) && sh39_library_same(inputs, after) &&
        sh39_benchmark_revision_pins(options.root, final_pins) && sh39_hash_matches(options.seed, d_buffer_text(seed_hash)) &&
        sh39_hash_matches(d_buffer_text(baseline), d_buffer_text(baseline_hash)) && sh39_hash_matches(d_buffer_text(candidate), d_buffer_text(candidate_hash)) &&
        sh39_benchmark_revision_resolve(options, "HEAD", final_commit) && sh39_library_same(candidate_commit, final_commit) &&
        sh39_hash_matches(d_buffer_text(project), d_buffer_text(project_hash)) &&
        sh39_benchmark_revision_tree(path.directory(d_buffer_text(project)), control, fixture_after) && sh39_library_same(tree, fixture_after);
    DBuffer comparison = d_buffer_create(16384); bool gain = false;
    bool compared = metrics != null && sh39_benchmark_revision_comparison(options, metrics, pair, same, d_buffer_text(image_hash), comparison, gain);
    bool complete = all_passed && ready && pair == options.pairs && removed && stable && compared;
    bool passed = sh39_benchmark_revision_accept(complete, same, options.allow_difference, gain, options.require_gain);
    DBuffer report = d_buffer_create(67108864);
    d_put(report, "{\"schema\":\"openc.sh27.paired_revision.v1\",\"implementation_language\":\"OpenC\",\"status\":"); sh39_put_status(report, passed);
    d_put(report, ",\"measured_at_utc\":"); sh39_json_text(report, d_buffer_text(iso)); d_put(report, ",\"host\":");
    if host.length != 0 { d_put(report, d_buffer_text(host)); } else { d_put(report, "{}"); }
    d_put(report, ",\"baseline_commit\":"); sh39_json_text(report, d_buffer_text(baseline_commit)); d_put(report, ",\"candidate_commit\":"); sh39_json_text(report, d_buffer_text(candidate_commit));
    d_put(report, ",\"candidate_checkout_dirty\":"); native_put_bool(report, dirty.length != 0); d_put(report, ",\"candidate_checkout_status\":"); sh39_json_text(report, d_buffer_text(dirty));
    d_put(report, ",\"seed\":{\"path\":"); sh39_json_text(report, options.seed); d_put(report, ",\"sha256\":"); sh39_json_text(report, d_buffer_text(seed_hash)); d_put(report, ",\"bytes\":"); d_put_usize(report, seed_bytes); sh39_bootstrap_size_json(report, seed_bytes); d_put_byte(report, 125);
    d_put(report, ",\"corpus\":{\"path\":"); text corpus = sh39_resources_join(options.root, sh39_benchmark_revision_authority(4)); sh39_json_text(report, corpus); sh28_platform_release_text(corpus);
    d_put(report, ",\"sha256\":"); sh39_json_text(report, sh39_benchmark_revision_authority_hash(4)); d_put(report, "},\"workload\":");
    if selected.length != 0 { d_put(report, d_buffer_text(selected)); } else { d_put(report, "null"); }
    d_put(report, ",\"source_tree\":"); if tree.length != 0 { d_put(report, d_buffer_text(tree)); } else { d_put(report, "null"); }
    d_put(report, ",\"cache_policy\":\"OS cache not flushed; order alternates every pair\",\"baseline_bootstrap\":");
    if baseline_bootstrap.length != 0 { d_put(report, d_buffer_text(baseline_bootstrap)); } else { d_put(report, "null"); }
    d_put(report, ",\"candidate_bootstrap\":"); if candidate_bootstrap.length != 0 { d_put(report, d_buffer_text(candidate_bootstrap)); } else { d_put(report, "null"); }
    d_put(report, ",\"checks\":{\"all_compiles_executions_and_memory_guards_passed\":"); native_put_bool(report, complete);
    d_put(report, ",\"all_program_outputs_byte_exact\":"); native_put_bool(report, same && pair != 0);
    d_put(report, ",\"generated_binaries_byte_exact\":"); native_put_bool(report, same && pair != 0);
    d_put(report, ",\"generated_binary_identity_required\":"); native_put_bool(report, !options.allow_difference);
    d_put(report, ",\"all_programs_executed_correctly\":"); native_put_bool(report, complete);
    d_put(report, ",\"paired_speed_gain_required\":"); native_put_bool(report, options.require_gain); d_put(report, ",\"paired_speed_gain_observed\":"); native_put_bool(report, gain);
    d_put(report, ",\"baseline_fixed_point\":"); native_put_bool(report, baseline_fixed); d_put(report, ",\"candidate_fixed_point\":"); native_put_bool(report, candidate_fixed); d_put_byte(report, 125);
    d_put(report, ",\"comparison\":"); if comparison.length != 0 { d_put(report, d_buffer_text(comparison)); } else { d_put(report, "{}"); }
    d_put(report, ",\"samples\":{\"baseline\":["); d_put(report, d_buffer_text(baseline_samples)); d_put(report, "],\"candidate\":["); d_put(report, d_buffer_text(candidate_samples)); d_put(report, "]},\"run_root\":"); sh39_json_text(report, run_root);
    d_put(report, ",\"inputs_unchanged\":"); native_put_bool(report, stable); d_put(report, ",\"owned_baseline_removed\":"); native_put_bool(report, removed);
    d_put(report, ",\"authority_pins\":"); d_put(report, d_buffer_text(pins));
    DBuffer input_hash = d_buffer_create(65); winmd_sha256_hex(inputs.data, inputs.length, input_hash);
    d_put(report, ",\"candidate_input_catalog_sha256\":"); sh39_json_text(report, d_buffer_text(input_hash)); d_buffer_destroy(input_hash);
    d_put(report, ",\"legacy_output_identity_alias\":\"all_program_outputs_byte_exact means image hashes, not stdout identity\",\"profiles\":{\"ordinary_compiler_default\":{\"private_bytes\":268435456,\"working_set_bytes\":67108864},\"original_revision_benchmark\":{\"private_bytes\":536870912,\"working_set_bytes\":536870912,\"sample_interval_ms\":10,\"capture_bytes_per_stream\":2097152,\"bootstrap_timeout_ms\":180000,\"compile_timeout_ms\":null,\"program_timeout_ms\":30000},\"workflow_deadline_ms\":1200000},\"remote_dispatch_performed\":false,\"production_promotion_authorized\":false,\"qualification_claim\":false}\n");
    if !report.ok || !baseline_samples.ok || !candidate_samples.ok || !baseline_bootstrap.ok || !candidate_bootstrap.ok {
        report.length = 0; report.ok = true; d_put(report, "{\"schema\":\"openc.sh27.paired_revision.v1\",\"status\":\"FAIL\",\"error\":\"bounded native report capacity exceeded; retained per-stage/per-sample evidence is incomplete\",\"qualification_claim\":false}\n"); passed = false;
    }
    bool retained = report.ok && sh39_write_new(options.output, d_buffer_text(report));
    memory.free(metrics); d_buffer_destroy(pins); d_buffer_destroy(selected); d_buffer_destroy(baseline_commit); d_buffer_destroy(candidate_commit); d_buffer_destroy(seed_hash);
    d_buffer_destroy(iso); d_buffer_destroy(stamp); d_buffer_destroy(host); d_buffer_destroy(dirty); d_buffer_destroy(git); d_buffer_destroy(inputs); d_buffer_destroy(baseline); d_buffer_destroy(candidate);
    d_buffer_destroy(baseline_bootstrap); d_buffer_destroy(candidate_bootstrap); d_buffer_destroy(project); d_buffer_destroy(tree); d_buffer_destroy(project_hash); d_buffer_destroy(baseline_samples); d_buffer_destroy(candidate_samples); d_buffer_destroy(image_hash);
    d_buffer_destroy(after); d_buffer_destroy(final_pins); d_buffer_destroy(final_commit); d_buffer_destroy(fixture_after); d_buffer_destroy(comparison); d_buffer_destroy(report);
    d_buffer_destroy(baseline_hash); d_buffer_destroy(candidate_hash);
    sh28_platform_release_text(run_root); sh28_platform_release_text(project_root); sh28_platform_release_text(checkout); sh28_platform_release_text(baseline_root); return passed && retained;
}

unsafe i32 sh39_benchmark_revision_command() {
    Sh39BenchmarkRevisionOptions options = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = 11, allow_difference = false, require_gain = false, started = process.monotonic_milliseconds()};
    if !sh39_benchmark_revision_options(options) { io.error("usage: openc tool benchmark-revision --root=REPOSITORY --seed=EXE --baseline-ref=REF --output=FRESH-REPORT.json [--pairs=3..31] [--workload=large_functions|control_flow] [--allow-binary-difference] [--require-gain]\n"); return 64; }
    cli_release_ensure_directory(path.directory(options.output));
    if sh39_benchmark_revision_run(options) { io.println("benchmark-revision: PASS (component evidence only)"); return 0; }
    io.error("benchmark-revision: FAIL (no qualification or publication claim)\n"); return 1;
}

unsafe i32 sh39_benchmark_revision_contract_command() {
    if process.argument_count() != 2 { return 64; }
    if !sh39_benchmark_revision_model_contract() || !sh39_benchmark_revision_request_contracts() { return 1; }
    usize count = 0;
    if !sh39_benchmark_revision_parse_count("11", count) || count != 11 || sh39_benchmark_revision_parse_count("2", count) ||
        sh39_benchmark_revision_parse_count("32", count) || sh39_benchmark_revision_parse_count("-1", count) ||
        sh39_benchmark_revision_parse_count("99999999999999999999", count) { return 2; }
    usize index = 0; while index < 5 { if !sh39_digest_valid(sh39_benchmark_revision_authority_hash(index)) { return 3; } index = index + 1; }
    io.println("benchmark-revision-contract-ok"); return 0;
}

unsafe i32 sh39_benchmark_revision_ci_command() {
    if process.argument_count() != 3 { return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 65536); ptr byte request_owner = reinterpret(ptr byte, &request); scope d_buffer_destroy_owner(request_owner);
    Sh39BenchmarkRevisionOptions options = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = 11, allow_difference = false, require_gain = false, started = process.monotonic_milliseconds()};
    if !request.ok || !sh39_benchmark_revision_request(d_buffer_text(request), options) { io.error("invalid paired-revision CI request; required gain and original benchmark bounds cannot be disabled\n"); return 64; }
    cli_release_ensure_directory(path.directory(options.output));
    if sh39_benchmark_revision_run(options) { io.println("benchmark-revision: PASS (component evidence only)"); return 0; }
    io.error("benchmark-revision: FAIL (no qualification or publication claim)\n"); return 1;
}
