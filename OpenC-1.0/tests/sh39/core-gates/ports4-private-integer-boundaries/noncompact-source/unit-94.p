import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39ContentGate {
    text compiler;
    text root;
    text output;
    DBuffer observations;
    usize assertions;
    usize failures;
    usize commands;
}

unsafe void sh39_content_gate_assert(ref Sh39ContentGate gate, bool passed, text name) {
    if gate.assertions != 0 { d_put(gate.observations, ","); }
    d_put(gate.observations, "{\"assertion\":"); cli_json_text(gate.observations, name);
    d_put(gate.observations, ",\"passed\":"); native_put_bool(gate.observations, passed); d_put(gate.observations, "}");
    gate.assertions = gate.assertions + 1;
    if !passed { gate.failures = gate.failures + 1; }
}

unsafe bool sh39_content_gate_write(text path, text value) {
    status written = file.write_text(path, value); return written.ok;
}

unsafe bool sh39_content_gate_read(text path, usize limit, ref DBuffer buffer) {
    ptr byte data; usize length;
    status loaded = cli_coff_read_bounded_object(path, limit, out data, out length);
    if !loaded.ok { return false; }
    d_put_raw(buffer, data, length); memory.free(data); return buffer.ok;
}

unsafe bool sh39_content_gate_path_safe(text root, text relative) {
    if !sh39_relative_safe(relative) { return false; }
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; }
    scope sh28_platform_library_close(kernel);
    usize function = sh39_content_gate_export(kernel, "GetFileAttributesW"); if function == 0 { return false; }
    text full = sh39_resources_join(root, relative); DBuffer prefix = d_buffer_create(text.byte_length(full) + 1);
    ptr byte owner = reinterpret(ptr byte, &prefix); scope d_buffer_destroy_owner(owner);
    usize index = 0;
    while index <= text.byte_length(full) {
        u8 value = byte_at_or_zero(full, index);
        if index == text.byte_length(full) || value == 47 || value == 92 {
            if prefix.length != 0 && d_buffer_text(prefix) != "." && !(prefix.length == 2 && byte_at_or_zero(d_buffer_text(prefix), 1) == 58) {
                ptr byte wide = sh28_platform_utf16(d_buffer_text(prefix)); if wide == null { return false; }
                usize bits = sh39_content_gate_call(function, 1, sh28_platform_word(wide), 0, 0, 0, 0, 0) & 4294967295; memory.free(wide);
                if bits == 4294967295 || (bits & 1024) != 0 || (index == text.byte_length(full) && (bits & 16) != 0) { return false; }
            }
        }
        if index < text.byte_length(full) { d_put_byte(prefix, value); } index = index + 1;
    }
    return prefix.ok;
}

unsafe bool sh39_content_gate_copy(text source, text target) {
    DBuffer bytes = d_buffer_create(33554432);
    bool loaded = bytes.data != null && sh39_content_gate_read(source, 33554432, bytes);
    bool copied = false;
    if loaded { status written = file.write_bytes(target, bytes.data, bytes.length); copied = written.ok; }
    d_buffer_destroy(bytes); return copied;
}

unsafe bool sh39_content_gate_identity(ref Sh39ContentGate gate, ref DBuffer digest, bool observe) {
    DBuffer image = d_buffer_create(33554432);
    bool valid = image.data != null && sh39_content_gate_read(gate.compiler, 33554432, image) && sh39_content_gate_pe(image);
    if valid { winmd_sha256_hex(image.data, image.length, digest); valid = digest.ok; }
    if observe {
        if gate.assertions != 0 { d_put(gate.observations, ","); }
        d_put(gate.observations, "{\"assertion\":\"complete compiler identity and SH39 size policy\",\"passed\":"); native_put_bool(gate.observations, valid);
        d_put(gate.observations, ",\"compiler_bytes\":"); d_put_usize(gate.observations, image.length);
        d_put(gate.observations, ",\"compiler_sha256\":"); cli_json_text(gate.observations, d_buffer_text(digest));
        d_put(gate.observations, ",\"verifier_input_limit_bytes\":33554432,\"size_goal_bytes\":12582912,\"revision_warning_bytes\":20971520,\"size_goal_met\":");
        native_put_bool(gate.observations, valid && image.length <= 12582912);
        usize deviation = 0; if image.length > 12582912 { deviation = image.length - 12582912; }
        d_put(gate.observations, ",\"size_goal_deviation_bytes\":"); d_put_usize(gate.observations, deviation);
        d_put(gate.observations, ",\"architecture_revision_required\":"); native_put_bool(gate.observations, image.length >= 20971520);
        d_put(gate.observations, "}"); gate.assertions = gate.assertions + 1; if !valid { gate.failures = gate.failures + 1; }
    }
    d_buffer_destroy(image); return valid;
}

unsafe void sh39_content_gate_argument(ref DBuffer command, text value) {
    d_put(command, " "); native_put_quoted(command, value);
}

unsafe void sh39_content_gate_named(ref DBuffer command, text name, text value) {
    DBuffer argument = d_buffer_create(text.byte_length(name) + text.byte_length(value) + 1);
    d_put(argument, name); d_put(argument, value); sh39_content_gate_argument(command, d_buffer_text(argument)); d_buffer_destroy(argument);
}

unsafe bool sh39_content_gate_run(ref Sh39ContentGate gate, ref DBuffer command, text directory, text input,
    i32 expected, usize timeout, ref DBuffer stdout, ref DBuffer stderr) {
    Sh39Capture captured = sh39_capture_create(4194304);
    ptr byte owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(owner);
    bool completed = command.ok && sh39_process_capture(d_buffer_text(command), directory, input, timeout, captured);
    bool passed = completed && captured.launched && captured.complete && captured.exit_observed && captured.guarded_before_execution &&
        !captured.timed_out && !captured.memory_exceeded && !captured.output_exceeded &&
        captured.output.ok && captured.errors.ok && captured.exit_code == expected &&
        captured.peak_private <= 268435456 && captured.peak_job_private <= 268435456 &&
        captured.peak_working_set <= 67108864 && captured.output.length + captured.errors.length <= 4194304;
    if gate.assertions != 0 { d_put(gate.observations, ","); }
    d_put(gate.observations, "{\"command\":"); cli_json_text(gate.observations, d_buffer_text(command));
    d_put(gate.observations, ",\"cwd\":"); cli_json_text(gate.observations, directory);
    d_put(gate.observations, ",\"passed\":"); native_put_bool(gate.observations, passed);
    d_put(gate.observations, ",\"measurement\":"); sh39_capture_report(gate.observations, captured); d_put(gate.observations, "}");
    gate.assertions = gate.assertions + 1; gate.commands = gate.commands + 1;
    if !passed { gate.failures = gate.failures + 1; }
    d_put_raw(stdout, captured.output.data, captured.output.length); d_put_raw(stderr, captured.errors.data, captured.errors.length);
    return passed && stdout.ok && stderr.ok;
}

unsafe bool sh39_content_gate_execute(ref Sh39ContentGate gate, ref DBuffer command, text directory, i32 expected, text token) {
    DBuffer stdout = d_buffer_create(4194304); DBuffer stderr = d_buffer_create(4194304);
    bool passed = sh39_content_gate_run(gate, command, directory, "", expected, 180000, stdout, stderr);
    if token != "" { passed = passed && native_contains(d_buffer_text(stdout), token); sh39_content_gate_assert(gate, passed, token); }
    d_buffer_destroy(stdout); d_buffer_destroy(stderr); return passed;
}

unsafe bool sh39_content_gate_finish(ref Sh39ContentGate gate, text name, ref DBuffer report) {
    bool passed = gate.failures == 0 && gate.assertions != 0 && gate.observations.ok;
    d_put(report, "{\"schema\":\"openc.sh39.content_gate.v1\",\"gate\":"); cli_json_text(report, name);
    d_put(report, ",\"status\":"); if passed { cli_json_text(report, "PASS"); } else { cli_json_text(report, "FAIL"); }
    d_put(report, ",\"assertions\":"); d_put_usize(report, gate.assertions);
    d_put(report, ",\"failures\":"); d_put_usize(report, gate.failures);
    d_put(report, ",\"commands\":"); d_put_usize(report, gate.commands);
    d_put(report, ",\"observations\":["); d_put(report, d_buffer_text(gate.observations)); d_put(report, "]}\n");
    return report.ok && sh39_content_gate_write(sh39_resources_join(gate.output, "report.json"), d_buffer_text(report)) && passed;
}
