import system.memory;
import system.text;

unsafe bool sh39_files_report_shape(text report, bool legacy) {
    usize required = sh39_files_count(legacy) * 2;
    if !sh39_json_valid(report) || sh39_json_field(report, "schema") != "\"openc.sh39.filesystem_gate.v1\"" ||
        sh39_json_field(report, "status") != "\"PASS\"" || sh39_json_field(report, "partial") != "false" ||
        sh39_json_field(report, "libraries") != "\"embedded\"" || sh39_json_field(report, "execution") != "\"both\"" ||
        sh39_json_field(report, "implementation_language") != "\"OpenC\"" || sh39_json_field(report, "python_invoked") != "false" || sh39_json_field(report, "gui") != "false" ||
        sh39_json_field(report, "environment_restored") != "true" || sh39_json_field(report, "source_and_compiler_unchanged") != "true" ||
        sh39_json_integer(report, "cases_total") != required || sh39_json_integer(report, "cases_passed") != required || sh39_json_integer(report, "cases_completed") != required { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_json_field(report, "cases"); usize index = 0;
    while index < required {
        text row = sh39_scripting_next(rows, state); text name = sh39_files_name(legacy, index / 2); text mode = "native"; if index % 2 == 1 { mode = "script"; }
        DBuffer id = d_buffer_create(256); d_put(id, name); d_put_byte(id, 45); d_put(id, mode);
        text displayed = d_buffer_text(id); if legacy { displayed = name; }
        bool valid = id.ok && sh39_qualification_text_field(row, "id", d_buffer_text(id)) && sh39_qualification_text_field(row, "name", displayed) &&
            sh39_qualification_text_field(row, "case_name", name) && sh39_qualification_text_field(row, "mode", mode) && sh39_json_field(row, "status") == "\"PASS\"" &&
            sh39_json_field(row, "security_restored") == "true" && sh39_json_field(row, "source_and_compiler_unchanged") == "true" && sh39_json_field(row, "executed") == "true" &&
            sh39_library_measurement_valid(sh39_json_field(row, "measurement")) && sh39_json_field(sh39_json_field(row, "measurement"), "exit_code") == "0";
        if index % 2 == 0 {
            text measured = sh39_json_field(row, "compiler_measurement");
            valid = valid && sh39_library_measurement_valid(measured) && sh39_json_field(measured, "exit_code") == "0" &&
                sh39_json_field(measured, "exit_observed") == "true" && sh39_json_integer(measured, "private_limit_bytes") == 268435456 &&
                sh39_json_integer(measured, "job_private_limit_bytes") == 268435456 && sh39_json_integer(measured, "working_set_limit_bytes") == 67108864 &&
                sh39_json_integer(measured, "sample_interval_ms") == 5 && sh39_json_field(measured, "root_only_process_limit") == "false";
        } else { valid = valid && sh39_json_field(row, "compiler_measurement") == ""; }
        d_buffer_destroy(id); if !valid { return false; } index = index + 1;
    }
    return !state.failed && sh39_scripting_next(rows, state) == "";
}

unsafe bool sh39_files_report_bound(text report, text compiler, text directory, bool legacy) {
    if !sh39_files_report_shape(report, legacy) { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_json_field(report, "cases"); usize index = 0; bool valid = true;
    while valid && index < sh39_files_count(legacy) * 2 {
        text row = sh39_scripting_next(rows, state);
        DBuffer id = d_buffer_create(256); d_put(id, sh39_files_name(legacy, index / 2)); d_put(id, "-native");
        if index % 2 == 0 { valid = id.ok && sh39_library_build_evidence(row, compiler, sh39_library_join(directory, d_buffer_text(id)), false); }
        d_buffer_destroy(id); index = index + 1;
    }
    return valid && !state.failed;
}
