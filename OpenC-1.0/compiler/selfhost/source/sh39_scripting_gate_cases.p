import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

struct Sh39ScriptingCounts {
    usize rows;
    usize passed;
    DBuffer required;
    DBuffer observations;
    usize started;
    usize deadline_milliseconds;
}

unsafe void sh39_scripting_put_observation(ref DBuffer report, text command, ref Sh39ScriptObservation observed) {
    d_put(report, "{\"command\":"); cli_json_text(report, command);
    d_put(report, ",\"guard_succeeded\":"); native_put_bool(report, observed.guarded);
    d_put(report, ",\"exit_observed\":"); native_put_bool(report, observed.exit_observed);
    d_put(report, ",\"exit_code\":");
    if observed.exit_observed { sh39_workflow_put_i32(report, observed.exit_code); }
    else { d_put(report, "null"); }
    d_put(report, ",\"process_id\":");
    if observed.process_id != 0 { d_put_usize(report, observed.process_id); } else { d_put(report, "null"); }
    d_put(report, ",\"prompt_observed_before_input\":"); native_put_bool(report, observed.prompt_observed);
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, observed.private_bytes);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, observed.job_private_bytes);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, observed.working_set_bytes);
    d_put(report, ",\"elapsed_milliseconds\":"); d_put_usize(report, observed.elapsed_milliseconds);
    d_put(report, ",\"elapsed_ticks\":"); d_put_usize(report, observed.elapsed_ticks);
    d_put(report, ",\"ticks_per_second\":"); d_put_usize(report, observed.ticks_per_second);
    d_put(report, ",\"stdout\":"); cli_json_text(report, d_buffer_text(observed.stdout));
    d_put(report, ",\"stderr\":"); cli_json_text(report, d_buffer_text(observed.stderr)); d_put(report, "}");
}

unsafe void sh39_scripting_row_begin(ref Sh39ScriptingCounts counts, text identity, text mode) {
    if counts.rows != 0 { d_put(counts.observations, ","); d_put(counts.required, ","); }
    cli_json_text(counts.required, identity);
    d_put(counts.observations, "{\"id\":"); cli_json_text(counts.observations, identity);
    d_put(counts.observations, ",\"mode\":"); cli_json_text(counts.observations, mode);
    d_put(counts.observations, ",\"observations\":[");
}

unsafe void sh39_scripting_row_end(ref Sh39ScriptingCounts counts, bool passed) {
    d_put(counts.observations, "],\"status\":"); sh39_put_status(counts.observations, passed); d_put(counts.observations, "}");
    counts.rows = counts.rows + 1;
    if passed { counts.passed = counts.passed + 1; }
}

unsafe bool sh39_scripting_compile_rejected(text fixture, text source, text source_path, text mode,
    bool guarded, i32 exit_code, bool artifact_exists, bool effects_valid, text stdout, text stderr) {
    DBuffer expected = d_buffer_create(131074);
    bool declared = sh39_json_string(sh39_json_field(fixture, "stdout"), expected);
    bool valid = declared && guarded && exit_code != 0 && !artifact_exists && effects_valid && stdout == d_buffer_text(expected) &&
        sh39_scripting_diagnostics(fixture, stderr, source, source_path, mode);
    d_buffer_destroy(expected); return valid;
}

unsafe bool sh39_scripting_case(text compiler, text root, text fixture, text mode, text directory, ref Sh28Host host, ref DBuffer observations) {
    if !sh39_scripting_mkdir(host, directory) { return false; }
    DBuffer source = d_buffer_create(65537);
    DBuffer expected = d_buffer_create(131074);
    DBuffer input = d_buffer_create(1048578);
    DBuffer project = d_buffer_create(32768);
    text source_path = sh39_workflow_join(directory, "task.p");
    text program = sh39_workflow_join(directory, "program.exe");
    bool okay = sh39_scripting_source(fixture, source, expected) && sh39_scripting_input(fixture, input);
    DBuffer source_file = d_buffer_create(source.length + 2); d_put(source_file, d_buffer_text(source)); d_put(source_file, "\n");
    okay = okay && sh39_write_new(source_path, d_buffer_text(source_file)) &&
        sh39_scripting_files(sh39_json_field(fixture, "files_before"), directory, true, false, host) &&
        sh39_scripting_project(fixture, root, directory, source_path, project);
    bool compile_error = sh39_json_field(fixture, "kind") == "\"compile-error\"";
    bool runtime_error = sh39_json_field(fixture, "kind") == "\"runtime-error\"";
    bool native_mode = mode == "native-script" || mode == "core";
    DBuffer command = d_buffer_create(131074);
    bool have_observation = false;
    if okay && native_mode {
        sh39_scripting_command(command, compiler, "build");
        if mode == "native-script" { d_put(command, " --script"); }
        if mode == "core" && project.length != 0 {
            DBuffer option = d_buffer_create(project.length + 12); d_put(option, "--project="); d_put(option, d_buffer_text(project));
            sh39_scripting_argument(command, d_buffer_text(option)); d_buffer_destroy(option);
        } else { sh39_scripting_argument(command, source_path); }
        cli_workflow_command_named_argument(command, "--output=", program); d_put(command, " --no-cache");
        DBuffer empty = d_buffer_create(1);
        Sh39ScriptObservation built = sh39_scripting_observe(host, d_buffer_text(command), directory, "build", empty, "", 30000);
        d_buffer_destroy(empty);
        sh39_scripting_put_observation(observations, d_buffer_text(command), built); have_observation = true;
        if compile_error {
            bool effects_valid = sh39_scripting_files(sh39_json_field(fixture, "files_after"), directory, false, false, host) &&
                sh39_scripting_files(sh39_json_field(fixture, "files_absent"), directory, false, true, host);
            okay = command.ok && sh39_scripting_compile_rejected(fixture, d_buffer_text(source), source_path, mode,
                built.guarded, built.exit_code, sh39_scripting_exists(host, program), effects_valid, d_buffer_text(built.stdout), d_buffer_text(built.stderr));
        } else { okay = command.ok && built.guarded && built.exit_code == 0 && sh39_scripting_exists(host, program); }
        sh39_scripting_observation_free(built);
        command.length = 0;
    }
    if okay && !(native_mode && compile_error) {
        if native_mode { sh39_scripting_command(command, program, ""); }
        else {
            sh39_scripting_command(command, compiler, mode);
            if mode == "eval" { sh39_scripting_argument(command, d_buffer_text(source)); }
            else { sh39_scripting_argument(command, source_path); }
        }
        text prompt = sh39_decoded_field(fixture, "prompt");
        Sh39ScriptObservation executed = sh39_scripting_observe(host, d_buffer_text(command), directory, "execution", input, prompt, 30000);
        if have_observation { d_put(observations, ","); }
        sh39_scripting_put_observation(observations, d_buffer_text(command), executed);
        bool success_expected = !compile_error && !runtime_error;
        okay = command.ok && executed.guarded && ((executed.exit_code == 0) == success_expected) &&
            d_buffer_text(executed.stdout) == d_buffer_text(expected) &&
            sh39_scripting_diagnostics(fixture, d_buffer_text(executed.stderr), d_buffer_text(source), source_path, mode);
        if prompt != "" { okay = okay && executed.prompt_observed; sh28_platform_release_text(prompt); }
        sh39_scripting_observation_free(executed);
    }
    okay = okay && sh39_scripting_files(sh39_json_field(fixture, "files_after"), directory, false, false, host) &&
        sh39_scripting_files(sh39_json_field(fixture, "files_absent"), directory, false, true, host);
    d_buffer_destroy(command); d_buffer_destroy(source_file); d_buffer_destroy(source); d_buffer_destroy(expected); d_buffer_destroy(input); d_buffer_destroy(project);
    return okay && observations.ok;
}

unsafe bool sh39_scripting_session(text compiler, text fixture, text directory, ref Sh28Host host, ref DBuffer observations) {
    if !sh39_scripting_mkdir(host, directory) { return false; }
    DBuffer expected = d_buffer_create(1048577);
    DBuffer input = d_buffer_create(1048578);
    bool okay = sh39_json_string(sh39_json_field(fixture, "stdout"), expected) && sh39_scripting_input(fixture, input);
    DBuffer command = d_buffer_create(32768); sh39_scripting_command(command, compiler, "repl");
    Sh39ScriptObservation observed = sh39_scripting_observe(host, d_buffer_text(command), directory, "session", input, "", 30000);
    sh39_scripting_put_observation(observations, d_buffer_text(command), observed);
    okay = okay && command.ok && observed.guarded && observed.exit_code == 0 && d_buffer_text(observed.stdout) == d_buffer_text(expected) &&
        sh39_scripting_diagnostics(fixture, d_buffer_text(observed.stderr), "", "", "repl");
    sh39_scripting_observation_free(observed);
    d_buffer_destroy(command); d_buffer_destroy(input); d_buffer_destroy(expected);
    return okay && observations.ok;
}
