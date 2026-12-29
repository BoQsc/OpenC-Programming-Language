import system.memory;
import system.path;
import system.text;

unsafe text sh39_files_join(text left, text right) {
    DBuffer joined = d_buffer_create(text.byte_length(left) + text.byte_length(right) + 2);
    d_put(joined, left); if left != "" { d_put(joined, "/"); } d_put(joined, right); return d_buffer_text(joined);
}

unsafe void sh39_files_bool(ref DBuffer report, bool value) { if value { d_put(report, "true"); } else { d_put(report, "false"); } }
unsafe void sh39_files_status(ref DBuffer report, bool value) { if value { d_put(report, "\"PASS\""); } else { d_put(report, "\"FAIL\""); } }

usize sh39_files_utf8_width(text value, usize index) {
    usize length = text.byte_length(value); if index >= length { return 0; }
    usize first = cast(usize, byte_at_or_zero(value, index)); if first < 128 { return 1; }
    usize width = 0; usize scalar = 0; usize minimum = 0;
    if first >= 194 && first <= 223 { width = 2; scalar = first & 31; minimum = 128; }
    if first >= 224 && first <= 239 { width = 3; scalar = first & 15; minimum = 2048; }
    if first >= 240 && first <= 244 { width = 4; scalar = first & 7; minimum = 65536; }
    if width == 0 || width > length - index { return 0; }
    usize cursor = 1;
    while cursor < width {
        usize next = cast(usize, byte_at_or_zero(value, index + cursor)); if next < 128 || next > 191 { return 0; }
        scalar = scalar * 64 + (next & 63); cursor = cursor + 1;
    }
    if scalar < minimum || scalar > 1114111 || (scalar >= 55296 && scalar <= 57343) { return 0; } return width;
}

unsafe void sh39_files_json(ref DBuffer report, text value) {
    d_put_byte(report, 34); usize index = 0; text digits = "0123456789abcdef";
    while index < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, index);
        if character == 34 || character == 92 { d_put_byte(report, 92); d_put_byte(report, character); }
        else if character < 32 { d_put(report, "\\u00"); d_put_byte(report, byte_at_or_zero(digits, cast(usize, character / 16))); d_put_byte(report, byte_at_or_zero(digits, cast(usize, character % 16))); }
        else if character >= 128 {
            usize width = sh39_files_utf8_width(value, index);
            if width == 0 { d_put(report, "\\ufffd"); }
            else { d_put_slice(report, value, index, width); index = index + width; continue; }
        } else { d_put_byte(report, character); }
        index = index + 1;
    }
    d_put_byte(report, 34);
}

unsafe void sh39_files_hex(ref DBuffer report, ref DBuffer bytes) {
    d_put_byte(report, 34); usize index = 0; text digits = "0123456789abcdef";
    while index < bytes.length {
        usize value = cast(usize, *(bytes.data + index)); d_put_byte(report, byte_at_or_zero(digits, value / 16)); d_put_byte(report, byte_at_or_zero(digits, value % 16)); index = index + 1;
    }
    d_put_byte(report, 34);
}

unsafe void sh39_files_capture_json(ref DBuffer report, ref Sh39Capture captured) {
    d_put(report, "{\"launched\":"); sh39_files_bool(report, captured.launched); d_put(report, ",\"complete\":"); sh39_files_bool(report, captured.complete);
    d_put(report, ",\"guarded_before_execution\":"); sh39_files_bool(report, captured.guarded_before_execution);
    d_put(report, ",\"timed_out\":"); sh39_files_bool(report, captured.timed_out); d_put(report, ",\"memory_limit_exceeded\":"); sh39_files_bool(report, captured.memory_exceeded);
    d_put(report, ",\"output_exceeded\":"); sh39_files_bool(report, captured.output_exceeded); d_put(report, ",\"exit_code\":");
    if captured.exit_code < 0 { d_put(report, "-"); d_put_usize(report, cast(usize, -cast(i64, captured.exit_code))); } else { d_put_usize(report, cast(usize, captured.exit_code)); }
    d_put(report, ",\"elapsed_ms\":"); d_put_usize(report, captured.elapsed_ms); d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, captured.peak_private);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, captured.peak_job_private); d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, captured.peak_working_set);
    d_put(report, ",\"stdout\":"); sh39_files_json(report, d_buffer_text(captured.output)); d_put(report, ",\"stderr\":"); sh39_files_json(report, d_buffer_text(captured.errors));
    d_put(report, ",\"stdout_hex\":"); sh39_files_hex(report, captured.output); d_put(report, ",\"stderr_hex\":"); sh39_files_hex(report, captured.errors); d_put(report, "}");
}

bool sh39_files_captured(ref Sh39Capture captured, usize private_limit, usize output_limit) {
    return captured.launched && captured.complete && captured.guarded_before_execution && !captured.timed_out &&
        !captured.memory_exceeded && !captured.output_exceeded && captured.output.ok && captured.errors.ok &&
        captured.peak_private > 0 && captured.peak_job_private > 0 && captured.peak_working_set > 0 &&
        captured.peak_private <= private_limit && captured.peak_job_private <= private_limit && captured.peak_working_set <= 67108864 &&
        captured.output.length + captured.errors.length <= output_limit;
}

unsafe bool sh39_files_matches_digest(ref Sh39FilesHost host, text filename, text wanted, usize limit) {
    DBuffer digest = d_buffer_create(65); usize bytes = 0;
    bool okay = sh39_files_digest(host, filename, limit, digest, bytes) && d_buffer_text(digest) == wanted; d_buffer_destroy(digest); return okay;
}

unsafe bool sh39_files_project(ref Sh39FilesHost host, text directory) {
    DBuffer project = d_buffer_create(4096);
    d_put(project, "{\"name\":\"retained-files-gate\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[\"main.p\"]");
    text[6] modules = {"file", "io", "memory", "path", "process", "text"}; usize index = 0;
    while index < 6 {
        d_put(project, ",\"system."); d_put(project, modules[index]); d_put(project, "\":[\"@openc/standard_library/system."); d_put(project, modules[index]);
        d_put(project, "/source/"); d_put(project, modules[index]); d_put(project, ".p\"]"); index = index + 1;
    }
    d_put(project, "}}"); bool okay = sh39_files_write(host, sh39_files_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return okay;
}

unsafe void sh39_files_command_arg(ref DBuffer command, text argument) { d_put(command, " "); native_put_quoted(command, argument); }

unsafe void sh39_files_build_command(ref DBuffer command, text compiler, text directory) {
    native_put_quoted(command, compiler); d_put(command, " build");
    DBuffer project = d_buffer_create(text.byte_length(directory) + 64); d_put(project, "--project="); d_put(project, sh39_files_join(directory, "openc.project.json")); sh39_files_command_arg(command, d_buffer_text(project));
    project.length = 0; d_put(project, "--output="); d_put(project, sh39_files_join(directory, "program.exe")); sh39_files_command_arg(command, d_buffer_text(project)); d_put(command, " --no-cache"); d_buffer_destroy(project);
}

unsafe void sh39_files_input(text name, ref DBuffer result) {
    if name == "chunk-input" { d_put(result, "chunk"); d_put_byte(result, 0); d_put(result, "bytes"); }
    if name == "line-input" { d_put(result, "世界🙂\r\n\nlast"); }
    if name == "invalid-input" { d_put_byte(result, 255); d_put_byte(result, 10); }
    if name == "line-limit" { usize index = 0; while index < 65537 { d_put_byte(result, 120); index = index + 1; } d_put_byte(result, 10); }
}

unsafe void sh39_files_expected_output(bool legacy, usize index, bool script, ref DBuffer result) {
    d_put(result, sh39_files_expected(legacy, index));
    if legacy && script && sh39_files_name(legacy, index) != "process-exit" { d_put(result, "test-exit=0\n"); }
}

unsafe void sh39_files_command_json(ref DBuffer report, ref DBuffer command) {
    d_put(report, "{\"command\":"); sh39_files_json(report, d_buffer_text(command));
    DBuffer digest = d_buffer_create(65); winmd_sha256_hex(command.data, command.length, digest);
    d_put(report, ",\"command_sha256\":"); sh39_files_json(report, d_buffer_text(digest)); d_put(report, "}"); d_buffer_destroy(digest);
}
