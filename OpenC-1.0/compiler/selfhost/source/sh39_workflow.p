import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

usize sh39_workflow_qualification_timeout_ms() { return sh39_process_capture_timeout_limit(true); }

unsafe void sh39_workflow_qualification_profile_json(ref DBuffer report, ref Sh39Capture capture,
    text role, bool compiler_cap_waiver, usize time_limit_ms) {
    d_put(report, "{\"schema\":\"openc.sh39.orchestration_profile.v1\",\"role\":"); cli_json_text(report, role);
    d_put(report, ",\"aggregate_budget_authority\":\"retained cache verifier allowance plus two independently guarded compiler Jobs\",\"verifier_allowance_bytes\":268435456,\"concurrent_compiler_jobs\":2,\"required_inner_compiler_profile\":{\"process_private_limit_bytes\":268435456,\"job_private_limit_bytes\":268435456,\"working_set_limit_bytes\":67108864},\"root_only_process_limit\":");
    native_put_bool(report, capture.root_only_process_limit);
    d_put(report, ",\"compiler_cap_waiver\":"); native_put_bool(report, compiler_cap_waiver);
    d_put(report, ",\"time_limit_ms\":"); d_put_usize(report, time_limit_ms);
    d_put(report, ",\"measurement\":"); sh39_ci_capture_json(report, capture); d_put(report, "}");
}

unsafe bool sh39_workflow_qualification_profile_valid(text source) {
    if !sh39_json_valid(source) || sh39_json_field(source, "schema") != "\"openc.sh39.orchestration_profile.v1\"" ||
        sh39_json_field(source, "role") != "\"full-qualification-orchestrator\"" || sh39_json_field(source, "compiler_cap_waiver") != "false" ||
        sh39_json_field(source, "root_only_process_limit") != "true" || sh39_json_integer(source, "verifier_allowance_bytes") != 268435456 ||
        sh39_json_integer(source, "concurrent_compiler_jobs") != 2 ||
        sh39_json_integer(source, "time_limit_ms") != sh39_workflow_qualification_timeout_ms() { return false; }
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
        sh39_json_integer(measurement, "elapsed_ms") <= sh39_workflow_qualification_timeout_ms() &&
        ticks != 0 && ticks != ~cast(usize, 0) && frequency != 0 && frequency != ~cast(usize, 0);
}

unsafe bool sh39_workflow_capture_controller(text command, text root, text input, ref Sh39Capture capture) {
    capture.sample_interval_ms = 5;
    return sh39_process_capture_orchestrator(command, root, input, sh39_workflow_qualification_timeout_ms(),
        268435456, 805306368, 67108864, capture);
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
    if options.network_profile != "" { cli_workflow_command_named_argument(command, "--load-profile=", options.network_profile); }
    return command.ok && sh39_workflow_capture_controller(d_buffer_text(command), options.root, "", capture);
}

unsafe bool sh39_workflow_qualification_profile_contract_tests() {
    if sh39_process_capture_timeout_limit(false) != 10800000 || sh39_process_capture_timeout_limit(true) != 18000000 { return false; }
    usize mutation = 0;
    while mutation < 28 {
        Sh39Capture capture = sh39_capture_create(1);
        capture.launched = true; capture.complete = true; capture.guarded_before_execution = true; capture.exit_observed = true;
        capture.private_limit = 268435456; capture.job_private_limit = 805306368; capture.working_set_limit = 67108864;
        capture.root_only_process_limit = true;
        capture.peak_private = 67108864; capture.peak_job_private = 734003200; capture.peak_working_set = 33554432;
        capture.elapsed_ticks = 100; capture.ticks_per_second = 1000; capture.elapsed_ms = 100;
        text role = "full-qualification-orchestrator"; bool waiver = false;
        usize time_limit_ms = sh39_workflow_qualification_timeout_ms();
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
        if mutation == 23 { time_limit_ms = 0; } if mutation == 24 { time_limit_ms = 10800000; }
        if mutation == 25 { time_limit_ms = 18000001; }
        if mutation == 26 || mutation == 27 {
            capture.elapsed_ms = sh39_workflow_qualification_timeout_ms();
            if mutation == 27 { capture.elapsed_ms = capture.elapsed_ms + 1; }
            capture.elapsed_ticks = capture.elapsed_ms;
        }
        DBuffer report = d_buffer_create(4096); sh39_workflow_qualification_profile_json(report, capture, role, waiver, time_limit_ms);
        bool valid = report.ok && sh39_workflow_qualification_profile_valid(d_buffer_text(report));
        d_buffer_destroy(report); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
        if valid != (mutation == 0 || mutation == 22 || mutation == 26) { return false; } mutation = mutation + 1;
    }
    return true;
}

unsafe bool sh39_workflow_launch_contract(text compiler, text root, ref DBuffer report) {
    DBuffer command = d_buffer_create(32768); DBuffer digest = d_buffer_create(65); DBuffer profile = d_buffer_create(8192);
    cli_workflow_command_start(command, compiler, "tool capture-actor echo");
    bool identified = cli_workflow_sha256(compiler, digest);
    bool metadata = sh39_workflow_qualification_profile_contract_tests();
    bool admission = identified && metadata && sh39_capture_timeout_contracts(compiler, root);
    Sh39Capture capture = sh39_capture_create(8192);
    bool ran = admission && command.ok && sh39_workflow_capture_controller(d_buffer_text(command), root, "qualification-launch-probe", capture);
    sh39_workflow_qualification_profile_json(profile, capture, "full-qualification-orchestrator", false, sh39_workflow_qualification_timeout_ms());
    bool valid = ran && profile.ok && sh39_workflow_qualification_profile_valid(d_buffer_text(profile)) &&
        d_buffer_text(capture.output) == "qualification-launch-probe" && capture.errors.length == 0 &&
        sh39_hash_matches(compiler, d_buffer_text(digest));
    d_put(report, "{\"schema\":\"openc.sh39.workflow_launch.v1\",\"qualification_claimed\":false,\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(digest));
    d_put(report, ",\"profile_contract_cases\":28,\"profile_contracts_passed\":"); native_put_bool(report, metadata);
    d_put(report, ",\"timeout_admission_cases\":4,\"timeout_admission_passed\":"); native_put_bool(report, admission);
    d_put(report, ",\"profile\":"); d_put(report, d_buffer_text(profile)); d_put(report, ",\"status\":"); sh39_put_status(report, valid); d_put_byte(report, 125);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
    d_buffer_destroy(command); d_buffer_destroy(digest); d_buffer_destroy(profile);
    return valid && report.ok;
}

unsafe i32 sh39_workflow_command() {
    Sh39Options options = sh39_options();
    if !sh39_parse_options(options) || options.freeze_only || options.bootstrap != "" || options.gate != "" ||
        (!options.inventory_only && (options.freeze == "" || options.baseline == "")) ||
        (options.seed != "" && !sh39_digest_valid(options.seed_hash)) {
        io.error("usage: openc tool workflow --root=ROOT --output=FRESH-DIRECTORY (--inventory | --source-freeze=FILE --baseline=EXE [--seed=EXE --seed-sha256=SHA256] [--git-exe=EXE])\n");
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

unsafe bool sh39_workflow_source_contracts(text root) {
    bool authorities = sh39_assets_reviewed_authorities(root);
    bool publication = sh39_cc_publication_source_contract(root);
    if !authorities { io.error("error[OPENC-QUALIFICATION]: reviewed asset/codec fixture bytes differ from this controller's SHA-256 pins; rebuild from reviewed current sources before qualification\n"); }
    if !publication { io.error("error[OPENC-QUALIFICATION]: publication fault-injection targets are missing or duplicated in backend_native_object_cache.p\n"); }
    return authorities && publication;
}

unsafe bool sh39_workflow_run(ref Sh39Options options) {
    if options.git_executable == "" { return sh39_workflow_run_configured(options); }
    Sh39FilesHost host = sh39_files_host(); DBuffer prior = d_buffer_create(65536); bool existed = false;
    bool saved = host.ok && sh39_files_environment_get(host, "OPENC_GIT_EXE", prior, existed);
    usize attributes = sh39_library_attributes(options.git_executable);
    ptr byte selected = sh28_platform_utf16(options.git_executable);
    bool configured = saved && attributes != 4294967295 && (attributes & 16) == 0 && selected != null &&
        sh39_files_environment_set(host, "OPENC_GIT_EXE", selected);
    memory.free(selected); bool passed = false;
    if configured { passed = sh39_workflow_run_configured(options); }
    else { io.error("error[OPENC-DEPENDENCY]: --git-exe must name an accessible Git executable\n"); }
    bool restored = !configured || sh39_files_environment_restore(host, "OPENC_GIT_EXE", prior, existed);
    d_buffer_destroy(prior); sh39_files_host_destroy(reinterpret(ptr byte, &host));
    if !restored { io.error("error[OPENC-DEPENDENCY]: could not restore the process-local Git configuration\n"); }
    return configured && passed && restored;
}

unsafe bool sh39_workflow_run_configured(ref Sh39Options options) {
    if options.baseline == "" { return false; }
    bool source_contracts = sh39_workflow_source_contracts(options.root);
    if !source_contracts { return false; }
    text directory = options.output;
    DBuffer git_proof = d_buffer_create(131072); ptr byte git_owner = reinterpret(ptr byte, &git_proof); scope d_buffer_destroy_owner(git_owner);
    bool git_ready = sh39_release_git_preflight(options.root, git_proof);
    text git_path = sh39_workflow_join(directory, "git-prerequisite.json");
    bool git_recorded = git_proof.ok && sh39_write_new(git_path, d_buffer_text(git_proof)); sh28_platform_release_text(git_path);
    if !git_ready || !git_recorded { io.error("error[OPENC-DEPENDENCY]: Git is required for repository/release checks; add Git to PATH or pass --git-exe=ABSOLUTE-GIT.exe\n"); return false; }
    DBuffer launch_proof = d_buffer_create(16384); ptr byte launch_owner = reinterpret(ptr byte, &launch_proof); scope d_buffer_destroy_owner(launch_owner);
    bool launch_ready = sh39_workflow_launch_contract(process.executable_path(), options.root, launch_proof);
    text launch_path = sh39_workflow_join(directory, "controller-prerequisite.json");
    bool launch_recorded = launch_proof.ok && sh39_write_new(launch_path, d_buffer_text(launch_proof)); sh28_platform_release_text(launch_path);
    if !launch_ready || !launch_recorded { io.error("error[OPENC-QUALIFICATION]: real qualification-supervisor launch preflight failed before bootstrap\n"); return false; }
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
        sh39_workflow_qualification_profile_json(profile, capture, "full-qualification-orchestrator", false, sh39_workflow_qualification_timeout_ms());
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
    if profile.length == 0 { sh39_workflow_qualification_profile_json(profile, capture, "full-qualification-orchestrator", false, sh39_workflow_qualification_timeout_ms()); }
    text stdout_path = sh39_workflow_join(directory, "qualification.stdout.txt");
    text stderr_path = sh39_workflow_join(directory, "qualification.stderr.txt");
    status stdout_written = file.write_bytes(stdout_path, capture.output.data, capture.output.length);
    status stderr_written = file.write_bytes(stderr_path, capture.errors.data, capture.errors.length);
    DBuffer report = d_buffer_create(65536);
    d_put(report, "{\"schema\":\"openc.sh39.workflow.v1\",\"implementation_language\":\"OpenC\",\"bootstrap_passed\":");
    native_put_bool(report, bootstrapped);
    d_put(report, ",\"source_contracts_passed\":"); native_put_bool(report, source_contracts);
    d_put(report, ",\"independent_git_dependency\":"); d_put(report, d_buffer_text(git_proof));
    d_put(report, ",\"controller_launch_prerequisite\":"); d_put(report, d_buffer_text(launch_proof));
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
    d_put(report, ",\"python_invoked\":false,\"git_invoked\":true,\"git_invoked_for_compilation\":false,\"c_toolchain_invoked\":false,\"gui_qualified\":false,\"status\":");
    bool success = bootstrapped && qualified && profile_valid && profile.ok && stdout_written.ok && stderr_written.ok;
    sh39_put_status(report, success); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(sh39_workflow_join(directory, "workflow.json"), d_buffer_text(report));
    d_buffer_destroy(report); d_buffer_destroy(command); d_buffer_destroy(compiler_hash); d_buffer_destroy(freeze_hash);
    d_buffer_destroy(bootstrap_hash); d_buffer_destroy(qualification_hash); d_buffer_destroy(profile);
    d_buffer_destroy(capture.output); d_buffer_destroy(capture.errors);
    return success && written;
}
