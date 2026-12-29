import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_out_forward_name(usize index) {
    if index == 0 { return "direct"; }
    if index == 1 { return "local-proof"; }
    if index == 2 { return "nested-value-argument"; }
    if index == 3 { return "reordered"; }
    if index == 4 { return "conditional-return"; }
    if index == 5 { return "missing"; }
    if index == 6 { return "duplicate"; }
    if index == 7 { return "different-local"; }
    if index == 8 { return "wrong-type"; }
    if index == 9 { return "already-initialized"; }
    if index == 10 { return "conditionally-initialized"; }
    if index == 11 { return "read-output-as-input"; }
    if index == 12 { return "nested-carrier"; }
    return "";
}

unsafe void sh39_out_forward_source(usize index, ref DBuffer source) {
    text leaf = "status leaf(out i32 x) { x = 42; return status{code = 0}; }\n";
    text entry = "i32 main() { i32 x; status s = wrap(out x); if !s.ok { return 1; } return x; }\n";
    if index == 0 { d_put(source, leaf); d_put(source, "status wrap(out i32 x) { return leaf(out x); }\n"); d_put(source, entry); }
    if index == 1 { d_put(source, leaf); d_put(source, "status wrap(out i32 x) { status s=leaf(out x); return s; }\n"); d_put(source, entry); }
    if index == 2 { d_put(source, "i32 add(i32 x,i32 y){return x+y;} status leaf(i32 n,out i32 x){x=n;return status{code=0};} status wrap(out i32 x){return leaf(add(19,23),out x);}"); d_put(source, entry); }
    if index == 3 { d_put(source, "status leaf(out i32 x,out i32 y){x=1;y=2;return status{code=0};} status wrap(out i32 x,out i32 y){return leaf(out y,out x);} i32 main(){i32 x;i32 y;status s=wrap(out x,out y);if !s.ok{return 1;}return x*10+y;}"); }
    if index == 4 { d_put(source, leaf); d_put(source, "status wrap(bool flag,out i32 x){if flag{x=7;return status{code=0};}return leaf(out x);} i32 main(){i32 x;status s=wrap(false,out x);if !s.ok{return 1;}return x;}"); }
    if index == 5 { d_put(source, leaf); d_put(source, "status wrap(out i32 x,out i32 y){return leaf(out x);} i32 main(){return 0;}"); }
    if index == 6 { d_put(source, "status leaf(out i32 x,out i32 y){x=1;y=2;return status{code=0};} status wrap(out i32 x,out i32 y){return leaf(out x,out x);} i32 main(){return 0;}"); }
    if index == 7 { d_put(source, leaf); d_put(source, "status wrap(out i32 x){i32 local;return leaf(out local);} i32 main(){return 0;}"); }
    if index == 8 { d_put(source, leaf); d_put(source, "status wrap(out i64 x){return leaf(out x);} i32 main(){return 0;}"); }
    if index == 9 { d_put(source, leaf); d_put(source, "status wrap(out i32 x){x=1;return leaf(out x);} i32 main(){return 0;}"); }
    if index == 10 { d_put(source, leaf); d_put(source, "status wrap(bool flag,out i32 x){if flag{x=1;}return leaf(out x);} i32 main(){return 0;}"); }
    if index == 11 { d_put(source, "status leaf(i32 n,out i32 x){x=n;return status{code=0};} status wrap(out i32 x){return leaf(x,out x);} i32 main(){return 0;}"); }
    if index == 12 { d_put(source, leaf); d_put(source, "status wrap(out i32 x){return status{code=leaf(out x).code};} i32 main(){return 0;}"); }
}

unsafe bool sh39_out_forward_case(text compiler, text directory, usize index, ref Sh28Host host, ref DBuffer observations) {
    if !sh39_scripting_mkdir(host, directory) { return false; }
    DBuffer source = d_buffer_create(4096); sh39_out_forward_source(index, source);
    text source_path = sh39_workflow_join(directory, "main.p");
    text project = sh39_workflow_join(directory, "openc.project.json");
    text executable = sh39_workflow_join(directory, "program.exe");
    bool passed = source.ok && source.length != 0 && sh39_write_new(source_path, d_buffer_text(source)) &&
        sh39_write_new(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"test.main\":[\"main.p\"]}}");
    DBuffer command = d_buffer_create(32768); sh39_scripting_command(command, compiler, "build");
    cli_workflow_command_named_argument(command, "--project=", project); cli_workflow_command_named_argument(command, "--output=", executable);
    d_put(command, " --no-cache");
    DBuffer empty = d_buffer_create(1);
    Sh39ScriptObservation built = sh39_scripting_observe(host, d_buffer_text(command), directory, "build", empty, "", 30000);
    sh39_scripting_put_observation(observations, d_buffer_text(command), built);
    passed = passed && command.ok && built.guarded;
    if index >= 5 {
        passed = passed && built.exit_code == 1 && !sh39_scripting_exists(host, executable) &&
            built.stdout.length == 0 && native_contains(d_buffer_text(built.stderr), "error[OPENC-") &&
            (native_contains(d_buffer_text(built.stderr), "/main.p:") || native_contains(d_buffer_text(built.stderr), "\\main.p:")) &&
            native_contains(d_buffer_text(built.stderr), "\n  | ") && native_contains(d_buffer_text(built.stderr), "^");
    } else {
        passed = passed && built.exit_code == 0 && sh39_scripting_exists(host, executable);
        if passed {
            command.length = 0; sh39_scripting_command(command, executable, "");
            Sh39ScriptObservation executed = sh39_scripting_observe(host, d_buffer_text(command), directory, "execution", empty, "", 10000);
            d_put(observations, ","); sh39_scripting_put_observation(observations, d_buffer_text(command), executed);
            i32 expected_exit = 42; if index == 3 { expected_exit = 21; }
            passed = passed && command.ok && executed.guarded && executed.exit_code == expected_exit && executed.stdout.length == 0 && executed.stderr.length == 0;
            sh39_scripting_observation_free(executed);
        }
    }
    sh39_scripting_observation_free(built); d_buffer_destroy(empty); d_buffer_destroy(command); d_buffer_destroy(source);
    return passed && observations.ok;
}

unsafe bool sh39_out_forward_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh28Host host = sh39_scripting_host();
    if !sh39_scripting_mkdir(host, output) { sh28_host_free(host); return false; }
    usize compiler_bytes;
    status sized = sh39_file_size(compiler, out compiler_bytes);
    if !sized.ok { sh28_host_free(host); return false; }
    if compiler_bytes < 256 || compiler_bytes > 33554432 { sh28_host_free(host); return false; }
    DBuffer digest = d_buffer_create(65); bool identity = cli_workflow_sha256(compiler, digest);
    Sh39ScriptingCounts counts = Sh39ScriptingCounts{rows = 0, passed = 0, required = d_buffer_create(4096), observations = d_buffer_create(1048576), started = process.monotonic_milliseconds(), deadline_milliseconds = 900000};
    usize index = 0;
    while index < 13 {
        text name = sh39_out_forward_name(index);
        sh39_scripting_row_begin(counts, name, "native-Core");
        bool passed = sh39_scripting_within_deadline(counts) && sh39_out_forward_case(compiler, sh39_workflow_join(output, name), index, host, counts.observations);
        sh39_scripting_row_end(counts, passed);
        io.print("out-forward "); io.print(name); if passed { io.println(": PASS"); } else { io.println(": FAIL"); }
        index = index + 1;
    }
    bool unchanged = identity && sh39_hash_matches(compiler, d_buffer_text(digest));
    bool success = unchanged && counts.rows == 13 && counts.passed == 13 && sh39_out_forward_name(13) == "" && sh39_scripting_within_deadline(counts);
    d_put(report, "{\"schema\":\"openc.sh28.out_forward.v1\",\"controller\":\"OpenC-SH39\",\"partial\":false,\"historical_authority_source_sha256\":\"937dbaf2673fa54b59f138e30f559b2d6f90ec3bb47285b2f2c3e67767ed3a03\",\"historical_verifier_is_independent_oracle\":false,\"compiler_sha256\":");
    cli_json_text(report, d_buffer_text(digest)); d_put(report, ",\"compiler_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, compiler_bytes);
    d_put(report, ",\"verifier_input_limit_bytes\":33554432"); sh39_bootstrap_size_json(report, compiler_bytes);
    d_put(report, ",\"required_cases\":["); d_put(report, d_buffer_text(counts.required));
    d_put(report, "],\"cases\":["); d_put(report, d_buffer_text(counts.observations));
    d_put(report, "],\"cases_total\":13,\"cases_passed\":"); d_put_usize(report, counts.passed);
    d_put(report, ",\"python_invoked\":false,\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = report.ok && counts.observations.ok && counts.required.ok && sh39_write_new(sh39_workflow_join(output, "report.json"), d_buffer_text(report));
    d_buffer_destroy(counts.observations); d_buffer_destroy(counts.required); d_buffer_destroy(digest); sh28_host_free(host);
    return success && written;
}
