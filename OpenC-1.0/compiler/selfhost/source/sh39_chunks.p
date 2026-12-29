import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39ChunksSample { DBuffer record; DBuffer hash; DBuffer diagnostic; DBuffer machine; usize bytes; usize chosen; bool passed; }

unsafe void sh39_chunks_sample_destroy(ptr byte owner) {
    ref Sh39ChunksSample sample = *reinterpret(ptr Sh39ChunksSample, owner); d_buffer_destroy(sample.record); d_buffer_destroy(sample.hash); d_buffer_destroy(sample.diagnostic); d_buffer_destroy(sample.machine);
}

unsafe bool sh39_chunks_machine(text source, ref DBuffer machine) {
    text footer = "OpenC Windows artifact: FAIL (exe)\n"; usize length = text.byte_length(source); usize suffix = text.byte_length(footer);
    if length <= suffix || sh39_library_slice(source, length - suffix, suffix) != footer { return false; }
    text body = sh39_library_slice(source, 0, length - suffix); if native_contains(body, footer) { return false; }
    d_put(machine, body); return machine.ok && machine.length != 0;
}

unsafe Sh39ChunksSample sh39_chunks_sample(text root, text compiler, text project, text directory, text selection, bool profile_queries, bool default_mode, bool invalid) {
    Sh39ChunksSample sample = Sh39ChunksSample{record = d_buffer_create(4194304), hash = d_buffer_create(65), diagnostic = d_buffer_create(4194304), machine = d_buffer_create(2097152), bytes = 0, chosen = 0, passed = false};
    usize free_bytes = 0; bool ready = cli_release_ensure_directory(path.directory(directory)) && sh39_retention_headroom(path.directory(directory), free_bytes) && sh39_library_mkdir(directory);
    text output = sh39_library_join(directory, "program.exe"); text timing = sh39_library_join(directory, "timings.json"); text artifact = sh39_library_join(directory, "artifact.json");
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); if default_mode { d_put(command, " build"); } else { d_put(command, " artifact --kind=exe"); }
    sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", output); sh39_content_gate_named(command, "--timings=", timing);
    if !default_mode {
        usize subsystem = project_windows_subsystem(project); if subsystem == 0 { command.ok = false; }
        if subsystem == pe32_subsystem_windows_gui() { d_put(command, " --subsystem=windows"); }
        DBuffer manifest = d_buffer_create(32768); if !project_windows_manifest(project, manifest) { command.ok = false; }
        if manifest.length != 0 { sh39_content_gate_named(command, "--manifest=", d_buffer_text(manifest)); } d_buffer_destroy(manifest);
    }
    if !default_mode { sh39_content_gate_named(command, "--source-chunks=", selection); if selection != "1" { sh39_content_gate_named(command, "--report=", artifact); if profile_queries { d_put(command, " --profile-type-queries"); } } }
    Sh39Capture capture = sh39_capture_create(2097152); capture.sample_interval_ms = 10;
    bool ran = ready && command.ok && sh39_process_capture_budget(d_buffer_text(command), root, "", 180000, 536870912, 536870912, capture) && sh39_benchmark_guard_valid(capture, 536870912, 536870912);
    DBuffer timings = sh39_library_read(timing, 2097152); bool accounting = timings.ok && sh39_chunks_accounting(d_buffer_text(timings), selection != "1", selection);
    usize observed; status measured = sh39_file_size(output, out observed); bool exists = measured.ok; if measured.ok { sample.bytes = observed; }
    bool timing_valid = true; if timings.ok { sample.chosen = sh39_chunks_uint(d_buffer_text(timings), "parallel_source_chunks", timing_valid); }
    if invalid {
        sh39_workflow_put_i32(sample.diagnostic, capture.exit_code); d_put_byte(sample.diagnostic, 0); d_put_raw(sample.diagnostic, capture.errors.data, capture.errors.length);
        bool protocol = capture.output.length == 0; if !default_mode { protocol = sh39_chunks_machine(d_buffer_text(capture.output), sample.machine); }
        sample.passed = ran && capture.exit_code != 0 && !exists && capture.errors.length != 0 && protocol && sample.diagnostic.ok && sample.machine.ok;
    } else { sample.passed = ran && capture.exit_code == 0 && accounting && timing_valid && exists && cli_workflow_sha256(output, sample.hash); }
    d_put(sample.record, "{\"command\":"); cli_json_text(sample.record, d_buffer_text(command)); d_put(sample.record, ",\"disk_free_bytes_before\":"); d_put_usize(sample.record, free_bytes);
    d_put(sample.record, ",\"peak_job_private_bytes\":"); d_put_usize(sample.record, capture.peak_job_private); d_put(sample.record, ",\"output_exists\":"); native_put_bool(sample.record, exists); d_put(sample.record, ",\"output_sha256\":"); if sample.hash.length == 64 { cli_json_text(sample.record, d_buffer_text(sample.hash)); } else { d_put(sample.record, "null"); }
    d_put(sample.record, ",\"output_bytes\":"); if exists { d_put_usize(sample.record, sample.bytes); } else { d_put(sample.record, "null"); }
    d_put(sample.record, ",\"compiler_timings\":"); if timings.ok && sh39_json_valid(d_buffer_text(timings)) { d_put(sample.record, d_buffer_text(timings)); } else { d_put(sample.record, "null"); }
    d_put(sample.record, ",\"timing_accounting_valid\":"); native_put_bool(sample.record, accounting); d_put(sample.record, ",\"native_guard\":"); sh39_capture_report(sample.record, capture); sh39_benchmark_revision_flat(sample.record, capture, "");
    d_put(sample.record, ",\"expected_rejection_observed\":"); native_put_bool(sample.record, invalid && sample.passed);
    d_put(sample.record, ",\"passed\":"); native_put_bool(sample.record, !invalid && sample.passed); d_put_byte(sample.record, 125);
    text measurement = sh39_library_join(directory, "measurement.json"); sample.passed = sample.record.ok && sh39_write_new(measurement, d_buffer_text(sample.record)) && sample.passed;
    sh28_platform_release_text(measurement); sh28_platform_release_text(output); sh28_platform_release_text(timing); sh28_platform_release_text(artifact); d_buffer_destroy(command); d_buffer_destroy(timings); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); return sample;
}

unsafe bool sh39_chunks_shape(text request) {
    text chunks = sh39_library_raw(request, "source_chunks"); text profiling = sh39_library_raw(request, "profile_type_queries");
    return sh39_release_object(request, "\nschema\nroot\ncompiler\noutput\nsource_chunks\nprofile_type_queries\n", 6) && sh39_library_field(request, "schema") == "openc.sh39.native_chunks_request.v1" &&
        sh39_library_field(request, "root") != "" && sh39_library_field(request, "compiler") != "" && sh39_library_field(request, "output") != "" && (chunks == "2" || chunks == "4" || chunks == "\"auto\"") && (profiling == "true" || profiling == "false");
}

unsafe bool sh39_chunks_replace_first(text source_path, text needle) {
    DBuffer source = sh39_library_read(source_path, 1048576); DBuffer pattern = d_buffer_create(128); d_put(pattern, needle); usize at = source.length; if source.ok { at = sh39_library_find_bytes(source.data, source.length, pattern); }
    DBuffer changed = d_buffer_create(1048576); bool found = source.ok && pattern.ok && at < source.length;
    if found { d_put_raw(changed, source.data, at); d_put(changed, "value = value + true;"); d_put_raw(changed, source.data + at + pattern.length, source.length - at - pattern.length); }
    bool written = found && changed.ok && sh39_library_put_file(source_path, d_buffer_text(changed)); d_buffer_destroy(source); d_buffer_destroy(pattern); d_buffer_destroy(changed); return written;
}

unsafe bool sh39_chunks_valid_case(text root, text compiler, text project, text directory, text selection, bool profiling, ref DBuffer row) {
    Sh39ChunksSample serial = sh39_chunks_sample(root, compiler, project, sh39_reference_path(directory, "serial"), "1", profiling, false, false); ptr byte serial_owner = reinterpret(ptr byte, &serial); scope sh39_chunks_sample_destroy(serial_owner);
    Sh39ChunksSample chunked = sh39_chunks_sample(root, compiler, project, sh39_reference_path(directory, "chunked"), selection, profiling, false, false); ptr byte chunked_owner = reinterpret(ptr byte, &chunked); scope sh39_chunks_sample_destroy(chunked_owner);
    Sh39ChunksSample defaults = sh39_chunks_sample(root, compiler, project, sh39_reference_path(directory, "default"), "auto", profiling, true, false); ptr byte defaults_owner = reinterpret(ptr byte, &defaults); scope sh39_chunks_sample_destroy(defaults_owner);
    bool exact = serial.passed && chunked.passed && defaults.passed && sh39_library_same(serial.hash, chunked.hash) && sh39_library_same(serial.hash, defaults.hash) && serial.bytes == chunked.bytes && serial.bytes == defaults.bytes && (selection != "auto" || chunked.chosen == defaults.chosen);
    d_put(row, "{\"serial\":"); d_put(row, d_buffer_text(serial.record)); d_put(row, ",\"chunked\":"); d_put(row, d_buffer_text(chunked.record)); d_put(row, ",\"default\":"); d_put(row, d_buffer_text(defaults.record)); d_put(row, ",\"byte_exact\":"); native_put_bool(row, exact); d_put_byte(row, 125); return exact && row.ok;
}

unsafe bool sh39_chunks_invalid_case(text root, text compiler, text project, text directory, text selection, bool profiling, bool repeated, ref DBuffer row) {
    Sh39ChunksSample serial = sh39_chunks_sample(root, compiler, project, sh39_reference_path(directory, "serial"), "1", profiling, false, true); ptr byte serial_owner = reinterpret(ptr byte, &serial); scope sh39_chunks_sample_destroy(serial_owner);
    Sh39ChunksSample defaults = sh39_chunks_sample(root, compiler, project, sh39_reference_path(directory, "default"), "auto", profiling, true, true); ptr byte defaults_owner = reinterpret(ptr byte, &defaults); scope sh39_chunks_sample_destroy(defaults_owner);
    bool exact = serial.passed && defaults.passed && sh39_library_same(serial.diagnostic, defaults.diagnostic) && defaults.machine.length == 0 && serial.machine.length != 0;
    d_put(row, "{\"serial\":"); d_put(row, d_buffer_text(serial.record)); d_put(row, ",\"default\":"); d_put(row, d_buffer_text(defaults.record));
    usize count = 1; if repeated { count = 5; d_put(row, ",\"chunked_repetitions\":["); } else { d_put(row, ",\"chunked\":"); }
    usize index = 0; while index < count {
        DBuffer name = d_buffer_create(64); d_put(name, "chunked-"); d_put_usize(name, index);
        Sh39ChunksSample chunked = sh39_chunks_sample(root, compiler, project, sh39_reference_path(directory, d_buffer_text(name)), selection, profiling, false, true);
        exact = chunked.passed && sh39_library_same(serial.diagnostic, chunked.diagnostic) && sh39_library_same(serial.machine, chunked.machine) && exact;
        if index != 0 { d_put_byte(row, 44); } d_put(row, d_buffer_text(chunked.record)); sh39_chunks_sample_destroy(reinterpret(ptr byte, &chunked)); d_buffer_destroy(name); index = index + 1;
    }
    if repeated { d_put_byte(row, 93); } d_put(row, ",\"diagnostic_contract\":\"identical source stderr and exit; identical private artifact stdout; public build stdout empty\",\"diagnostic_exact\":"); native_put_bool(row, exact); d_put_byte(row, 125); return exact && row.ok;
}

unsafe bool sh39_chunks_run(text request, ref DBuffer report) {
    if !sh39_chunks_shape(request) { return false; }
    text root_input = sh39_decoded_field(request, "root"); text compiler_input = sh39_decoded_field(request, "compiler"); text output_input = sh39_decoded_field(request, "output");
    text root = sh39_workflow_absolute(root_input); text compiler = sh39_workflow_absolute(compiler_input); text output = sh39_workflow_absolute(output_input);
    sh28_platform_release_text(root_input); sh28_platform_release_text(compiler_input); sh28_platform_release_text(output_input);
    if root == "" || compiler == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if compiler != "" { sh28_platform_release_text(compiler); } if output != "" { sh28_platform_release_text(output); } return false; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(compiler); scope sh28_platform_release_text(output);
    text selection = sh39_library_raw(request, "source_chunks"); if selection == "\"auto\"" { selection = "auto"; } bool profiling = sh39_library_raw(request, "profile_type_queries") == "true";
    DBuffer timestamp = d_buffer_create(64); DBuffer stamp = d_buffer_create(64); DBuffer host = d_buffer_create(4096); DBuffer image = d_buffer_create(65); DBuffer executor = d_buffer_create(65); DBuffer bindings = d_buffer_create(65536);
    bool ready = sh39_library_attributes(output) == 4294967295 && cli_release_ensure_directory(path.directory(output)) && sh39_benchmark_revision_clock(timestamp, stamp, host) && cli_workflow_sha256(compiler, image) && cli_workflow_sha256(process.executable_path(), executor);
    text run_root = sh39_benchmark_revision_run_directory(output, d_buffer_text(stamp)); scope sh28_platform_release_text(run_root);
    text golden_path = sh39_reference_path(root, "tests/sh39/retention/source-golden.json"); DBuffer golden = sh39_library_read(golden_path, 1048576);
    text self_project = sh39_reference_path(root, "compiler/selfhost/openc.project.json");
    ready = ready && sh39_library_mkdir(run_root) && sh39_library_mkdir(sh39_reference_path(run_root, "sources")) && golden.ok && sh39_retention_sources(root, golden_path) && sh39_library_hash_input(self_project, 131072, bindings) && sh39_library_hash_input(golden_path, 1048576, bindings) &&
        sh39_library_hash(sh39_reference_path(root, "compiler/selfhost/verify_sh27_native_chunks.py"), "77b1a22e777e33aca12a60770a65befd9169541237f3a3434ed25434ead7f57c");
    DBuffer self_manifest = d_buffer_create(32768); ready = ready && project_windows_manifest(self_project, self_manifest);
    if self_manifest.length != 0 { ready = ready && sh39_library_hash_input(d_buffer_text(self_manifest), 1048576, bindings); } d_buffer_destroy(self_manifest);
    DBuffer rows = d_buffer_create(33554432); usize index = 0; bool passed = ready;
    while ready && index < 5 {
        text name = "selfhost"; if index != 0 { name = sh39_retention_name(index - 1); } text project = self_project;
        text fixture = sh39_reference_path(sh39_reference_path(run_root, "sources"), name); bool fixture_ready = true;
        if index != 0 { fixture_ready = sh39_retention_generate(fixture, index - 1) && sh39_retention_input_valid(fixture, d_buffer_text(golden), index - 1); project = sh39_reference_path(fixture, "openc.project.json"); }
        if index != 0 { d_put_byte(rows, 44); } cli_json_text(rows, name); d_put_byte(rows, 58);
        bool exact = false; if fixture_ready { exact = sh39_chunks_valid_case(root, compiler, project, sh39_reference_path(run_root, name), selection, profiling, rows); } else { d_put(rows, "{\"byte_exact\":false,\"input_generation_failed\":true}"); }
        if index != 0 { fixture_ready = sh39_retention_input_valid(fixture, d_buffer_text(golden), index - 1) && fixture_ready; }
        passed = exact && fixture_ready && passed; io.print(name); io.print(": "); if exact && fixture_ready { io.println("PASS"); } else { io.println("FAIL"); } index = index + 1;
    }
    index = 0;
    while ready && index < 2 {
        text name = "invalid_control_flow"; if index == 1 { name = "two_invalid_control_flow"; }
        text fixture = sh39_reference_path(sh39_reference_path(run_root, "sources"), name); bool prepared = sh39_retention_generate(fixture, 3) && sh39_retention_input_valid(fixture, d_buffer_text(golden), 3);
        if index == 0 { prepared = prepared && sh39_chunks_replace_first(sh39_reference_path(fixture, "source_0002.p"), "value = value + 97;"); }
        else { prepared = prepared && sh39_chunks_replace_first(sh39_reference_path(fixture, "source_0000.p"), "value = value + 4;") && sh39_chunks_replace_first(sh39_reference_path(fixture, "source_0001.p"), "value = value + 2;"); }
        if rows.length != 0 { d_put_byte(rows, 44); } cli_json_text(rows, name); d_put_byte(rows, 58);
        bool exact = false; if prepared { exact = sh39_chunks_invalid_case(root, compiler, sh39_reference_path(fixture, "openc.project.json"), sh39_reference_path(run_root, name), selection, profiling, index == 1, rows); } else { d_put(rows, "{\"diagnostic_exact\":false,\"input_generation_failed\":true}"); }
        passed = exact && passed; io.print(name); io.print(": "); if exact { io.println("PASS"); } else { io.println("FAIL"); } index = index + 1;
    }
    bool unchanged = ready && sh39_hash_matches(compiler, d_buffer_text(image)) && sh39_hash_matches(process.executable_path(), d_buffer_text(executor)) && sh39_platform_unchanged(bindings);
    d_put(report, "{\"schema\":\"openc.sh27.native_source_chunks.v1\",\"implementation_language\":\"OpenC\",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(image)); d_put(report, ",\"executing_tool_sha256\":"); cli_json_text(report, d_buffer_text(executor)); d_put(report, ",\"source_chunks\":"); d_put(report, sh39_library_raw(request, "source_chunks"));
    d_put(report, ",\"execution\":\"explicit serial versus chunked source scheduling\",\"results\":{"); d_put(report, d_buffer_text(rows)); d_put(report, "},\"source_bindings\":"); sh39_library_bindings_json(report, bindings);
    d_put(report, ",\"inputs_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"status\":"); sh39_put_status(report, passed && unchanged); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(output, d_buffer_text(report)); d_buffer_destroy(timestamp); d_buffer_destroy(stamp); d_buffer_destroy(host); d_buffer_destroy(image); d_buffer_destroy(executor); d_buffer_destroy(bindings); d_buffer_destroy(golden); d_buffer_destroy(rows); return passed && unchanged && written;
}

unsafe i32 sh39_chunks_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool native-chunks REQUEST.json\n"); return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 1048576); DBuffer report = d_buffer_create(33554432);
    if !request.ok || !sh39_chunks_shape(d_buffer_text(request)) { d_buffer_destroy(request); d_buffer_destroy(report); return 64; }
    bool passed = sh39_chunks_run(d_buffer_text(request), report); d_buffer_destroy(request); d_buffer_destroy(report); if passed { return 0; } return 1;
}
