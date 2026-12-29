import system.file;
import system.memory;
import system.text;

unsafe bool sh39_compiler_syntax_replay(text compiler, text output, ref DBuffer report) {
    text directory = sh39_workflow_join(output, "syntax-replay"); status made = sh28_template_create_directory(directory);
    text source = sh39_workflow_join(directory, "malformed-body.p"); text project = sh39_workflow_join(directory, "openc.project.json");
    status saved = file.write_text(source, "i32 main() {\n    if true) { return 0; }\n    return 0;\n}\n");
    status authored = file.write_text(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"application.main\":[\"malformed-body.p\"]}}");
    bool ready = made.ok && saved.ok && authored.ok; bool passed = ready; usize index = 0;
    d_put(report, "{\"required_observations\":2,\"observations\":[");
    while index < 2 {
        text count = "1"; if index == 1 { count = "4"; }
        text image = sh39_workflow_join(directory, text.concat(text.concat("chunks-", count), ".exe"));
        DBuffer command = d_buffer_create(32768); native_put_quoted(command, compiler); d_put(command, " artifact --kind=exe");
        cli_workflow_command_named_argument(command, "--project=", project); cli_workflow_command_named_argument(command, "--output=", image);
        d_put(command, " --source-chunks="); d_put(command, count);
        Sh39Capture captured = sh39_capture_create(65536);
        bool observed = ready && command.ok && sh39_process_capture(d_buffer_text(command), directory, "", 30000, captured);
        bool accepted = observed && sh39_compiler_capture_valid(captured) && captured.exit_observed && captured.exit_code == 1 &&
            native_contains(d_buffer_text(captured.errors), "malformed-body.p:2:") && native_contains(d_buffer_text(captured.errors), "error[OPENC-SYNTAX-") &&
            sh39_library_attributes(image) == 4294967295 && captured.errors.length < 4096;
        if index != 0 { d_put_byte(report, 44); }
        d_put(report, "{\"source_chunks\":"); d_put(report, count); d_put(report, ",\"measurement\":"); sh39_compiler_capture_report(report, captured);
        d_put(report, ",\"passed\":"); native_put_bool(report, accepted); d_put_byte(report, 125);
        passed = passed && accepted; sh39_capture_destroy_owner(reinterpret(ptr byte, &captured)); d_buffer_destroy(command); index = index + 1;
    }
    d_put(report, "],\"passed\":"); native_put_bool(report, passed); d_put_byte(report, 125); return passed && report.ok;
}
