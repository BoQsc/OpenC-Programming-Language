import system.memory;
import system.text;

unsafe void sh39_compiler_observation_json(ref DBuffer report, text command, text compiler_sha, text project, text project_sha, ref Sh39Capture captured) {
    sh39_library_capture_json(report, captured);
    if !report.ok || report.length == 0 || *(report.data + report.length - 1) != cast(byte, 125) { report.ok = false; return; }
    report.length = report.length - 1;
    d_put(report, ",\"partial\":false,\"command\":"); sh39_library_json(report, command);
    DBuffer command_hash = d_buffer_create(64); ptr byte bytes = sh28_pointer(memory.load_usize(reinterpret(ptr byte, &command)));
    winmd_sha256_hex(bytes, text.byte_length(command), command_hash);
    d_put(report, ",\"command_sha256\":"); sh39_library_json(report, d_buffer_text(command_hash)); d_buffer_destroy(command_hash);
    d_put(report, ",\"compiler_sha256\":"); sh39_library_json(report, compiler_sha);
    d_put(report, ",\"project\":"); sh39_library_json(report, project); d_put(report, ",\"project_sha256\":"); sh39_library_json(report, project_sha);
    d_put(report, ",\"exit_observed\":"); native_put_bool(report, captured.exit_observed);
    d_put(report, ",\"private_limit_bytes\":"); d_put_usize(report, captured.private_limit);
    d_put(report, ",\"job_private_limit_bytes\":"); d_put_usize(report, captured.job_private_limit);
    d_put(report, ",\"working_set_limit_bytes\":"); d_put_usize(report, captured.working_set_limit);
    d_put(report, ",\"sample_interval_ms\":"); d_put_usize(report, captured.sample_interval_ms);
    d_put(report, ",\"root_only_process_limit\":"); native_put_bool(report, captured.root_only_process_limit);
    d_put(report, ",\"elapsed_ticks\":"); d_put_usize(report, captured.elapsed_ticks);
    d_put(report, ",\"ticks_per_second\":"); d_put_usize(report, captured.ticks_per_second);
    d_put(report, ",\"output_limit_bytes\":"); d_put_usize(report, captured.output.capacity);
    d_put(report, ",\"stdout_bytes\":"); d_put_usize(report, captured.output.length);
    d_put(report, ",\"stderr_bytes\":"); d_put_usize(report, captured.errors.length); d_put_byte(report, 125);
}

unsafe bool sh39_compiler_observation_shape(text record, text command, text compiler_sha, text project, text project_sha) {
    if !sh39_json_valid(record) || command == "" || !sh39_digest_valid(compiler_sha) || !sh39_digest_valid(project_sha) ||
        sh39_json_field(record, "partial") != "false" || sh39_json_field(record, "launched") != "true" || sh39_json_field(record, "complete") != "true" ||
        sh39_json_field(record, "exit_observed") != "true" || sh39_json_field(record, "exit_code") != "0" ||
        sh39_json_field(record, "guarded_before_execution") != "true" || sh39_json_field(record, "timed_out") != "false" ||
        sh39_json_field(record, "memory_limit_exceeded") != "false" || sh39_json_field(record, "output_exceeded") != "false" ||
        sh39_json_field(record, "root_only_process_limit") != "false" || sh39_json_integer(record, "private_limit_bytes") != 268435456 ||
        sh39_json_integer(record, "job_private_limit_bytes") != 268435456 || sh39_json_integer(record, "working_set_limit_bytes") != 67108864 ||
        sh39_json_integer(record, "sample_interval_ms") != 5 || sh39_json_integer(record, "peak_private_bytes") > 268435456 ||
        sh39_json_integer(record, "peak_job_private_bytes") > 268435456 || sh39_json_integer(record, "peak_working_set_bytes") > 67108864 ||
        !sh39_qualification_text_field(record, "command", command) || !sh39_qualification_text_field(record, "compiler_sha256", compiler_sha) ||
        !sh39_qualification_text_field(record, "project", project) || !sh39_qualification_text_field(record, "project_sha256", project_sha) { return false; }
    usize ticks = sh39_json_integer(record, "elapsed_ticks"); usize frequency = sh39_json_integer(record, "ticks_per_second");
    usize limit = sh39_json_integer(record, "output_limit_bytes"); usize stdout_bytes = sh39_json_integer(record, "stdout_bytes"); usize stderr_bytes = sh39_json_integer(record, "stderr_bytes");
    if ticks == 0 || ticks == ~cast(usize, 0) || frequency == 0 || frequency == ~cast(usize, 0) || limit == 0 || limit > 8388608 ||
        stdout_bytes > limit || stderr_bytes > limit || stdout_bytes + stderr_bytes > limit { return false; }
    DBuffer digest = d_buffer_create(64); ptr byte bytes = sh28_pointer(memory.load_usize(reinterpret(ptr byte, &command)));
    winmd_sha256_hex(bytes, text.byte_length(command), digest);
    bool valid = digest.ok && sh39_qualification_text_field(record, "command_sha256", d_buffer_text(digest)); d_buffer_destroy(digest);
    text raw_output = sh39_json_field(record, "stdout"); text raw_errors = sh39_json_field(record, "stderr");
    DBuffer output = d_buffer_create(text.byte_length(raw_output) + 1); DBuffer errors = d_buffer_create(text.byte_length(raw_errors) + 1);
    valid = valid && sh39_json_string(raw_output, output) && sh39_json_string(raw_errors, errors) && output.length == stdout_bytes && errors.length == stderr_bytes;
    d_buffer_destroy(output); d_buffer_destroy(errors); return valid;
}

unsafe bool sh39_compiler_observation_bound(text record, text command, text compiler, text project) {
    DBuffer image_hash = d_buffer_create(64); DBuffer project_hash = d_buffer_create(64);
    bool bound = cli_workflow_sha256(compiler, image_hash) && cli_workflow_sha256(project, project_hash);
    bool valid = bound && sh39_compiler_observation_shape(record, command, d_buffer_text(image_hash), project, d_buffer_text(project_hash));
    d_buffer_destroy(image_hash); d_buffer_destroy(project_hash); return valid;
}

unsafe bool sh39_compiler_observation_run(text compiler, text project, text command, text root, ref Sh39Capture captured, ref DBuffer report) {
    DBuffer image_hash = d_buffer_create(64); DBuffer project_hash = d_buffer_create(64);
    bool admitted = cli_workflow_sha256(compiler, image_hash) && cli_workflow_sha256(project, project_hash);
    bool ran = admitted && sh39_process_capture(command, root, "", 120000, captured);
    sh39_compiler_observation_json(report, command, d_buffer_text(image_hash), project, d_buffer_text(project_hash), captured);
    bool valid = ran && report.ok && sh39_library_hash(compiler, d_buffer_text(image_hash)) && sh39_library_hash(project, d_buffer_text(project_hash)) &&
        sh39_compiler_capture_valid(captured) && captured.exit_observed && captured.exit_code == 0 &&
        captured.private_limit == 268435456 && captured.job_private_limit == 268435456 && captured.working_set_limit == 67108864 &&
        captured.sample_interval_ms == 5 && !captured.root_only_process_limit;
    d_buffer_destroy(image_hash); d_buffer_destroy(project_hash); return valid;
}
