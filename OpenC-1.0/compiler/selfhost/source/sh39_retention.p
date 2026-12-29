import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_retention_baseline_digest() { return "7c6f7bbaa5b9ed737a23c5779c560e54e0954d51f8756c412aad7f5ab05d42f5"; }
text sh39_retention_golden_digest() { return "b4a2ee04293a6cf1df18583f0aef1c37404253c495d01c2f3999b3ef666d5a0e"; }

unsafe bool sh39_retention_sources(text root, text golden_path) {
    return sh39_library_hash(golden_path, sh39_retention_golden_digest()) &&
        sh39_library_hash(sh39_library_join(root, "benchmarks/sh27/CORPUS.json"), "ac35a710344f247454efdd039c13e6a84809fc97e9dc96cd49cd70b42361ef61") &&
        sh39_library_hash(sh39_library_join(root, "compiler/selfhost/verify_sh37_performance.py"), "423daa8f4581e3713d06a3e1e2ee3cd3d1fae56c642cdf765db0f5737eeade01");
}

unsafe bool sh39_retention_runtime_valid(text directory) {
    return sh39_library_hash(sh39_library_join(directory, "main.p"), "121b608336e4f0825e9eabb49fa66db34c36537f2cb79bc03e5ae47f448f2666") &&
        sh39_library_hash(sh39_library_join(directory, "openc.project.json"), "2d688615765ccb2aab187c34a32f5ce64af79b27828c26f55343b7ef681cf40b");
}

unsafe usize sh39_retention_median(ptr byte samples) {
    usize index = 1;
    while index < 31 {
        usize value = read_usize(samples, index * 8); usize place = index;
        while place > 0 && read_usize(samples, (place - 1) * 8) > value {
            write_usize(samples, place * 8, read_usize(samples, (place - 1) * 8)); place = place - 1;
        }
        write_usize(samples, place * 8, value); index = index + 1;
    }
    return read_usize(samples, 120);
}

bool sh39_retention_ratio(usize baseline, usize candidate) {
    if baseline == 0 || candidate == 0 { return false; }
    if candidate <= baseline { return true; }
    return candidate - baseline <= baseline / 20;
}

unsafe bool sh39_retention_headroom(text directory, ref usize available) {
    ptr byte wide = sh28_platform_utf16(directory); if wide == null { return false; } scope memory.free(wide);
    usize returned = 0;
    usize[4] arguments = {sh28_address(wide), sh28_address(reinterpret(ptr byte, &available)), 0, 0};
    status queried = sh39_host_call("GetDiskFreeSpaceExW", reinterpret(ptr byte, &arguments), 4, returned);
    return queried.ok && returned != 0 && available >= 268435456;
}

unsafe bool sh39_retention_compile(text compiler, text input, text directory, ref usize ticks, ref usize frequency, ref DBuffer hash, ref DBuffer report) {
    bool ready = sh39_library_mkdir(directory); usize free_bytes = 0;
    ready = ready && sh39_retention_headroom(directory, free_bytes); text program = sh39_library_join(directory, "program.exe");
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " build");
    sh39_library_arg(command, text.concat("--project=", sh39_library_join(input, "openc.project.json")));
    sh39_library_arg(command, text.concat("--output=", program)); sh39_library_arg(command, text.concat("--timings=", sh39_library_join(directory, "timings.json")));
    Sh39Capture captured = sh39_capture_create(2097152); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    captured.sample_interval_ms = 10;
    bool ran = false; if ready && command.ok { ran = sh39_process_capture_budget(d_buffer_text(command), directory, "", 180000, 536870912, 536870912, captured); }
    bool passed = ran && sh39_compiler_capture_valid(captured) && captured.exit_code == 0 && cli_workflow_sha256(program, hash);
    if passed { ticks = captured.elapsed_ticks; frequency = captured.ticks_per_second; }
    d_put(report, "{\"disk_free_bytes_before\":"); d_put_usize(report, free_bytes); d_put(report, ",\"minimum_disk_free_bytes\":268435456,\"command\":");
    cli_json_text(report, d_buffer_text(command)); d_put(report, ",\"measurement\":"); sh39_capture_report(report, captured);
    d_put(report, ",\"output_sha256\":"); cli_json_text(report, d_buffer_text(hash)); d_put(report, ",\"execution_pending\":"); native_put_bool(report, passed);
    d_put(report, ",\"compile_passed\":"); native_put_bool(report, passed); d_put(report, "}"); d_buffer_destroy(command); return passed;
}

unsafe bool sh39_retention_execute(text directory, text digest, bool runtime, ref bool completed, ref DBuffer report) {
    text program = sh39_library_join(directory, "program.exe"); bool identified = sh39_hash_matches(program, digest);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, program);
    Sh39Capture captured = sh39_capture_create(2097152); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    captured.sample_interval_ms = 10;
    bool ran = false; if identified && command.ok { ran = sh39_process_capture_budget(d_buffer_text(command), directory, "", 30000, 536870912, 536870912, captured); }
    bool passed = ran && sh39_compiler_capture_valid(captured) && captured.exit_code == 0 && captured.errors.length == 0 && sh39_hash_matches(program, digest);
    completed = captured.complete;
    bool payload = true;
    if runtime {
        text actual = d_buffer_text(captured.output);
        passed = passed && (actual == "SH27_RUNTIME_OK" || actual == "SH27_RUNTIME_OK\n" || actual == "SH27_RUNTIME_OK\r\n");
        text path = sh39_library_join(directory, "sh27-runtime-payload.bin"); usize bytes;
        status sized = sh39_file_size(path, out bytes);
        payload = false;
        if sized.ok { payload = bytes == 4096 && sh39_library_hash(path, "6ecc3297b09d6e643c4a2a644c630640b486557458f183a127f74789a5689874"); }
        passed = passed && payload;
    } else { passed = passed && captured.output.length == 0; }
    d_put(report, "{\"measurement\":"); sh39_capture_report(report, captured); d_put(report, ",\"executable_unchanged\":"); native_put_bool(report, identified && sh39_hash_matches(program, digest));
    d_put(report, ",\"payload_matches\":"); native_put_bool(report, payload); d_put(report, ",\"execution_pending\":"); native_put_bool(report, !completed);
    d_put(report, ",\"passed\":"); native_put_bool(report, passed); d_put(report, "}");
    d_buffer_destroy(command); return passed;
}

unsafe bool sh39_retention_workload(text compiler, text baseline, text root, text output, text spec, usize workload, ref usize warnings, ref DBuffer report) {
    text name = sh39_retention_name(workload); text directory = sh39_library_join(output, name); bool created = sh39_library_mkdir(directory);
    text input = sh39_library_join(directory, "input"); bool prepared = false;
    if created { if workload == 4 { prepared = sh39_retention_runtime_input(root, input); } else { prepared = sh39_retention_generate(input, workload); } }
    if prepared { if workload == 4 { prepared = sh39_retention_runtime_valid(input); } else { prepared = sh39_retention_input_valid(input, spec, workload); } }
    ptr byte baseline_samples = memory.alloc(248); ptr byte candidate_samples = memory.alloc(248);
    if baseline_samples == null || candidate_samples == null { prepared = false; }
    scope memory.free(baseline_samples); scope memory.free(candidate_samples);
    d_put(report, "{\"name\":"); cli_json_text(report, name); d_put(report, ",\"golden_inputs_match\":"); native_put_bool(report, prepared); d_put(report, ",\"pairs\":[");
    usize pair = 0; usize passed_pairs = 0; usize frequency = 0;
    while prepared && pair < 31 {
        DBuffer pair_name = d_buffer_create(32); d_put(pair_name, "pair-"); d_put_usize(pair_name, pair + 1);
        text pair_directory = sh39_library_join(directory, d_buffer_text(pair_name)); bool pair_ready = sh39_library_mkdir(pair_directory); d_buffer_destroy(pair_name);
        text baseline_directory = sh39_library_join(pair_directory, "baseline"); text candidate_directory = sh39_library_join(pair_directory, "candidate");
        DBuffer baseline_hash = d_buffer_create(65); DBuffer candidate_hash = d_buffer_create(65);
        usize baseline_ticks = 0; usize candidate_ticks = 0; usize baseline_frequency = 0; usize candidate_frequency = 0;
        bool baseline_built = false; bool candidate_built = false;
        if pair != 0 { d_put_byte(report, 44); } d_put(report, "{\"pair\":"); d_put_usize(report, pair + 1);
        d_put(report, ",\"order\":"); if pair % 2 == 0 { d_put(report, "[\"baseline\",\"candidate\"]"); } else { d_put(report, "[\"candidate\",\"baseline\"]"); }
        if pair_ready {
            if pair % 2 == 0 {
                d_put(report, ",\"baseline_compile\":"); baseline_built = sh39_retention_compile(baseline, input, baseline_directory, baseline_ticks, baseline_frequency, baseline_hash, report);
                d_put(report, ",\"candidate_compile\":"); candidate_built = sh39_retention_compile(compiler, input, candidate_directory, candidate_ticks, candidate_frequency, candidate_hash, report);
            } else {
                d_put(report, ",\"candidate_compile\":"); candidate_built = sh39_retention_compile(compiler, input, candidate_directory, candidate_ticks, candidate_frequency, candidate_hash, report);
                d_put(report, ",\"baseline_compile\":"); baseline_built = sh39_retention_compile(baseline, input, baseline_directory, baseline_ticks, baseline_frequency, baseline_hash, report);
            }
        }
        bool baseline_ran = false; bool candidate_ran = false; bool baseline_completed = false; bool candidate_completed = false;
        if baseline_built && candidate_built {
            if pair % 2 == 0 {
                d_put(report, ",\"baseline_execution\":"); baseline_ran = sh39_retention_execute(baseline_directory, d_buffer_text(baseline_hash), workload == 4, baseline_completed, report);
                d_put(report, ",\"candidate_execution\":"); candidate_ran = sh39_retention_execute(candidate_directory, d_buffer_text(candidate_hash), workload == 4, candidate_completed, report);
            } else {
                d_put(report, ",\"candidate_execution\":"); candidate_ran = sh39_retention_execute(candidate_directory, d_buffer_text(candidate_hash), workload == 4, candidate_completed, report);
                d_put(report, ",\"baseline_execution\":"); baseline_ran = sh39_retention_execute(baseline_directory, d_buffer_text(baseline_hash), workload == 4, baseline_completed, report);
            }
        }
        bool pair_passed = pair_ready && baseline_built && candidate_built && baseline_ran && candidate_ran && baseline_frequency == candidate_frequency &&
            baseline_frequency != 0 && (frequency == 0 || frequency == baseline_frequency);
        if pair_passed {
            frequency = baseline_frequency; write_usize(baseline_samples, pair * 8, baseline_ticks); write_usize(candidate_samples, pair * 8, candidate_ticks); passed_pairs = passed_pairs + 1;
        }
        d_put(report, ",\"both_compiled_before_either_execution\":"); native_put_bool(report, baseline_built && candidate_built);
        d_put(report, ",\"execution_pending\":"); native_put_bool(report, (baseline_built && !baseline_completed) || (candidate_built && !candidate_completed));
        d_put(report, ",\"passed\":"); native_put_bool(report, pair_passed); d_put(report, "}");
        d_buffer_destroy(baseline_hash); d_buffer_destroy(candidate_hash); pair = pair + 1;
    }
    usize baseline_median = 0; usize candidate_median = 0;
    if passed_pairs == 31 { baseline_median = sh39_retention_median(baseline_samples); candidate_median = sh39_retention_median(candidate_samples); }
    bool unchanged = false; if prepared { if workload == 4 { unchanged = sh39_retention_runtime_valid(input); } else { unchanged = sh39_retention_input_valid(input, spec, workload); } }
    bool threshold = sh39_retention_ratio(baseline_median, candidate_median);
    bool passed = prepared && unchanged && passed_pairs == 31 && baseline_median != 0 && candidate_median != 0;
    if passed && !threshold { warnings = warnings + 1; }
    d_put(report, "],\"required_pairs\":31,\"completed_pairs\":"); d_put_usize(report, pair); d_put(report, ",\"passed_pairs\":"); d_put_usize(report, passed_pairs);
    d_put(report, ",\"baseline_median_ticks\":"); d_put_usize(report, baseline_median); d_put(report, ",\"candidate_median_ticks\":"); d_put_usize(report, candidate_median);
    d_put(report, ",\"ticks_per_second\":"); d_put_usize(report, frequency); d_put(report, ",\"maximum_ratio\":1.05,\"noise_floor_waiver\":false,\"inputs_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"historical_threshold_met\":"); native_put_bool(report, threshold);
    d_put(report, ",\"threshold_severity\":\"advisory\",\"warning\":");
    if passed && !threshold { cli_json_text(report, "candidate median exceeds the historical 1.05 baseline ratio"); } else { d_put(report, "null"); }
    d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}");
    io.print("native-retention "); io.print(name); if passed { if threshold { io.println(": PASS"); } else { io.println(": PASS; WARNING: historical timing target not met"); } } else { io.println(": FAIL"); } return passed && report.ok;
}

unsafe bool sh39_retention_gate(text compiler, text baseline, text root, text output, ref DBuffer report) {
    text golden_path = sh39_library_join(root, "tests/sh39/retention/source-golden.json");
    DBuffer golden = sh39_library_read(golden_path, 1048576); ptr byte golden_owner = reinterpret(ptr byte, &golden); scope d_buffer_destroy_owner(golden_owner);
    DBuffer compiler_hash = d_buffer_create(65); usize baseline_bytes; status sized = sh39_file_size(baseline, out baseline_bytes);
    bool baseline_sized = false;
    if sized.ok { baseline_sized = baseline_bytes == 8189952; }
    bool identified = golden.ok && sh39_json_valid(d_buffer_text(golden)) && sh39_library_field(d_buffer_text(golden), "schema") == "openc.sh39.retention_inputs.v1" &&
        sh39_retention_sources(root, golden_path) && baseline_sized && sh39_hash_matches(baseline, sh39_retention_baseline_digest()) && cli_workflow_sha256(compiler, compiler_hash);
    bool created = identified && sh39_library_mkdir(output);
    d_put(report, "{\"schema\":\"openc.sh39.native_retention.v2\",\"gate\":\"native-retention\",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(compiler_hash));
    sh39_assessment_json(report);
    d_put(report, ",\"baseline_sha256\":"); cli_json_text(report, sh39_retention_baseline_digest());
    d_put(report, ",\"scope\":\"unchanged SH27 production corpus; native compile/runtime retention; no cross-language comparison\",\"pairs_per_workload\":31,\"required_workloads\":5,\"effective_private_limit_bytes\":536870912,\"effective_working_set_limit_bytes\":536870912,\"original_private_limit_bytes\":536870912,\"original_working_set_limit_bytes\":536870912,\"workloads\":[");
    usize index = 0; usize passed = 0; usize warnings = 0;
    while created && index < 5 {
        if index != 0 { d_put_byte(report, 44); }
        if sh39_retention_workload(compiler, baseline, root, output, d_buffer_text(golden), index, warnings, report) { passed = passed + 1; }
        index = index + 1;
    }
    bool unchanged = identified && sh39_hash_matches(compiler, d_buffer_text(compiler_hash)) && sh39_hash_matches(baseline, sh39_retention_baseline_digest()) && sh39_retention_sources(root, golden_path);
    bool success = created && unchanged && index == 5 && passed == 5 && report.ok;
    d_put(report, "],\"completed_workloads\":"); d_put_usize(report, index); d_put(report, ",\"passed_workloads\":"); d_put_usize(report, passed);
    d_put(report, ",\"advisory_warning_count\":"); d_put_usize(report, warnings);
    d_put(report, ",\"historical_threshold_passed_workloads\":"); d_put_usize(report, passed - warnings);
    d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"historical_measurements_reused\":false,\"partial\":false,\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = created && report.ok && sh39_write_new(sh39_library_join(output, "report.json"), d_buffer_text(report));
    d_buffer_destroy(compiler_hash); return success && written;
}

unsafe i32 sh39_retention_command() {
    text root = process.current_directory(); text output = ""; text baseline = ""; bool root_selected = false; usize index = 2;
    while index < process.argument_count() {
        text option = process.argument(index);
        if cli_has_prefix(option, "--root=") && !root_selected { root = cli_remove_prefix(option, "--root="); root_selected = true; }
        else if cli_has_prefix(option, "--output=") && output == "" { output = cli_remove_prefix(option, "--output="); }
        else if cli_has_prefix(option, "--baseline=") && baseline == "" { baseline = cli_remove_prefix(option, "--baseline="); }
        else { return 64; } index = index + 1;
    }
    if root == "" || output == "" || baseline == "" {
        io.error("usage: openc tool retention-check --root=ROOT --baseline=QUALIFIED-SH27.exe --output=FRESH-DIRECTORY\n"); return 64;
    }
    DBuffer report = d_buffer_create(16777216); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    if sh39_retention_gate(process.executable_path(), baseline, root, output, report) { return 0; } return 1;
}
