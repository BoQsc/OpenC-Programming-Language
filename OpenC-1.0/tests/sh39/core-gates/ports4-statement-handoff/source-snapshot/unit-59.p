import system.file;
import system.memory;
import system.process;
import system.text;

struct Sh39Measurement {
    bool guarded;
    bool exit_observed;
    i32 status_code;
    i32 exit_code;
    usize private_bytes;
    usize working_set_bytes;
    usize elapsed_milliseconds;
    text output;
}

unsafe Sh39Measurement sh39_run_measured(text command, usize timeout) {
    usize started = process.monotonic_milliseconds();
    i32 exit_code;
    text output;
    usize private_bytes;
    usize working_set_bytes;
    status ran = cli_process_run_measured(command, timeout, out exit_code, out output, out private_bytes, out working_set_bytes);
    Sh39Measurement result = Sh39Measurement{guarded = false, exit_observed = false, status_code = ran.code, exit_code = 0,
        private_bytes = 0, working_set_bytes = 0,
        elapsed_milliseconds = process.monotonic_milliseconds() - started, output = ""};
    if ran.ok {
        result.guarded = private_bytes <= 268435456 && working_set_bytes <= 67108864;
        result.exit_observed = true;
        result.exit_code = exit_code;
        result.private_bytes = private_bytes;
        result.working_set_bytes = working_set_bytes;
        result.output = output;
    }
    return result;
}

unsafe void sh39_measurement_json(ref DBuffer report, ref Sh39Measurement measured) {
    d_put(report, "{\"runner\":\"cli_process_run_measured\",\"native_guard_contract\":\"suspended child assigned to 256MiB process/job before resume; 64MiB sampled working-set; 4MiB combined capture\",\"guard_succeeded\":");
    native_put_bool(report, measured.guarded);
    d_put(report, ",\"status_code\":"); sh39_workflow_put_i32(report, measured.status_code);
    d_put(report, ",\"exit_observed\":"); native_put_bool(report, measured.exit_observed);
    d_put(report, ",\"exit_code\":");
    if measured.exit_observed { sh39_workflow_put_i32(report, measured.exit_code); }
    else { d_put(report, "null"); }
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, measured.private_bytes);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, measured.working_set_bytes);
    d_put(report, ",\"elapsed_milliseconds\":"); d_put_usize(report, measured.elapsed_milliseconds);
    d_put(report, ",\"output\":"); cli_json_text(report, measured.output);
    d_put(report, "}");
}

unsafe bool sh39_executable_identity(text filename, ref DBuffer digest, ref usize bytes) {
    ptr byte data;
    usize length;
    status loaded = file.read_bytes_raw(filename, out data, out length);
    if !loaded.ok { return false; }
    bool valid = length >= 256;
    if valid {
        usize pe = cli_pe_u32(data, length, 60, valid);
        valid = valid && cli_pe_u16(data, length, 0, valid) == 23117 &&
            cli_pe_u32(data, length, pe, valid) == 17744 &&
            cli_pe_u16(data, length, pe + 4, valid) == 34404 &&
            cli_pe_u16(data, length, pe + 24, valid) == 523;
    }
    if valid { winmd_sha256_hex(data, length, digest); }
    bytes = length;
    memory.free(data);
    return valid && digest.ok && sh39_digest_valid(d_buffer_text(digest));
}

unsafe void sh39_bootstrap_size_json(ref DBuffer report, usize bytes) {
    d_put(report, ",\"size_goal_bytes\":12582912,\"revision_warning_bytes\":20971520,\"size_goal_met\":");
    native_put_bool(report, bytes <= 12582912);
    d_put(report, ",\"size_goal_deviation_bytes\":");
    usize deviation = 0;
    if bytes > 12582912 { deviation = bytes - 12582912; }
    d_put_usize(report, deviation);
    d_put(report, ",\"architecture_revision_required\":"); native_put_bool(report, bytes >= 20971520);
}

unsafe bool sh39_measurement_valid(text source) {
    return sh39_json_field(source, "guard_succeeded") == "true" &&
        sh39_json_field(source, "runner") == "\"cli_process_run_measured\"" &&
        sh39_json_field(source, "exit_observed") == "true" &&
        sh39_json_integer(source, "status_code") == 0 &&
        sh39_json_integer(source, "exit_code") == 0 &&
        sh39_json_integer(source, "peak_private_bytes") > 0 &&
        sh39_json_integer(source, "peak_private_bytes") <= 268435456 &&
        sh39_json_integer(source, "peak_working_set_bytes") > 0 &&
        sh39_json_integer(source, "peak_working_set_bytes") <= 67108864;
}
