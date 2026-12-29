import system.memory;
import system.text;

unsafe bool sh39_core_capture_ok(ref Sh39Capture capture, usize private_limit, usize working_set_limit, usize output_limit) {
    return capture.launched && capture.complete && capture.guarded_before_execution && capture.exit_observed && !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded && capture.output.ok && capture.errors.ok && capture.peak_private <= private_limit && capture.peak_job_private <= private_limit && capture.peak_working_set <= working_set_limit && capture.output.length + capture.errors.length <= output_limit;
}

unsafe bool sh39_core_run(ref DBuffer command, text directory, usize timeout, usize private_limit, usize working_set_limit, usize output_limit, ref Sh39Capture capture, ref DBuffer observations) {
    if observations.length != 0 { d_put_byte(observations, 44); } d_put(observations, "{\"command\":"); sh39_library_json(observations, d_buffer_text(command));
    bool ran = command.ok && sh39_process_capture_budget(d_buffer_text(command), directory, "", timeout, private_limit, working_set_limit, capture);
    d_put(observations, ",\"measurement\":"); sh39_capture_report(observations, capture); d_put_byte(observations, 125);
    return ran && sh39_core_capture_ok(capture, private_limit, working_set_limit, output_limit);
}

unsafe bool sh39_core_check_project(text compiler, text project, text directory, ref Sh39Capture capture, ref DBuffer observations) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " check"); sh39_library_arg(command, text.concat("--project=", project));
    bool ran = sh39_core_run(command, directory, 60000, 268435456, 134217728, 2097152, capture, observations); d_buffer_destroy(command); return ran;
}

unsafe bool sh39_core_artifact(text compiler, text project, text binary, text mode, text kind, text timing, text directory, usize timeout, usize private_limit, usize working_set_limit, ref Sh39Capture capture, ref DBuffer observations) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " artifact"); sh39_library_arg(command, text.concat("--project=", project));
    sh39_library_arg(command, text.concat("--kind=", kind)); sh39_library_arg(command, text.concat("--output=", binary));
    if mode != "" { sh39_library_arg(command, text.concat("--source-chunks=", mode)); } if timing != "" { sh39_library_arg(command, text.concat("--timings=", timing)); }
    bool ran = sh39_core_run(command, directory, timeout, private_limit, working_set_limit, 2097152, capture, observations); d_buffer_destroy(command); return ran;
}

unsafe bool sh39_core_execute(text binary, text directory, usize timeout, usize private_limit, usize working_set_limit, usize output_limit, ref Sh39Capture capture, ref DBuffer observations) {
    DBuffer bytes = sh39_library_read(binary, 33554432); Sh39PlatformPe image = sh39_platform_pe(bytes); bool valid = image.valid; d_buffer_destroy(bytes); if !valid { return false; }
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, binary); bool ran = sh39_core_run(command, directory, timeout, private_limit, working_set_limit, output_limit, capture, observations); d_buffer_destroy(command); return ran;
}

unsafe bool sh39_core_capture_same(ref Sh39Capture first, ref Sh39Capture second) {
    return first.exit_observed && second.exit_observed && first.exit_code == second.exit_code && sh39_library_same(first.output, second.output) && sh39_library_same(first.errors, second.errors);
}

unsafe bool sh39_core_project(text directory, text name) {
    DBuffer project = d_buffer_create(4096); d_put(project, "{\"name\":"); sh39_library_json(project, name);
    d_put(project, ",\"version\":\"1.0.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"core.fixture\":[\"main.p\"]},\"output_directory\":\"build\"}");
    bool written = sh39_library_write(sh39_library_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return written;
}

unsafe bool sh39_core_disk(text output) {
    ptr byte wide = sh28_platform_utf16(output); if wide == null { return false; } scope memory.free(wide);
    u64 available = 0; u64 total = 0; u64 free_bytes = 0; usize returned = 0;
    usize[4] arguments = {sh28_platform_word(wide), sh28_platform_word(reinterpret(ptr byte, &available)), sh28_platform_word(reinterpret(ptr byte, &total)), sh28_platform_word(reinterpret(ptr byte, &free_bytes))};
    status queried = sh39_host_call("GetDiskFreeSpaceExW", reinterpret(ptr byte, &arguments), 4, returned); return queried.ok && returned != 0 && free_bytes >= 268435456;
}

text sh39_core_authority(text name) {
    if name == "array-initializers" { return "compiler/selfhost/verify_sh27_array_initializers.py"; }
    if name == "indexed-bindings" { return "compiler/selfhost/verify_sh27_indexed_bindings.py"; }
    return "";
}

text sh39_core_authority_hash(text name) {
    if name == "array-initializers" { return "9272ee92738dad063a51ea2e093511e22459d0bea0f96a16a34e22cb23a73180"; }
    if name == "indexed-bindings" { return "9d7a152b9bf086dbbae4edfc03b43a3d5f970478475776da6222b5c29a97348a"; }
    return "";
}

struct Sh39CoreRun { DBuffer bindings; DBuffer observations; Sh39PlatformChecks checks; text output; bool admitted; bool fresh; bool disk; }

unsafe Sh39CoreRun sh39_core_begin(text compiler, text root, text output, text authority, text expected_authority, text unit) {
    Sh39CoreRun run = Sh39CoreRun{bindings = d_buffer_create(2097152), observations = d_buffer_create(16777216), checks = Sh39PlatformChecks{values = d_buffer_create(262144), total = 0, passed = 0}, output = output, admitted = false, fresh = false, disk = false};
    run.admitted = sh39_library_hash(sh39_library_join(root, authority), expected_authority) && sh39_platform_bind(root, authority, run.bindings) && sh39_library_hash_input(compiler, 67108864, run.bindings) && sh39_platform_bind(root, "compiler/selfhost/source/sh39_core_gates.p", run.bindings) && sh39_platform_bind(root, text.concat("compiler/selfhost/source/", unit), run.bindings);
    run.fresh = run.admitted && sh39_library_attributes(output) == 4294967295 && sh39_library_mkdir(output); run.disk = run.fresh && sh39_core_disk(output);
    sh39_platform_check(run.checks, "supplied_compiler_and_fresh_directory", run.fresh); sh39_platform_check(run.checks, "original_disk_headroom", run.disk); return run;
}

unsafe void sh39_core_destroy(ptr byte owner) { ref Sh39CoreRun run = *reinterpret(ptr Sh39CoreRun, owner); d_buffer_destroy(run.bindings); d_buffer_destroy(run.observations); d_buffer_destroy(run.checks.values); }

unsafe bool sh39_core_finish(ref Sh39CoreRun run, text name, ref DBuffer report) {
    sh39_platform_check(run.checks, "compiler_and_bound_inputs_unchanged", run.admitted && sh39_platform_unchanged(run.bindings));
    bool passed = run.disk && run.checks.total == run.checks.passed && run.checks.values.ok && run.observations.ok && report.ok;
    d_put(report, "{\"schema\":\"openc.sh39.core_gate.v1\",\"gate\":"); sh39_library_json(report, name); d_put(report, ",\"authority_executed\":false,\"partial\":"); native_put_bool(report, !run.disk);
    d_put(report, ",\"inputs\":"); sh39_library_bindings_json(report, run.bindings); d_put(report, ",\"checks\":{"); d_put_raw(report, run.checks.values.data, run.checks.values.length);
    d_put(report, "},\"checks_passed\":"); d_put_usize(report, run.checks.passed); d_put(report, ",\"checks_total\":"); d_put_usize(report, run.checks.total); d_put(report, ",\"observations\":["); d_put_raw(report, run.observations.data, run.observations.length);
    d_put(report, "],\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n"); bool written = run.fresh && report.ok && sh39_write_new(sh39_library_join(run.output, "report.json"), d_buffer_text(report)); return passed && written;
}

unsafe bool sh39_core_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    text authority = sh39_core_authority(gate_name); if authority == "" { return false; }
    DBuffer bindings = d_buffer_create(2097152); ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    DBuffer observations = d_buffer_create(16777216); ptr byte observations_owner = reinterpret(ptr byte, &observations); scope d_buffer_destroy_owner(observations_owner);
    Sh39PlatformChecks checks = Sh39PlatformChecks{values = d_buffer_create(262144), total = 0, passed = 0}; ptr byte checks_owner = reinterpret(ptr byte, &checks.values); scope d_buffer_destroy_owner(checks_owner);
    bool admitted = sh39_library_hash(sh39_library_join(root, authority), sh39_core_authority_hash(gate_name)) && sh39_library_hash_input(compiler, 67108864, bindings) && sh39_platform_bind(root, authority, bindings) && sh39_platform_bind(root, "compiler/selfhost/source/sh39_core_gates.p", bindings) && sh39_platform_bind(root, "compiler/selfhost/source/sh39_core_gates_diagnostics.p", bindings);
    bool fresh = admitted && sh39_library_attributes(output) == 4294967295 && sh39_library_mkdir(output);
    sh39_platform_check(checks, "supplied_compiler_and_fresh_directory", fresh);
    bool disk = fresh && sh39_core_disk(output); sh39_platform_check(checks, "original_disk_headroom", disk);
    if disk { sh39_core_diagnostics(compiler, root, output, gate_name, checks, observations, bindings); }
    sh39_platform_check(checks, "compiler_and_bound_inputs_unchanged", admitted && sh39_platform_unchanged(bindings));
    bool passed = disk && checks.total == checks.passed && checks.values.ok && observations.ok && report.ok;
    d_put(report, "{\"schema\":\"openc.sh39.core_gate.v1\",\"gate\":"); sh39_library_json(report, gate_name); d_put(report, ",\"authority\":"); sh39_library_json(report, authority);
    d_put(report, ",\"authority_executed\":false,\"partial\":"); native_put_bool(report, !disk); d_put(report, ",\"inputs\":"); sh39_library_bindings_json(report, bindings);
    d_put(report, ",\"checks\":{"); d_put_raw(report, checks.values.data, checks.values.length); d_put(report, "},\"checks_passed\":"); d_put_usize(report, checks.passed); d_put(report, ",\"checks_total\":"); d_put_usize(report, checks.total);
    d_put(report, ",\"observations\":["); d_put_raw(report, observations.data, observations.length); d_put(report, "],\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = fresh && report.ok && sh39_write_new(sh39_library_join(output, "report.json"), d_buffer_text(report)); return passed && written;
}
