import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

usize sh39_retained_gate_count(text name) {
    if name == "worker" { return 11; }
    if name == "cli-regression" { return 12; }
    if name == "project-regression" { return 21; }
    if name == "lsp" { return 19; }
    if name == "evaluator" { return 144; }
    if name == "semantic-lsp" { return 23; }
    if name == "script-cli" { return 22; }
    return 0;
}

unsafe bool sh39_retained_gate(text compiler, text root, text output, text name, ref DBuffer report) {
    if name == "worker" { return sh39_worker_gate(compiler, root, output, report); }
    if name == "cli-regression" { return sh39_cli_gate(compiler, root, output, report); }
    if name == "project-regression" { return sh39_project_gate(compiler, root, output, report); }
    if name == "lsp" { return sh39_lsp_gate(compiler, root, output, report); }
    if name == "evaluator" { return sh39_evaluator_gate(compiler, root, output, report); }
    if name == "semantic-lsp" { return sh39_semantic_lsp_gate(compiler, root, output, report); }
    if name == "script-cli" { return sh39_script_cli_gate(compiler, root, output, report); }
    return false;
}

struct Sh39RetainedRun {
    text compiler;
    text root;
    text output;
    text authority;
    text authority_hash;
    DBuffer compiler_hash;
    DBuffer sources;
    usize compiler_bytes;
    usize required;
    usize rows;
    usize completed;
    usize passed;
    usize started;
    usize deadline;
    bool admitted;
    bool fresh;
}

unsafe Sh39RetainedRun sh39_retained_begin(text compiler, text root, text output, text gate,
    text authority, text authority_hash, usize required, ref DBuffer report) {
    Sh39RetainedRun run = Sh39RetainedRun{compiler = compiler, root = root, output = output, authority = authority,
        authority_hash = authority_hash, compiler_hash = d_buffer_create(65), sources = d_buffer_create(8388608),
        compiler_bytes = 0, required = required, rows = 0, completed = 0, passed = 0,
        started = process.monotonic_milliseconds(), deadline = 1800000, admitted = false, fresh = false};
    if gate == "worker" { run.deadline = 900000; }
    if gate == "evaluator" { run.deadline = 1200000; }
    usize bytes;
    status sized = sh39_file_size(compiler, out bytes);
    if sized.ok { run.compiler_bytes = bytes; }
    status created = sh28_template_create_directory(output);
    run.fresh = created.ok;
    run.admitted = created.ok && run.compiler_bytes >= 256 && run.compiler_bytes <= 33554432 &&
        cli_workflow_sha256(compiler, run.compiler_hash) && sh39_hash_matches(sh39_workflow_join(root, authority), authority_hash) &&
        sh39_source_inventory(root, run.sources);
    d_put(report, "{\"schema\":\"openc.sh39.retained_gate.v1\",\"gate\":"); cli_json_text(report, gate);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"legacy_verifier_is_independent_oracle\":false,\"reused_legacy_report\":false,\"selection\":\"\",\"compiler_sha256\":");
    cli_json_text(report, d_buffer_text(run.compiler_hash));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, run.compiler_bytes);
    d_put(report, ",\"verifier_input_limit_bytes\":33554432"); sh39_bootstrap_size_json(report, run.compiler_bytes);
    d_put(report, ",\"authority\":"); cli_json_text(report, authority);
    d_put(report, ",\"authority_sha256\":"); cli_json_text(report, authority_hash);
    d_put(report, ",\"admitted\":"); native_put_bool(report, run.admitted);
    d_put(report, ",\"required_cases\":"); d_put_usize(report, required); d_put(report, ",\"cases\":[");
    return run;
}

unsafe void sh39_retained_destroy_owner(ptr byte owner) {
    if owner == null { return; }
    ref Sh39RetainedRun run = *reinterpret(ptr Sh39RetainedRun, owner);
    d_buffer_destroy(run.compiler_hash); d_buffer_destroy(run.sources);
}

unsafe bool sh39_retained_observe(ref DBuffer command, text cwd, text input, usize timeout, ref Sh39Capture capture) {
    return command.ok && sh39_process_capture(d_buffer_text(command), cwd, input, timeout, capture) &&
        capture.launched && capture.complete && capture.exit_observed && capture.guarded_before_execution &&
        !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded &&
        capture.peak_private <= 268435456 && capture.peak_job_private <= 268435456 && capture.peak_working_set <= 67108864;
}

unsafe void sh39_retained_row(ref Sh39RetainedRun run, text name, ref DBuffer command,
    ref Sh39Capture capture, bool completed, bool passed, ref DBuffer report) {
    sh39_retained_row_extra(run, name, command, capture, completed, passed, "[]", report);
}

unsafe void sh39_retained_row_extra(ref Sh39RetainedRun run, text name, ref DBuffer command,
    ref Sh39Capture capture, bool completed, bool passed, text additional, ref DBuffer report) {
    if run.rows != 0 { d_put(report, ","); }
    d_put(report, "{\"name\":"); cli_json_text(report, name);
    d_put(report, ",\"command\":"); cli_json_text(report, d_buffer_text(command));
    d_put(report, ",\"measurement\":"); if capture.launched { sh39_capture_report(report, capture); } else { d_put(report, "null"); }
    d_put(report, ",\"launch_error\":"); d_put_usize(report, capture.launch_error);
    d_put(report, ",\"additional_measurements\":");
    if sh39_json_valid(additional) { d_put(report, additional); } else { report.ok = false; }
    d_put(report, ",\"completed\":"); native_put_bool(report, completed);
    d_put(report, ",\"passed\":"); native_put_bool(report, passed); d_put(report, "}");
    if completed { run.completed = run.completed + 1; }
    if passed { run.passed = run.passed + 1; }
    run.rows = run.rows + 1;
    io.print("SH-39 retained "); io.print(name); if passed { io.println(": PASS"); } else { io.println(": FAIL"); }
}

unsafe bool sh39_retained_finish(ref Sh39RetainedRun run, usize rows, ref DBuffer report) {
    DBuffer after = d_buffer_create(8388608); ptr byte after_owner = reinterpret(ptr byte, &after); scope d_buffer_destroy_owner(after_owner);
    bool inventoried = false; if run.admitted { inventoried = sh39_source_inventory(run.root, after); }
    bool unchanged = run.admitted && inventoried && d_buffer_text(run.sources) == d_buffer_text(after) &&
        sh39_hash_matches(run.compiler, d_buffer_text(run.compiler_hash)) &&
        sh39_hash_matches(sh39_workflow_join(run.root, run.authority), run.authority_hash);
    bool bindings_written = false;
    if run.fresh && run.sources.ok && after.ok && inventoried {
        bindings_written = sh39_write_new(sh39_workflow_join(run.output, "source-inputs.before.json"), d_buffer_text(run.sources)) &&
            sh39_write_new(sh39_workflow_join(run.output, "source-inputs.after.json"), d_buffer_text(after));
    }
    bool partial = rows != run.required || rows != run.rows || run.completed != run.required;
    usize elapsed = process.monotonic_milliseconds() - run.started;
    bool deadline_met = elapsed <= run.deadline;
    bool success = run.admitted && unchanged && bindings_written && !partial && run.passed == run.required && deadline_met;
    d_put(report, "],\"cases_total\":"); d_put_usize(report, rows);
    d_put(report, ",\"cases_completed\":"); d_put_usize(report, run.completed);
    d_put(report, ",\"cases_passed\":"); d_put_usize(report, run.passed);
    d_put(report, ",\"partial\":"); native_put_bool(report, partial);
    d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"source_inventory_artifacts_written\":"); native_put_bool(report, bindings_written);
    d_put(report, ",\"suite_deadline_ms\":"); d_put_usize(report, run.deadline);
    d_put(report, ",\"suite_elapsed_before_report_publication_ms\":"); d_put_usize(report, elapsed);
    d_put(report, ",\"suite_deadline_met\":"); native_put_bool(report, deadline_met);
    DBuffer bindings_hash = d_buffer_create(65);
    if run.sources.ok { winmd_sha256_hex(run.sources.data, run.sources.length, bindings_hash); }
    d_put(report, ",\"source_bindings_sha256\":"); cli_json_text(report, d_buffer_text(bindings_hash)); d_buffer_destroy(bindings_hash);
    d_put(report, ",\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = run.fresh && report.ok && sh39_write_new(sh39_workflow_join(run.output, "report.json"), d_buffer_text(report));
    return success && written && process.monotonic_milliseconds() - run.started <= run.deadline;
}
