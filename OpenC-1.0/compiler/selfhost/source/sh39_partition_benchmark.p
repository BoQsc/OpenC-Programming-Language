import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39PartitionOptions { text baseline; text candidate; text project; text output; usize pairs; usize partitions; }

bool sh39_partition_number(text value, ref usize result) {
    result = 0; usize index = 0;
    if value == "" { return false; }
    while index < text.byte_length(value) {
        u8 digit = byte_at_or_zero(value, index);
        if !is_digit(digit) || result > 32 { return false; }
        result = result * 10 + cast(usize, digit - 48); index = index + 1;
    }
    return result <= 32;
}

unsafe bool sh39_partition_options(ref Sh39PartitionOptions options) {
    usize index = 2; usize seen = 0;
    while index < process.argument_count() {
        text argument = process.argument(index); usize flag = 0;
        if cli_has_prefix(argument, "--baseline=") { flag = 1; options.baseline = cli_remove_prefix(argument, "--baseline="); }
        else if cli_has_prefix(argument, "--candidate=") { flag = 2; options.candidate = cli_remove_prefix(argument, "--candidate="); }
        else if cli_has_prefix(argument, "--project=") { flag = 4; options.project = cli_remove_prefix(argument, "--project="); }
        else if cli_has_prefix(argument, "--output=") { flag = 8; options.output = cli_remove_prefix(argument, "--output="); }
        else if cli_has_prefix(argument, "--pairs=") {
            flag = 16; if !sh39_partition_number(cli_remove_prefix(argument, "--pairs="), options.pairs) { return false; }
        } else if cli_has_prefix(argument, "--partitions=") {
            flag = 32; if !sh39_partition_number(cli_remove_prefix(argument, "--partitions="), options.partitions) { return false; }
        } else { return false; }
        if (seen & flag) != 0 { return false; } seen = seen | flag; index = index + 1;
    }
    if (seen & 15) != 15 || options.pairs < 1 || options.pairs > 31 || options.partitions < 2 || options.partitions > 32 { return false; }
    options.baseline = sh39_workflow_absolute(options.baseline); options.candidate = sh39_workflow_absolute(options.candidate);
    options.project = sh39_workflow_absolute(options.project); options.output = sh39_workflow_absolute(options.output);
    return options.baseline != "" && options.candidate != "" && options.project != "" && options.output != "";
}

unsafe text sh39_partition_directory(text output, usize pair, bool candidate) {
    DBuffer name = d_buffer_create(64); d_put(name, "pair-"); d_put_usize(name, pair + 1);
    if candidate { d_put(name, "-candidate"); } else { d_put(name, "-baseline"); }
    text result = sh39_resources_join(output, d_buffer_text(name)); d_buffer_destroy(name); return result;
}

unsafe bool sh39_partition_benchmark(ref Sh39PartitionOptions options) {
    DBuffer before = d_buffer_create(65); DBuffer baseline_hash = d_buffer_create(65); DBuffer candidate_hash = d_buffer_create(65);
    usize sources = 0;
    bool passed = sh39_library_attributes(options.output) == 4294967295 &&
        sh39_partition_inputs(options.project, before, sources) && sources >= options.partitions &&
        cli_workflow_sha256(options.baseline, baseline_hash) && cli_workflow_sha256(options.candidate, candidate_hash);
    if !passed || !sh39_library_mkdir(options.output) {
        io.error("partition-pairs: inputs must be readable, source count must cover all partitions, and the output directory must be new with an existing parent\n");
        d_buffer_destroy(before); d_buffer_destroy(baseline_hash); d_buffer_destroy(candidate_hash); return false;
    }
    DBuffer report = d_buffer_create(16777216);
    d_put(report, "{\"schema\":\"openc.sh39.source_partition_identity_pairs.v1\",\"implementation_language\":\"OpenC\",\"project\":");
    sh39_json_text(report, options.project); d_put(report, ",\"project_input_sha256\":"); sh39_json_text(report, d_buffer_text(before));
    d_put(report, ",\"source_files\":"); d_put_usize(report, sources); d_put(report, ",\"pairs\":"); d_put_usize(report, options.pairs);
    d_put(report, ",\"partitions\":"); d_put_usize(report, options.partitions);
    d_put(report, ",\"compiler_sha256\":{\"baseline\":"); sh39_json_text(report, d_buffer_text(baseline_hash));
    d_put(report, ",\"candidate\":"); sh39_json_text(report, d_buffer_text(candidate_hash)); d_put(report, "},\"samples\":[");
    ptr byte baseline_samples = memory.alloc(31 * 8); ptr byte candidate_samples = memory.alloc(31 * 8);
    scope memory.free(baseline_samples); scope memory.free(candidate_samples);
    passed = passed && baseline_samples != null && candidate_samples != null;
    usize pair = 0; usize wins = 0; usize frequency = 0;
    while passed && pair < options.pairs {
        DBuffer baseline = d_buffer_create(16384); DBuffer candidate = d_buffer_create(16384);
        text baseline_directory = sh39_partition_directory(options.output, pair, false);
        text candidate_directory = sh39_partition_directory(options.output, pair, true);
        if pair != 0 { d_put_byte(report, 44); }
        d_put(report, "{\"pair\":"); d_put_usize(report, pair + 1); d_put(report, ",\"candidate_first\":"); native_put_bool(report, pair % 2 == 1);
        d_put(report, ",\"runs\":{"); usize side = 0;
        usize baseline_ticks = 0; usize candidate_ticks = 0;
        while passed && side < 2 {
            bool candidate_side = (pair + side) % 2 == 1;
            if side != 0 { d_put_byte(report, 44); }
            text compiler = options.baseline; text directory = baseline_directory;
            if candidate_side { compiler = options.candidate; directory = candidate_directory; d_put(report, "\"candidate\":"); }
            else { d_put(report, "\"baseline\":"); }
            usize ticks = 0; usize observed_frequency = 0;
            if candidate_side { passed = sh39_partition_run(compiler, options.project, directory, options.partitions, ticks, observed_frequency, candidate, report); candidate_ticks = ticks; }
            else { passed = sh39_partition_run(compiler, options.project, directory, options.partitions, ticks, observed_frequency, baseline, report); baseline_ticks = ticks; }
            if frequency == 0 { frequency = observed_frequency; }
            passed = passed && observed_frequency == frequency; side = side + 1;
        }
        d_put(report, "},\"output_byte_exact\":"); bool identical = passed && sh39_library_same(baseline, candidate); native_put_bool(report, identical);
        bool removed = sh39_partition_discard_outputs(baseline_directory, options.partitions);
        removed = sh39_partition_discard_outputs(candidate_directory, options.partitions) && removed;
        d_put(report, ",\"owned_payloads_removed\":"); native_put_bool(report, removed); d_put(report, "}");
        passed = passed && identical && removed;
        write_usize(baseline_samples, pair * 8, baseline_ticks); write_usize(candidate_samples, pair * 8, candidate_ticks);
        if candidate_ticks < baseline_ticks { wins = wins + 1; }
        d_buffer_destroy(baseline); d_buffer_destroy(candidate); pair = pair + 1;
    }
    DBuffer after = d_buffer_create(65); usize after_sources = 0;
    bool unchanged = sh39_partition_inputs(options.project, after, after_sources) && sources == after_sources &&
        sh39_library_same(before, after) && sh39_hash_matches(options.baseline, d_buffer_text(baseline_hash)) &&
        sh39_hash_matches(options.candidate, d_buffer_text(candidate_hash));
    usize baseline_median = sh39_partition_median_twice(baseline_samples, pair);
    usize candidate_median = sh39_partition_median_twice(candidate_samples, pair);
    passed = passed && unchanged && pair == options.pairs && sh39_partition_improved(baseline_median, candidate_median, wins, options.pairs);
    d_put(report, "],\"summary\":{\"ticks_per_second\":"); d_put_usize(report, frequency);
    d_put(report, ",\"baseline_median_ticks_times_two\":"); d_put_usize(report, baseline_median);
    d_put(report, ",\"candidate_median_ticks_times_two\":"); d_put_usize(report, candidate_median);
    d_put(report, ",\"wins\":"); d_put_usize(report, wins); d_put(report, ",\"completed_pairs\":"); d_put_usize(report, pair);
    d_put(report, "},\"source_and_compilers_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"status\":"); if passed { sh39_json_text(report, "PASS"); } else { sh39_json_text(report, "FAIL"); }
    d_put(report, "}\n");
    status written = file.write_text(sh39_resources_join(options.output, "report.json"), d_buffer_text(report));
    bool published = written.ok && report.ok;
    d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(baseline_hash); d_buffer_destroy(candidate_hash); d_buffer_destroy(report);
    return passed && published;
}

unsafe i32 sh39_partition_benchmark_command() {
    Sh39PartitionOptions options = Sh39PartitionOptions{baseline = "", candidate = "", project = "", output = "", pairs = 11, partitions = 32};
    if !sh39_partition_options(options) {
        io.error("usage: openc tool partition-pairs --baseline=EXE --candidate=EXE --project=PROJECT --output=FRESH-DIRECTORY [--pairs=1..31] [--partitions=2..32]\n"); return 64;
    }
    if sh39_partition_benchmark(options) { return 0; }
    io.error("partition-pairs: comparison failed; inspect report.json in the selected output directory for guards, byte identity and timing requirements\n"); return 1;
}

unsafe i32 sh39_partition_contract_command() {
    if process.argument_count() != 2 { return 64; }
    usize[4] samples = {9, 1, 7, 3};
    ptr byte values = reinterpret(ptr byte, &samples);
    if sh39_partition_median_twice(values, 4) != 10 { return 1; }
    if sh39_partition_median_twice(values, 3) != 6 { return 2; }
    if sh39_partition_median_twice(values, 0) != 0 { return 3; }
    if !sh39_partition_improved(100, 80, 11, 11) || sh39_partition_improved(100, 81, 11, 11) ||
        sh39_partition_improved(101, 81, 11, 11) || !sh39_partition_improved(101, 80, 11, 11) ||
        sh39_partition_improved(100, 1, 10, 11) || sh39_partition_improved(0, 0, 0, 0) { return 4; }
    usize number = 0;
    if !sh39_partition_number("31", number) || number != 31 || sh39_partition_number("33", number) ||
        sh39_partition_number("-1", number) || sh39_partition_number("", number) ||
        sh39_partition_number("999999999999999999999999", number) { return 5; }
    io.println("partition-pairs-contract-ok"); return 0;
}


unsafe bool sh39_partition_ci_request(text source, ref Sh39BenchmarkRevisionOptions options) {
    if text.byte_length(source) > 65536 || !sh39_release_object(source, "\nschema\nroot\nseed\nbaseline_ref\npairs\noutput\n", 6) ||
        sh39_library_field(source, "schema") != "openc.sh39.partition_identity_ci_request.v1" { return false; }
    options.root = sh39_library_field(source, "root"); options.seed = sh39_library_field(source, "seed");
    options.baseline = sh39_library_field(source, "baseline_ref"); options.output = sh39_library_field(source, "output");
    options.workload = "large_functions"; options.allow_difference = false; options.require_gain = true;
    if !sh39_capture_text_valid(options.root) || !sh39_capture_text_valid(options.seed) || !sh39_capture_text_valid(options.baseline) ||
        !sh39_capture_text_valid(options.output) || !sh39_benchmark_revision_parse_count(sh39_library_field(source, "pairs"), options.pairs) { return false; }
    return sh39_benchmark_revision_validate_options(options) && options.output != options.root && options.seed != options.output;
}

unsafe bool sh39_partition_ci_contracts() {
    text source = "{\"schema\":\"openc.sh39.partition_identity_ci_request.v1\",\"root\":\".\",\"seed\":\"seed.exe\",\"baseline_ref\":\"HEAD~1\",\"pairs\":\"11\",\"output\":\"artifacts/identity\"}";
    Sh39BenchmarkRevisionOptions options = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = 11, allow_difference = false, require_gain = true, started = 0};
    if !sh39_partition_ci_request(source, options) || options.pairs != 11 { return false; }
    text[10] patterns = {"\"pairs\":\"11\"", "\"pairs\":\"11\"", "\"pairs\":\"11\"", "\"pairs\":\"11\"", "\"pairs\":\"11\"", "\"pairs\":\"11\"", "\"root\":\".\"", "\"seed\":\"seed.exe\"", "\"baseline_ref\":\"HEAD~1\"", "openc.sh39.partition_identity_ci_request.v1"};
    text[10] replacements = {"\"pairs\":\"2\"", "\"pairs\":\"32\"", "\"pairs\":11", "\"pairs\":\"11\",\"pairs\":\"11\"", "\"pairs\":\"11\",\"budget\":1", "\"pairs\":\"11\",\"partitions\":2", "\"root\":false", "\"seed\":\"\"", "\"baseline_ref\":\"\\u0000\"", "legacy.schema"};
    usize index = 0;
    while index < 10 {
        DBuffer changed = d_buffer_create(4096); sh39_library_replace(changed, source, patterns[index], replacements[index]);
        Sh39BenchmarkRevisionOptions negative = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = 11, allow_difference = false, require_gain = true, started = 0};
        bool rejected = changed.ok && !sh39_partition_ci_request(d_buffer_text(changed), negative); d_buffer_destroy(changed);
        if !rejected { return false; } index = index + 1;
    }
    return true;
}

unsafe bool sh39_partition_ci_pins(text root, ref DBuffer evidence) {
    text[3] names = {"OpenC-1.0/compiler/selfhost/benchmark_source_partition_identity_ci.py", "OpenC-1.0/compiler/selfhost/benchmark_source_partition_identity.py", "OpenC-1.0/compiler/selfhost/benchmark_sh27_paired_revision.py"};
    text[3] expected = {"af9f404924eb94342e7c60cae61b78944bdea6dd79f3c06a5a7cbca7829dbc83", "ac9390736d8e0b4d951f646e3fa2cbdbe9bb0e82a862e1910166a2b120d2532f", "6faff0bc68101ef719bdcf60ca5edad7eb8b8eb4ab047c401da411b0b7e09d97"};
    usize index = 0; bool valid = true; d_put_byte(evidence, 91);
    while index < 3 {
        text filename = sh39_resources_join(root, names[index]); DBuffer actual = d_buffer_create(65);
        bool matched = cli_workflow_sha256(filename, actual) && d_buffer_text(actual) == expected[index]; valid = matched && valid;
        if index != 0 { d_put_byte(evidence, 44); } d_put(evidence, "{\"path\":"); sh39_json_text(evidence, names[index]);
        d_put(evidence, ",\"expected_sha256\":"); sh39_json_text(evidence, expected[index]); d_put(evidence, ",\"actual_sha256\":"); sh39_json_text(evidence, d_buffer_text(actual));
        d_put(evidence, ",\"matched\":"); native_put_bool(evidence, matched); d_put_byte(evidence, 125);
        sh28_platform_release_text(filename); d_buffer_destroy(actual); index = index + 1;
    }
    d_put_byte(evidence, 93); return valid && evidence.ok;
}


unsafe bool sh39_partition_ci_restore(ref Sh39BenchmarkRevisionOptions options, text directory, text commit, text run_root) {
    if sh39_library_attributes(directory) != 4294967295 || !sh39_library_mkdir(directory) { return false; }
    DBuffer command = d_buffer_create(65536); sh39_host_quote(command, "git"); sh39_content_gate_named(command, "--work-tree=", directory);
    d_put(command, " restore"); sh39_content_gate_named(command, "--source=", commit); d_put(command, " --worktree -- OpenC-1.0");
    Sh39Capture capture = sh39_capture_create(2097152); capture.sample_interval_ms = 10;
    usize remaining = sh39_benchmark_revision_remaining(options, 0);
    bool observed = command.ok && remaining != 0 && sh39_process_capture(d_buffer_text(command), options.root, "", remaining, capture);
    DBuffer report = d_buffer_create((capture.output.length + capture.errors.length) * 8 + 8192);
    d_put(report, "{\"command\":"); sh39_json_text(report, d_buffer_text(command)); d_put(report, ",\"measurement\":"); sh39_capture_report(report, capture); d_put(report, "}\n");
    bool retained = sh39_benchmark_revision_write(run_root, "restore.measurement.json", report);
    bool passed = observed && retained && sh39_benchmark_portfolio_capture_valid(capture, 268435456, 67108864) && sh28_utf8_valid(d_buffer_text(capture.output));
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(report); d_buffer_destroy(command); return passed;
}


unsafe bool sh39_partition_ci_temp(ref DBuffer parent, ref DBuffer name, text runner_hash, ref bool created) {
    ptr byte wide = memory.alloc(65536); ptr byte random = memory.alloc(16);
    if wide == null || random == null { memory.free(wide); memory.free(random); return false; }
    scope memory.free(wide); scope memory.free(random);
    usize returned = 0; usize[2] arguments = {32768, sh28_address(wide)};
    status located = sh39_host_call("GetTempPathW", reinterpret(ptr byte, &arguments), 2, returned);
    if !located.ok || returned == 0 || returned >= 32768 { return false; }
    text decoded = sh39_network_wide_text(wide, returned * 2 + 2); if decoded == "" { return false; }
    text absolute = sh39_workflow_absolute(decoded); sh28_platform_release_text(decoded);
    if absolute == "" { return false; } d_put(parent, absolute); sh28_platform_release_text(absolute);
    usize[4] entropy = {0, sh28_address(random), 16, 2};
    status generated = sh39_network_call("bcrypt.dll", "BCryptGenRandom", reinterpret(ptr byte, &entropy), 4, returned);
    if !generated.ok || (returned & 4294967295) != 0 { return false; }
    d_put(name, "oci-"); usize index = 0;
    while index < 16 { u8 value = cast(u8, *(random + index)); d_put(name, project_hex_digit(cast(usize, value) / 16)); d_put(name, project_hex_digit(cast(usize, value) % 16)); index = index + 1; }
    if !parent.ok || !name.ok || !sh39_relative_safe(d_buffer_text(name)) { return false; }
    text root = sh39_workflow_join(d_buffer_text(parent), d_buffer_text(name)); scope sh28_platform_release_text(root);
    if sh39_library_attributes(root) != 4294967295 { return false; }
    status made = sh28_template_create_directory(root); if !made.ok { return false; } created = true;
    DBuffer marker = d_buffer_create(128); d_put(marker, "openc.sh39.partition_identity_owned.v1\n"); d_put(marker, runner_hash);
    text marker_path = sh39_workflow_join(root, "owner.marker"); bool written = marker.ok && sh39_write_new(marker_path, d_buffer_text(marker));
    sh28_platform_release_text(marker_path); d_buffer_destroy(marker);
    DBuffer relative = d_buffer_create(128); d_put(relative, d_buffer_text(name)); d_put(relative, "/owner.marker");
    bool safe = relative.ok && sh39_content_gate_path_safe(d_buffer_text(parent), d_buffer_text(relative)); d_buffer_destroy(relative);
    return written && safe;
}

unsafe bool sh39_partition_ci_temp_clear(ref DBuffer parent, ref DBuffer name, text runner_hash) {
    if !parent.ok || !name.ok || !sh39_relative_safe(d_buffer_text(name)) || !starts_with_ascii(d_buffer_text(name), 0, "oci-") || name.length != 36 { return false; }
    DBuffer relative = d_buffer_create(128); d_put(relative, d_buffer_text(name)); d_put(relative, "/owner.marker");
    bool safe = relative.ok && sh39_content_gate_path_safe(d_buffer_text(parent), d_buffer_text(relative));
    text marker_path = sh39_workflow_join(d_buffer_text(parent), d_buffer_text(relative)); d_buffer_destroy(relative);
    DBuffer actual = sh39_library_read(marker_path, 128); sh28_platform_release_text(marker_path);
    DBuffer expected = d_buffer_create(128); d_put(expected, "openc.sh39.partition_identity_owned.v1\n"); d_put(expected, runner_hash);
    safe = safe && actual.ok && expected.ok && sh39_library_same(actual, expected); d_buffer_destroy(actual); d_buffer_destroy(expected);
    if !safe { return false; }
    return sh39_benchmark_portfolio_remove_tree(d_buffer_text(parent), d_buffer_text(name), 0);
}


unsafe bool sh39_partition_ci_temp_contracts() {
    DBuffer parent = d_buffer_create(131073); DBuffer name = d_buffer_create(65); DBuffer hash = d_buffer_create(65);
    DBuffer wrong = d_buffer_create(65); DBuffer bad_name = d_buffer_create(65); DBuffer marker = d_buffer_create(128);
    bool created = false; bool prepared = cli_workflow_sha256(process.executable_path(), hash) && sh39_partition_ci_temp(parent, name, d_buffer_text(hash), created);
    text root = sh39_workflow_join(d_buffer_text(parent), d_buffer_text(name));
    text marker_path = sh39_workflow_join(root, "owner.marker");
    d_put(wrong, "0000000000000000000000000000000000000000000000000000000000000000");
    d_put(bad_name, "../not-owned");
    d_put(marker, "openc.sh39.partition_identity_owned.v1\n"); d_put(marker, d_buffer_text(hash));
    bool okay = prepared && created && name.length == 36 && sh39_content_gate_path_safe(root, "owner.marker");
    if prepared {
        okay = !sh39_partition_ci_temp_clear(parent, bad_name, d_buffer_text(hash)) && sh39_library_attributes(root) != 4294967295 && okay;
        okay = !sh39_partition_ci_temp_clear(parent, name, d_buffer_text(wrong)) && sh39_library_attributes(root) != 4294967295 && okay;
        DBuffer changed = d_buffer_create(32); d_put(changed, "not-an-owned-checkout");
        bool changed_written = sh39_library_write(marker_path, changed); d_buffer_destroy(changed);
        okay = changed_written && !sh39_partition_ci_temp_clear(parent, name, d_buffer_text(hash)) && sh39_library_attributes(root) != 4294967295 && okay;
    }
    bool restored = true; if created { restored = marker.ok && sh39_library_write(marker_path, marker); }
    bool removed = false; if created && restored { removed = sh39_partition_ci_temp_clear(parent, name, d_buffer_text(hash)); }
    okay = okay && restored && removed && sh39_library_attributes(root) == 4294967295;
    if okay { okay = !sh39_partition_ci_temp_clear(parent, name, d_buffer_text(hash)); }
    d_buffer_destroy(parent); d_buffer_destroy(name); d_buffer_destroy(hash); d_buffer_destroy(wrong); d_buffer_destroy(bad_name); d_buffer_destroy(marker);
    sh28_platform_release_text(root); sh28_platform_release_text(marker_path); return okay;
}

unsafe i32 sh39_partition_ci_worker() {
    if process.argument_count() != 3 { return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 65536); ptr byte request_owner = reinterpret(ptr byte, &request); scope d_buffer_destroy_owner(request_owner);
    Sh39BenchmarkRevisionOptions options = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = 11, allow_difference = false, require_gain = true, started = process.monotonic_milliseconds()};
    if !request.ok || !sh39_partition_ci_request(d_buffer_text(request), options) { io.error("invalid source-partition CI request; bootstrap and comparison budgets are fixed\n"); return 64; }
    if sh39_library_attributes(options.output) != 4294967295 || !cli_release_ensure_directory(path.directory(options.output)) || !sh39_library_mkdir(options.output) { return 1; }
    DBuffer pins = d_buffer_create(8192); DBuffer seed_hash = d_buffer_create(65); DBuffer runner_hash = d_buffer_create(65);
    DBuffer baseline_commit = d_buffer_create(65); DBuffer candidate_commit = d_buffer_create(65); DBuffer inputs = d_buffer_create(4194304);
    text project_root = sh39_resources_join(options.root, "OpenC-1.0"); text run_root = sh39_resources_join(options.output, "source-partition-identity-runs");
    bool ready = sh39_partition_ci_pins(options.root, pins) && cli_workflow_sha256(options.seed, seed_hash) && cli_workflow_sha256(process.executable_path(), runner_hash) &&
        sh39_benchmark_revision_resolve(options, options.baseline, baseline_commit) && sh39_benchmark_revision_resolve(options, "HEAD", candidate_commit) &&
        d_buffer_text(baseline_commit) != d_buffer_text(candidate_commit) && sh39_benchmark_revision_inputs(project_root, inputs) && sh39_library_mkdir(run_root);
    DBuffer temporary_parent = d_buffer_create(131073); DBuffer temporary_name = d_buffer_create(65); bool temporary_created = false;
    if ready { ready = sh39_partition_ci_temp(temporary_parent, temporary_name, d_buffer_text(runner_hash), temporary_created); }
    text temporary_root = sh39_workflow_join(d_buffer_text(temporary_parent), d_buffer_text(temporary_name));
    DBuffer scope_record = d_buffer_create(131201); d_put(scope_record, "{\"parent\":"); sh39_json_text(scope_record, d_buffer_text(temporary_parent));
    d_put(scope_record, ",\"name\":"); sh39_json_text(scope_record, d_buffer_text(temporary_name)); d_put(scope_record, ",\"created\":"); native_put_bool(scope_record, temporary_created); d_put(scope_record, "}\n");
    if temporary_created { ready = sh39_benchmark_revision_write(run_root, "owned-scope.json", scope_record) && ready; } d_buffer_destroy(scope_record);
    text checkout = sh39_resources_join(temporary_root, "baseline");
    if ready { ready = sh39_partition_ci_restore(options, checkout, d_buffer_text(baseline_commit), run_root); }
    DBuffer baseline = d_buffer_create(32768); DBuffer candidate = d_buffer_create(32768); DBuffer baseline_hash = d_buffer_create(65); DBuffer candidate_hash = d_buffer_create(65);
    DBuffer baseline_record = d_buffer_create(33554432); DBuffer candidate_record = d_buffer_create(33554432);
    if ready { ready = sh39_benchmark_revision_bootstrap(options, sh39_resources_join(checkout, "OpenC-1.0"), run_root, "baseline", baseline, baseline_hash, baseline_record); }
    if ready { ready = sh39_benchmark_revision_bootstrap(options, project_root, run_root, "candidate", candidate, candidate_hash, candidate_record); }
    text pair_directory = sh39_resources_join(run_root, "identity-pairs"); text project = sh39_resources_join(project_root, "compiler/selfhost/openc.project.json");
    Sh39PartitionOptions pair = Sh39PartitionOptions{baseline = d_buffer_text(baseline), candidate = d_buffer_text(candidate), project = project, output = pair_directory, pairs = options.pairs, partitions = 32};
    bool paired = ready && sh39_partition_benchmark(pair);
    DBuffer pair_report = sh39_library_read(sh39_resources_join(pair_directory, "report.json"), 16777216);
    bool removed = true; if temporary_created { removed = sh39_partition_ci_temp_clear(temporary_parent, temporary_name, d_buffer_text(runner_hash)); }
    DBuffer after = d_buffer_create(4194304); DBuffer final_pins = d_buffer_create(8192); DBuffer final_commit = d_buffer_create(65);
    bool immutable = ready && sh39_benchmark_revision_inputs(project_root, after) && sh39_library_same(inputs, after) && sh39_partition_ci_pins(options.root, final_pins) &&
        sh39_library_same(pins, final_pins) && sh39_hash_matches(options.seed, d_buffer_text(seed_hash)) && sh39_hash_matches(process.executable_path(), d_buffer_text(runner_hash)) &&
        sh39_hash_matches(d_buffer_text(baseline), d_buffer_text(baseline_hash)) && sh39_hash_matches(d_buffer_text(candidate), d_buffer_text(candidate_hash)) &&
        sh39_benchmark_revision_resolve(options, "HEAD", final_commit) && sh39_library_same(candidate_commit, final_commit);
    bool passed = paired && immutable && removed && pair_report.ok && sh39_json_valid(d_buffer_text(pair_report)) && sh39_library_field(d_buffer_text(pair_report), "status") == "PASS";
    DBuffer report = d_buffer_create(baseline_record.length + candidate_record.length + pair_report.length + pins.length + 16384); d_put(report, "{\"schema\":\"openc.sh39.source_partition_identity_ci.v1\",\"status\":"); sh39_put_status(report, passed);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"external_dependency\":\"Git revision materialization only\",\"baseline_commit\":"); sh39_json_text(report, d_buffer_text(baseline_commit));
    d_put(report, ",\"candidate_commit\":"); sh39_json_text(report, d_buffer_text(candidate_commit)); d_put(report, ",\"candidate_source_kind\":\"working tree with complete source-input ledger; HEAD is not clean-tree attestation\",\"pairs\":"); d_put_usize(report, options.pairs);
    d_put(report, ",\"partitions\":32,\"native_bootstrap_orchestration_deadline_ms\":1200000,\"workflow_timeout_minutes\":30,\"authorities\":"); d_put(report, d_buffer_text(pins));
    d_put(report, ",\"runner_sha256\":"); sh39_json_text(report, d_buffer_text(runner_hash)); d_put(report, ",\"seed_sha256\":"); sh39_json_text(report, d_buffer_text(seed_hash));
    d_put(report, ",\"bootstrap\":{\"baseline\":"); if baseline_record.length != 0 && sh39_json_valid(d_buffer_text(baseline_record)) { d_put(report, d_buffer_text(baseline_record)); } else { d_put(report, "null"); }
    d_put(report, ",\"candidate\":"); if candidate_record.length != 0 && sh39_json_valid(d_buffer_text(candidate_record)) { d_put(report, d_buffer_text(candidate_record)); } else { d_put(report, "null"); }
    d_put(report, "},\"comparison\":"); if pair_report.ok && sh39_json_valid(d_buffer_text(pair_report)) { d_put(report, d_buffer_text(pair_report)); } else { d_put(report, "null"); }
    d_put(report, ",\"inputs_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"owned_checkout_removed\":"); native_put_bool(report, removed); d_put(report, "}\n");
    bool written = sh39_benchmark_revision_write(options.output, "result.json", report);
    d_buffer_destroy(pins); d_buffer_destroy(seed_hash); d_buffer_destroy(runner_hash); d_buffer_destroy(baseline_commit); d_buffer_destroy(candidate_commit); d_buffer_destroy(inputs);
    d_buffer_destroy(baseline); d_buffer_destroy(candidate); d_buffer_destroy(baseline_hash); d_buffer_destroy(candidate_hash); d_buffer_destroy(baseline_record); d_buffer_destroy(candidate_record);
    d_buffer_destroy(pair_report); d_buffer_destroy(after); d_buffer_destroy(final_pins); d_buffer_destroy(final_commit); d_buffer_destroy(report);
    d_buffer_destroy(temporary_parent); d_buffer_destroy(temporary_name); sh28_platform_release_text(temporary_root);
    sh28_platform_release_text(project_root); sh28_platform_release_text(run_root); sh28_platform_release_text(checkout); sh28_platform_release_text(pair_directory); sh28_platform_release_text(project);
    if passed && written { return 0; } return 1;
}


unsafe i32 sh39_partition_ci_command() {
    if process.argument_count() != 3 { return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 65536); ptr byte request_owner = reinterpret(ptr byte, &request); scope d_buffer_destroy_owner(request_owner);
    Sh39BenchmarkRevisionOptions options = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = 11, allow_difference = false, require_gain = true, started = 0};
    if !request.ok || !sh39_partition_ci_request(d_buffer_text(request), options) { io.error("invalid source-partition CI request; bootstrap and comparison budgets are fixed\n"); return 64; }
    if sh39_library_attributes(options.output) != 4294967295 || !cli_release_ensure_directory(path.directory(options.output)) { return 1; }
    text request_path = sh39_workflow_absolute(process.argument(2)); scope sh28_platform_release_text(request_path);
    DBuffer request_hash = d_buffer_create(65); DBuffer runner_hash = d_buffer_create(65);
    bool bound = cli_workflow_sha256(request_path, request_hash) && cli_workflow_sha256(process.executable_path(), runner_hash);
    DBuffer command = d_buffer_create(65536); sh39_host_quote(command, process.executable_path()); d_put(command, " tool partition-pairs-ci-worker "); sh39_host_quote(command, request_path);
    Sh39Capture capture = sh39_capture_create(1048576);
    bool complete = bound && command.ok && sh39_process_capture_orchestrator(d_buffer_text(command), options.root, "", 1800000, 268435456, 1073741824, 67108864, capture);
    bool immutable = sh39_hash_matches(request_path, d_buffer_text(request_hash)) && sh39_hash_matches(process.executable_path(), d_buffer_text(runner_hash));
    DBuffer report = d_buffer_create((capture.output.length + capture.errors.length) * 8 + 8192);
    d_put(report, "{\"schema\":\"openc.sh39.partition_ci_supervision.v1\",\"qualification_claimed\":false,\"input_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"measurement\":"); sh39_capture_report(report, capture); d_put(report, "}\n");
    bool recorded = report.ok && sh39_benchmark_revision_write(options.output, "controller-supervision.json", report);
    bool passed = complete && recorded && immutable && capture.exit_observed && capture.exit_code == 0 && !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded;
    d_buffer_destroy(request_hash); d_buffer_destroy(runner_hash); d_buffer_destroy(command); d_buffer_destroy(report); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
    if passed { return 0; } return 1;
}
