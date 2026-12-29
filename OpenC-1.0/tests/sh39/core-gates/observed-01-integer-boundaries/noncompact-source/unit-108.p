import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void sh39_workflow_qualification_profile_json(ref DBuffer report, ref Sh39Capture capture,
    text role, bool compiler_cap_waiver) {
    d_put(report, "{\"schema\":\"openc.sh39.orchestration_profile.v1\",\"role\":"); cli_json_text(report, role);
    d_put(report, ",\"aggregate_budget_authority\":\"retained cache verifier allowance plus two independently guarded compiler Jobs\",\"verifier_allowance_bytes\":268435456,\"concurrent_compiler_jobs\":2,\"required_inner_compiler_profile\":{\"process_private_limit_bytes\":268435456,\"job_private_limit_bytes\":268435456,\"working_set_limit_bytes\":67108864},\"root_only_process_limit\":");
    native_put_bool(report, capture.root_only_process_limit);
    d_put(report, ",\"compiler_cap_waiver\":"); native_put_bool(report, compiler_cap_waiver);
    d_put(report, ",\"measurement\":"); sh39_ci_capture_json(report, capture); d_put(report, "}");
}

unsafe bool sh39_workflow_qualification_profile_valid(text source) {
    if !sh39_json_valid(source) || sh39_json_field(source, "schema") != "\"openc.sh39.orchestration_profile.v1\"" ||
        sh39_json_field(source, "role") != "\"full-qualification-orchestrator\"" || sh39_json_field(source, "compiler_cap_waiver") != "false" ||
        sh39_json_field(source, "root_only_process_limit") != "true" || sh39_json_integer(source, "verifier_allowance_bytes") != 268435456 ||
        sh39_json_integer(source, "concurrent_compiler_jobs") != 2 { return false; }
    text inner = sh39_json_field(source, "required_inner_compiler_profile"); text measurement = sh39_json_field(source, "measurement");
    usize ticks = sh39_json_integer(measurement, "elapsed_ticks"); usize frequency = sh39_json_integer(measurement, "ticks_per_second");
    return sh39_json_integer(inner, "process_private_limit_bytes") == 268435456 && sh39_json_integer(inner, "job_private_limit_bytes") == 268435456 &&
        sh39_json_integer(inner, "working_set_limit_bytes") == 67108864 && sh39_json_field(measurement, "launched") == "true" &&
        sh39_json_field(measurement, "guarded_before_execution") == "true" && sh39_json_field(measurement, "complete") == "true" &&
        sh39_json_field(measurement, "exit_observed") == "true" && sh39_json_field(measurement, "exit_code") == "0" &&
        sh39_json_field(measurement, "timed_out") == "false" && sh39_json_field(measurement, "memory_exceeded") == "false" &&
        sh39_json_field(measurement, "output_exceeded") == "false" && sh39_json_integer(measurement, "private_limit_bytes") == 268435456 &&
        sh39_json_field(measurement, "root_only_process_limit") == "true" &&
        sh39_json_field(measurement, "private_limit_enforcement") == "\"sampled-root-only\"" &&
        sh39_json_field(measurement, "job_limit_enforcement") == "\"hard-job-before-resume\"" &&
        sh39_json_integer(measurement, "job_private_limit_bytes") == 805306368 && sh39_json_integer(measurement, "working_set_limit_bytes") == 67108864 &&
        sh39_json_integer(measurement, "sample_interval_ms") == 5 && sh39_json_integer(measurement, "peak_private_bytes") <= 268435456 &&
        sh39_json_integer(measurement, "peak_job_private_bytes") <= 805306368 && sh39_json_integer(measurement, "peak_working_set_bytes") <= 67108864 &&
        ticks != 0 && ticks != ~cast(usize, 0) && frequency != 0 && frequency != ~cast(usize, 0);
}

unsafe bool sh39_workflow_capture_qualification(ref Sh39Options options, ref DBuffer command, ref Sh39Capture capture) {
    if command.length != 0 || options.compiler == "" || options.root == "" || options.output == "" ||
        options.freeze == "" || options.bootstrap == "" || options.baseline == "" || options.gate != "" || options.inventory_only || options.freeze_only { return false; }
    cli_workflow_command_start(command, options.compiler, "tool qualify");
    cli_workflow_command_named_argument(command, "--root=", options.root);
    cli_workflow_command_named_argument(command, "--output=", options.output);
    cli_workflow_command_named_argument(command, "--compiler=", options.compiler);
    cli_workflow_command_named_argument(command, "--baseline=", options.baseline);
    cli_workflow_command_named_argument(command, "--source-freeze=", options.freeze);
    cli_workflow_command_named_argument(command, "--bootstrap-report=", options.bootstrap);
    capture.sample_interval_ms = 5;
    return command.ok && sh39_process_capture_orchestrator(d_buffer_text(command), options.root, "", 10800000,
        268435456, 805306368, 67108864, capture);
}

unsafe bool sh39_workflow_qualification_profile_contract_tests() {
    usize mutation = 0;
    while mutation < 23 {
        Sh39Capture capture = sh39_capture_create(1);
        capture.launched = true; capture.complete = true; capture.guarded_before_execution = true; capture.exit_observed = true;
        capture.private_limit = 268435456; capture.job_private_limit = 805306368; capture.working_set_limit = 67108864;
        capture.root_only_process_limit = true;
        capture.peak_private = 67108864; capture.peak_job_private = 734003200; capture.peak_working_set = 33554432;
        capture.elapsed_ticks = 100; capture.ticks_per_second = 1000; capture.elapsed_ms = 100;
        text role = "full-qualification-orchestrator"; bool waiver = false;
        if mutation == 1 { role = "compiler"; } if mutation == 2 { capture.private_limit = 805306368; }
        if mutation == 3 { capture.job_private_limit = 1073741824; } if mutation == 4 { capture.job_private_limit = 268435456; }
        if mutation == 5 { capture.working_set_limit = 536870912; } if mutation == 6 { capture.sample_interval_ms = 10; }
        if mutation == 7 { capture.peak_private = 268435457; } if mutation == 8 { capture.peak_job_private = 805306369; }
        if mutation == 9 { capture.peak_working_set = 67108865; } if mutation == 10 { capture.root_only_process_limit = false; }
        if mutation == 11 { capture.launched = false; } if mutation == 12 { capture.guarded_before_execution = false; }
        if mutation == 13 { capture.complete = false; } if mutation == 14 { capture.exit_observed = false; }
        if mutation == 15 { capture.exit_code = -1; } if mutation == 16 { capture.timed_out = true; }
        if mutation == 17 { capture.memory_exceeded = true; } if mutation == 18 { capture.output_exceeded = true; }
        if mutation == 19 { waiver = true; } if mutation == 20 { capture.elapsed_ticks = 0; }
        if mutation == 21 { capture.ticks_per_second = 0; }
        if mutation == 22 { capture.peak_private = 268435456; capture.peak_job_private = 805306368; capture.peak_working_set = 67108864; }
        DBuffer report = d_buffer_create(4096); sh39_workflow_qualification_profile_json(report, capture, role, waiver);
        bool valid = report.ok && sh39_workflow_qualification_profile_valid(d_buffer_text(report));
        d_buffer_destroy(report); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
        if valid != (mutation == 0 || mutation == 22) { return false; } mutation = mutation + 1;
    }
    return true;
}

unsafe i32 sh39_workflow_command() {
    Sh39Options options = sh39_options();
    if !sh39_parse_options(options) || options.freeze_only || options.bootstrap != "" || options.gate != "" ||
        (!options.inventory_only && (options.freeze == "" || options.baseline == "")) ||
        (options.seed != "" && !sh39_digest_valid(options.seed_hash)) {
        io.error("usage: openc tool workflow --root=ROOT --output=FRESH-DIRECTORY (--inventory | --source-freeze=FILE --baseline=EXE [--seed=EXE --seed-sha256=SHA256])\n");
        return 64;
    }
    cli_release_ensure_directory(path.directory(options.output));
    status created = sh28_template_create_directory(options.output);
    if !created.ok { io.error("error: fresh workflow output directory required\n"); return 1; }
    if options.inventory_only {
        if sh39_qualification_inventory(options.output) { return 0; }
        return 1;
    }
    if sh39_workflow_run(options) { io.println("SH-39 workflow: PASS"); return 0; }
    io.error("SH-39 workflow: FAIL (no GUI or release qualification claim)\n");
    return 1;
}

unsafe bool sh39_workflow_run(ref Sh39Options options) {
    if options.baseline == "" { return false; }
    text directory = options.output;
    options.output = sh39_workflow_join(directory, "bootstrap");
    status bootstrap_created = sh28_template_create_directory(options.output);
    bool bootstrapped = false;
    if bootstrap_created.ok { bootstrapped = sh39_bootstrap_run(options); }
    bool qualified = false;
    DBuffer command = d_buffer_create(32768);
    DBuffer compiler_hash = d_buffer_create(65);
    DBuffer freeze_hash = d_buffer_create(65);
    DBuffer bootstrap_hash = d_buffer_create(65); DBuffer qualification_hash = d_buffer_create(65);
    DBuffer profile = d_buffer_create(8192); bool profile_valid = false;
    Sh39Capture capture = sh39_capture_create(4194304);
    if bootstrapped {
        options.bootstrap = sh39_workflow_join(options.output, "bootstrap.json");
        options.compiler = sh39_stage_path(options.output, 20);
        options.output = sh39_workflow_join(directory, "qualification");
        bool hashed = cli_workflow_sha256(options.compiler, compiler_hash) && cli_workflow_sha256(options.freeze, freeze_hash) &&
            cli_workflow_sha256(options.bootstrap, bootstrap_hash);
        bool ran = false;
        if hashed { ran = sh39_workflow_capture_qualification(options, command, capture); }
        sh39_workflow_qualification_profile_json(profile, capture, "full-qualification-orchestrator", false);
        profile_valid = profile.ok && sh39_workflow_qualification_profile_valid(d_buffer_text(profile));
        bool child_passed = ran && profile_valid;
        if child_passed {
            text result;
            status read = file.read_text(sh39_workflow_join(options.output, "qualification.json"), out result);
            if read.ok {
                ptr byte representation = reinterpret(ptr byte, &result);
                winmd_sha256_hex(sh28_pointer(read_usize(representation, 0)), text.byte_length(result), qualification_hash);
                qualified = sh39_qualification_complete_report(result, d_buffer_text(compiler_hash), d_buffer_text(freeze_hash)) &&
                    sh39_qualification_text_field(result, "bootstrap_report_sha256", d_buffer_text(bootstrap_hash)) && qualification_hash.ok &&
                    sh39_hash_matches(sh39_workflow_join(options.output, "qualification.json"), d_buffer_text(qualification_hash)) &&
                    sh39_hash_matches(options.bootstrap, d_buffer_text(bootstrap_hash)) &&
                    sh39_hash_matches(options.compiler, d_buffer_text(compiler_hash)) && sh39_frozen_matches(options.root, options.freeze);
                sh28_platform_release_text(result);
            }
        }
    }
    if profile.length == 0 { sh39_workflow_qualification_profile_json(profile, capture, "full-qualification-orchestrator", false); }
    text stdout_path = sh39_workflow_join(directory, "qualification.stdout.txt");
    text stderr_path = sh39_workflow_join(directory, "qualification.stderr.txt");
    status stdout_written = file.write_bytes(stdout_path, capture.output.data, capture.output.length);
    status stderr_written = file.write_bytes(stderr_path, capture.errors.data, capture.errors.length);
    DBuffer report = d_buffer_create(65536);
    d_put(report, "{\"schema\":\"openc.sh39.workflow.v1\",\"implementation_language\":\"OpenC\",\"bootstrap_passed\":");
    native_put_bool(report, bootstrapped);
    d_put(report, ",\"qualification_passed\":"); native_put_bool(report, qualified);
    d_put(report, ",\"qualification_controller\":\"stage20 executable\",\"qualification_command\":"); cli_json_text(report, d_buffer_text(command));
    d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"source_freeze_sha256\":"); cli_json_text(report, d_buffer_text(freeze_hash));
    d_put(report, ",\"bootstrap_report_sha256\":"); cli_json_text(report, d_buffer_text(bootstrap_hash));
    d_put(report, ",\"qualification_report_sha256\":"); cli_json_text(report, d_buffer_text(qualification_hash));
    d_put(report, ",\"qualification_orchestration_profile\":"); d_put(report, d_buffer_text(profile));
    d_put(report, ",\"qualification_orchestration_profile_valid\":"); native_put_bool(report, profile_valid);
    d_put(report, ",\"qualification_stdout\":"); cli_json_text(report, stdout_path);
    d_put(report, ",\"qualification_stderr\":"); cli_json_text(report, stderr_path);
    d_put(report, ",\"qualification_guarded_before_execution\":"); native_put_bool(report, capture.guarded_before_execution);
    d_put(report, ",\"qualification_peak_private_bytes\":"); d_put_usize(report, capture.peak_private);
    d_put(report, ",\"qualification_peak_job_private_bytes\":"); d_put_usize(report, capture.peak_job_private);
    d_put(report, ",\"qualification_peak_working_set_bytes\":"); d_put_usize(report, capture.peak_working_set);
    d_put(report, ",\"python_invoked\":false,\"git_invoked\":false,\"c_toolchain_invoked\":false,\"gui_qualified\":false,\"status\":");
    bool success = bootstrapped && qualified && profile_valid && profile.ok && stdout_written.ok && stderr_written.ok;
    sh39_put_status(report, success); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(sh39_workflow_join(directory, "workflow.json"), d_buffer_text(report));
    d_buffer_destroy(report); d_buffer_destroy(command); d_buffer_destroy(compiler_hash); d_buffer_destroy(freeze_hash);
    d_buffer_destroy(bootstrap_hash); d_buffer_destroy(qualification_hash); d_buffer_destroy(profile);
    d_buffer_destroy(capture.output); d_buffer_destroy(capture.errors);
    return success && written;
}
