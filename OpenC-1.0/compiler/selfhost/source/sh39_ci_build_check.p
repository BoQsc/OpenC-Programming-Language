import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_ci_table_at(text table, usize index, u8 delimiter) {
    usize start = 0;
    while start < text.byte_length(table) {
        usize end = start; while end < text.byte_length(table) && byte_at_or_zero(table, end) != delimiter { end = end + 1; }
        if index == 0 { return project_slice(table, start, end - start); }
        index = index - 1; start = end + 1;
    }
    return "";
}

text sh39_ci_table_name(text table, usize index) { return sh39_ci_table_at(table, index, 10); }
text sh39_ci_table_value(text table, usize index) { return sh39_ci_table_at(table, index, 0); }

unsafe bool sh39_ci_export(text lines) {
    text filename = sh39_benchmark_revision_environment("GITHUB_OUTPUT");
    if filename == "" { return true; } scope sh28_platform_release_text(filename);
    DBuffer previous = sh39_library_read(filename, 65536); DBuffer output = d_buffer_create(73728);
    bool valid = previous.ok;
    if valid {
        d_put(output, d_buffer_text(previous));
        if output.length != 0 && byte_at_or_zero(d_buffer_text(output), output.length - 1) != 10 { d_put_byte(output, 10); }
        d_put(output, lines);
    }
    status written = status{code = 1};
    if valid && output.ok { written = file.write_text(filename, d_buffer_text(output)); }
    d_buffer_destroy(previous); d_buffer_destroy(output); return valid && written.ok;
}

unsafe bool sh39_ci_build_shape(text source) {
    return sh39_release_object(source, "\nschema\nroot\noutput\ncompiler\nmeasurement\n", 5) &&
        sh39_library_field(source, "schema") == "openc.ci_build_check.v1" &&
        sh39_library_field(source, "root") != "" && sh39_library_field(source, "output") != "" &&
        sh39_library_field(source, "compiler") != "" && sh39_library_field(source, "measurement") != "";
}

unsafe bool sh39_ci_build_measured(text source) {
    if !sh39_release_object(source, "\nschema\ncommand\nmeasurement\n", 3) ||
        sh39_library_field(source, "schema") != "openc.measure.v2" || sh39_library_field(source, "command") == "" { return false; }
    text measured = sh39_library_raw(source, "measurement");
    text rules = "{\"launched\":true,\"supervision_complete\":true,\"guarded_before_execution\":true,\"root_only_process_limit\":false,\"timed_out\":false,\"memory_limit_exceeded\":false,\"output_limit_exceeded\":false,\"exit_code\":0,\"private_limit_bytes\":268435456,\"job_private_limit_bytes\":268435456,\"working_set_limit_bytes\":67108864,\"sample_interval_ms\":5,\"launch_error\":0,\"private_limit_enforcement\":\"hard-inherited-process-before-resume\",\"job_limit_enforcement\":\"hard-job-before-resume\"}";
    if !sh39_ci_release_fields(measured, rules, "{}") { return false; }
    text names = "sampled_peak_private_bytes\0peak_job_private_bytes\0peak_working_set_bytes\0"; usize index = 0;
    while index < 3 {
        usize value = sh39_release_positive(measured, sh39_ci_table_value(names, index)); usize limit = 268435456; if index == 2 { limit = 67108864; }
        if value == 0 || value > limit { return false; } index = index + 1;
    }
    return true;
}

unsafe bool sh39_ci_build_contracts() {
    text request = "{\"schema\":\"openc.ci_build_check.v1\",\"root\":\".\",\"output\":\"receipt.json\",\"compiler\":\"openc.exe\",\"measurement\":\"build.json\"}";
    text valid = "{\"schema\":\"openc.measure.v2\",\"command\":\"build\",\"measurement\":{\"launched\":true,\"supervision_complete\":true,\"guarded_before_execution\":true,\"root_only_process_limit\":false,\"timed_out\":false,\"memory_limit_exceeded\":false,\"output_limit_exceeded\":false,\"exit_code\":0,\"private_limit_bytes\":268435456,\"job_private_limit_bytes\":268435456,\"working_set_limit_bytes\":67108864,\"sample_interval_ms\":5,\"launch_error\":0,\"sampled_peak_private_bytes\":100,\"peak_job_private_bytes\":100,\"peak_working_set_bytes\":100,\"private_limit_enforcement\":\"hard-inherited-process-before-resume\",\"job_limit_enforcement\":\"hard-job-before-resume\"}}";
    bool passed = sh39_ci_build_shape(request) && sh39_ci_build_measured(valid) &&
        sh39_ci_table_name("first\nsecond\n", 0) == "first" && sh39_ci_table_name("first\nsecond\n", 1) == "second" &&
        sh39_ci_table_name("first\nsecond\n", 2) == "" && sh39_ci_table_name("", 0) == "" &&
        sh39_ci_table_value("first\0second\0", 0) == "first" && sh39_ci_table_value("first\0second\0", 1) == "second" &&
        sh39_ci_table_value("first\0second\0", 2) == "" && sh39_ci_table_value("\0last\0", 0) == "" &&
        sh39_ci_table_value("\0last\0", 1) == "last";
    text before = "\"exit_code\":0\0\"exit_code\":0\0\"supervision_complete\":true\0\"guarded_before_execution\":true\0\"timed_out\":false\0\"memory_limit_exceeded\":false\0\"output_limit_exceeded\":false\0\"root_only_process_limit\":false\0\"working_set_limit_bytes\":67108864\0\"schema\":\"openc.measure.v2\"\0";
    text after = "\"exit_code\":1\0\"exit_code\":null\0\"supervision_complete\":false\0\"guarded_before_execution\":false\0\"timed_out\":true\0\"memory_limit_exceeded\":true\0\"output_limit_exceeded\":true\0\"root_only_process_limit\":true\0\"working_set_limit_bytes\":268435456\0\"schema\":\"openc.measure.v2\",\"profile\":\"release-controller\"\0";
    DBuffer changed = d_buffer_create(4096); usize index = 0;
    while index < 10 {
        changed.length = 0; sh39_library_replace(changed, valid, sh39_ci_table_value(before, index), sh39_ci_table_value(after, index));
        passed = passed && changed.ok && !sh39_ci_build_measured(d_buffer_text(changed)); index = index + 1;
    }
    changed.length = 0; sh39_library_replace(changed, request, "\"root\":\".\"", "\"root\":\".\",\"root\":\"other\"");
    passed = passed && changed.ok && !sh39_ci_build_shape(d_buffer_text(changed));
    d_buffer_destroy(changed); return passed;
}

unsafe i32 sh39_ci_build_check_command() {
    if process.argument_count() != 3 { return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 65536);
    if !request.ok || !sh39_ci_build_shape(d_buffer_text(request)) {
        d_buffer_destroy(request); io.error("error[OPENC-CI-BUILD-REQUEST]: invalid build receipt request\n"); return 64;
    }
    text source = d_buffer_text(request);
    text compiler = sh39_decoded_field(source, "compiler"); scope sh28_platform_release_text(compiler);
    text measurement = sh39_decoded_field(source, "measurement"); scope sh28_platform_release_text(measurement);
    text output = sh39_decoded_field(source, "output"); scope sh28_platform_release_text(output);
    DBuffer measured = sh39_library_read(measurement, 16777216); DBuffer digest = d_buffer_create(65); usize bytes;
    status sized = sh39_file_size(compiler, out bytes);
    usize compiler_bytes = 0; if sized.ok { compiler_bytes = bytes; }
    bool valid = measured.ok && sh39_ci_build_measured(d_buffer_text(measured)) && sh39_ci_build_contracts() &&
        sized.ok && compiler_bytes > 0 && compiler_bytes <= sh39_size_target() && cli_workflow_sha256(compiler, digest);
    DBuffer receipt = d_buffer_create(1024); DBuffer exports = d_buffer_create(256);
    if valid {
        d_put(receipt, "{\"schema\":\"openc.ci_build_receipt.v1\",\"scope\":\"build-only-not-qualification\",\"compiler_sha256\":");
        cli_json_text(receipt, d_buffer_text(digest)); d_put(receipt, ",\"compiler_bytes\":"); d_put_usize(receipt, compiler_bytes);
        d_put(receipt, ",\"target_bytes\":12582912,\"status\":\"PASS\"}\n");
        d_put(exports, "compiler_sha256="); d_put(exports, d_buffer_text(digest)); d_put(exports, "\ncompiler_bytes="); d_put_usize(exports, compiler_bytes); d_put_byte(exports, 10);
        valid = receipt.ok && exports.ok && sh39_write_new(output, d_buffer_text(receipt)) && sh39_ci_export(d_buffer_text(exports));
    }
    d_buffer_destroy(request); d_buffer_destroy(measured); d_buffer_destroy(digest); d_buffer_destroy(receipt); d_buffer_destroy(exports);
    if valid { io.println("ci-build-receipt-and-size-ok"); return 0; }
    io.error("error[OPENC-CI-BUILD]: compilation, resource guards, output identity or 12 MiB size check failed\n"); return 1;
}
