import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe text sh39_stage_path(text directory, usize generation) {
    DBuffer name = d_buffer_create(text.byte_length(directory) + 64);
    d_put(name, directory); d_put(name, "/stage"); d_put_usize(name, generation); d_put(name, "/openc.exe");
    return d_buffer_text(name);
}

unsafe bool sh39_native_record_valid(text source) {
    return sh39_json_valid(source) && sh39_json_field(source, "status") == "\"PASS\"" &&
        sh39_json_field(source, "backend") == "\"openc-x64-pe32\"" &&
        sh39_json_field(source, "dmd_invoked") == "false" &&
        sh39_json_field(source, "dub_invoked") == "false" &&
        sh39_json_field(source, "python_invoked") == "false" &&
        sh39_json_field(source, "tinycc_invoked") == "false" &&
        sh39_json_field(source, "external_assembler_invoked") == "false" &&
        sh39_json_field(source, "external_linker_invoked") == "false";
}

unsafe bool sh39_bootstrap_run(ref Sh39Options options) {
    if options.seed == "" {
        options.seed = cli_self_executable();
        DBuffer running_hash = d_buffer_create(65);
        if !cli_workflow_sha256(options.seed, running_hash) { d_buffer_destroy(running_hash); return false; }
        options.seed_hash = d_buffer_text(running_hash);
    }
    if !sh39_digest_valid(options.seed_hash) || !sh39_hash_matches(options.seed, options.seed_hash) ||
        options.freeze == "" || !sh39_frozen_matches(options.root, options.freeze) { return false; }
    DBuffer freeze_hash = d_buffer_create(65);
    if !cli_workflow_sha256(options.freeze, freeze_hash) { d_buffer_destroy(freeze_hash); return false; }
    text input_directory = sh39_workflow_join(options.output, "input");
    cli_release_ensure_directory(input_directory);
    DBuffer snapshot = d_buffer_create(1048576);
    bool passed = sh39_bootstrap_snapshot(options.root, input_directory, true, snapshot);
    DBuffer project_hash = d_buffer_create(65);
    text project = sh39_workflow_join(input_directory, "openc.project.json");
    passed = passed && cli_workflow_sha256(project, project_hash);
    DBuffer report = d_buffer_create(8388608);
    d_put(report, "{\"schema\":\"openc.sh39.native_bootstrap.v1\",\"implementation_language\":\"OpenC\",\"partial\":false,\"requested_generations\":20,\"fixed_point_range\":[2,20],\"legacy_pinned_bridge_requalified\":false,\"seed\":");
    cli_json_text(report, options.seed);
    d_put(report, ",\"seed_sha256\":"); cli_json_text(report, options.seed_hash);
    d_put(report, ",\"source_freeze\":"); cli_json_text(report, options.freeze);
    d_put(report, ",\"source_freeze_sha256\":"); cli_json_text(report, d_buffer_text(freeze_hash));
    d_put(report, ",\"project\":"); cli_json_text(report, project);
    d_put(report, ",\"project_sha256\":"); cli_json_text(report, d_buffer_text(project_hash));
    d_put(report, ",\"stages\":[");
    text compiler = options.seed;
    text previous_hash = options.seed_hash;
    DBuffer fixed_hash = d_buffer_create(65);
    usize generation = 1;
    while passed && generation <= 20 {
        snapshot.length = 0;
        passed = sh39_bootstrap_snapshot(options.root, input_directory, false, snapshot) &&
            sh39_frozen_matches(options.root, options.freeze) && sh39_hash_matches(compiler, previous_hash);
        if !passed { break; }
        text executable = sh39_stage_path(options.output, generation);
        status created = sh28_template_create_directory(path.directory(executable));
        if !created.ok { passed = false; break; }
        DBuffer command = d_buffer_create(32768);
        cli_workflow_command_start(command, compiler, "build");
        cli_workflow_command_named_argument(command, "--project=", project);
        cli_workflow_command_named_argument(command, "--output=", executable);
        cli_workflow_command_argument(command, "--no-cache");
        io.print("SH-39 native generation "); io.println(generation);
        Sh39Measurement measured = sh39_run_measured(d_buffer_text(command), 900000);
        DBuffer digest = d_buffer_create(65);
        usize bytes = 0;
        bool built = command.ok && measured.guarded && measured.exit_code == 0 &&
            measured.private_bytes != 0 && measured.working_set_bytes != 0 &&
            sh39_executable_identity(executable, digest, bytes);
        DBuffer record_path = d_buffer_create(text.byte_length(executable) + 12);
        d_put(record_path, executable); d_put(record_path, ".build.json");
        text record;
        status record_read = file.read_text(d_buffer_text(record_path), out record);
        bool record_ok = false;
        if record_read.ok { record_ok = sh39_native_record_valid(record); }
        built = built && record_ok;
        if generation == 2 && built { d_put(fixed_hash, d_buffer_text(digest)); }
        if generation >= 2 { built = built && fixed_hash.ok && d_buffer_text(digest) == d_buffer_text(fixed_hash); }
        snapshot.length = 0;
        passed = built && sh39_bootstrap_snapshot(options.root, input_directory, false, snapshot) &&
            sh39_frozen_matches(options.root, options.freeze) && sh39_hash_matches(compiler, previous_hash);
        if generation != 1 { d_put(report, ","); }
        d_put(report, "{\"generation\":"); d_put_usize(report, generation);
        d_put(report, ",\"input_sha256\":"); cli_json_text(report, previous_hash);
        d_put(report, ",\"executable\":"); cli_json_text(report, executable);
        d_put(report, ",\"sha256\":"); cli_json_text(report, d_buffer_text(digest));
        d_put(report, ",\"bytes\":"); d_put_usize(report, bytes);
        sh39_bootstrap_size_json(report, bytes);
        d_put(report, ",\"command\":"); cli_json_text(report, d_buffer_text(command));
        d_put(report, ",\"measurement\":"); sh39_measurement_json(report, measured);
        d_put(report, ",\"native_build_record\":");
        if record_read.ok {
            if record_ok { d_put(report, record); } else { d_put(report, "null"); }
        } else { d_put(report, "null"); }
        d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}");
        if record_read.ok { sh28_platform_release_text(record); }
        if measured.status_code == 0 { sh28_platform_release_text(measured.output); }
        d_buffer_destroy(record_path);
        d_buffer_destroy(command);
        if previous_hash != options.seed_hash { sh28_platform_release_text(previous_hash); }
        previous_hash = d_buffer_text(digest);
        compiler = executable;
        generation = generation + 1;
    }
    passed = passed && generation == 21 && sh39_frozen_matches(options.root, options.freeze);
    d_put(report, "],\"byte_exact_fixed_point_2_through_20\":"); native_put_bool(report, passed);
    d_put(report, ",\"compiler\":"); cli_json_text(report, compiler);
    d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, previous_hash);
    d_put(report, ",\"python_invoked\":false,\"git_invoked\":false,\"c_toolchain_invoked\":false,\"status\":");
    sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(sh39_workflow_join(options.output, "bootstrap.json"), d_buffer_text(report));
    d_buffer_destroy(report); d_buffer_destroy(snapshot); d_buffer_destroy(fixed_hash);
    d_buffer_destroy(project_hash); d_buffer_destroy(freeze_hash);
    if previous_hash != options.seed_hash { sh28_platform_release_text(previous_hash); }
    return passed && written;
}

unsafe i32 sh39_bootstrap_command() {
    Sh39Options options = sh39_options();
    if !sh39_parse_options(options) || options.inventory_only || options.bootstrap != "" || options.gate != "" || options.baseline != "" ||
        (!options.freeze_only && options.freeze == "") ||
        (options.seed != "" && !sh39_digest_valid(options.seed_hash)) {
        io.error("usage: openc tool bootstrap --root=ROOT --output=FRESH-DIRECTORY (--freeze-source | --source-freeze=FILE [--seed=EXE --seed-sha256=SHA256])\n");
        return 64;
    }
    cli_release_ensure_directory(path.directory(options.output));
    status created = sh28_template_create_directory(options.output);
    if !created.ok { io.error("error: fresh bootstrap output directory required\n"); return 1; }
    bool passed = false;
    if options.freeze_only { passed = sh39_freeze_source(options.root, sh39_workflow_join(options.output, "source-freeze.json")); }
    else { passed = sh39_bootstrap_run(options); }
    if passed { io.println("SH-39 bootstrap: PASS"); return 0; }
    io.error("SH-39 bootstrap: FAIL (no qualification claim)\n");
    return 1;
}
