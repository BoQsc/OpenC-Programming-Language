import system.file;
import system.memory;
import system.text;

unsafe bool sh39_library_external_prepare(text row, text directory) {
    if sh39_library_raw(row, "before") == "null" { return sh39_library_attributes(sh39_library_join(directory, "external.txt")) == 4294967295; }
    text hex = sh39_library_field(row, "before"); DBuffer data = d_buffer_create(text.byte_length(hex) / 2 + 1);
    bool okay = sh39_library_unhex(hex, data) && sh39_library_write(sh39_library_join(directory, "external.txt"), data); d_buffer_destroy(data); return okay;
}

unsafe bool sh39_library_actor_project(text directory) {
    DBuffer project = d_buffer_create(4096);
    d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[\"main.p\"]");
    text[6] modules = {"file", "io", "memory", "process", "task", "text"}; usize index = 0;
    while index < 6 { d_put(project, ",\"system."); d_put(project, modules[index]); d_put(project, "\":[\"@openc/standard_library/system."); d_put(project, modules[index]); d_put(project, "/source/"); d_put(project, modules[index]); d_put(project, ".p\"]"); index = index + 1; }
    d_put(project, "}}"); bool written = sh39_library_write(sh39_library_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return written;
}

unsafe bool sh39_library_external(text compiler, text root, text output, text directory, text row, text mode, text target_command, ref Sh39Capture captured, ref DBuffer report) {
    text helper = sh39_library_join(output, "external-actor"); bool okay = true;
    if sh39_library_attributes(sh39_library_join(helper, "program.exe")) == 4294967295 {
        okay = sh39_library_mkdir(helper);
        text source_path = sh39_library_join(root, "tests/sh39/library-gates/documents/external-actor.p");
        okay = sh39_library_hash(source_path, sh39_library_actor_digest()) && okay;
        DBuffer source = sh39_library_read(source_path, 131072); okay = source.ok && sh39_library_write(sh39_library_join(helper, "main.p"), source) && sh39_library_actor_project(helper) && okay; d_buffer_destroy(source);
        d_put(report, ",\"actor_build\":{"); if okay { okay = sh39_library_build(compiler, root, helper, false, report); } d_put(report, "}");
    }
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, sh39_library_join(helper, "program.exe")); sh39_library_arg(command, sh39_library_field(row, "name"));
    if mode == "script" { sh39_library_arg(command, compiler); sh39_library_arg(command, sh39_library_join(directory, "main.p")); }
    else { sh39_library_arg(command, sh39_library_join(directory, "program.exe")); sh39_library_arg(command, ""); }
    d_put(report, ",\"external_actor_command\":"); sh39_library_json(report, d_buffer_text(command)); d_put(report, ",\"external_action_after_ready_required\":true");
    bool ran = okay && command.ok && sh39_process_capture(d_buffer_text(command), directory, "", 120000, captured); d_buffer_destroy(command); return ran;
}

unsafe bool sh39_library_external_post(text row, text directory) {
    text filename = sh39_library_join(directory, "external.txt"); if sh39_library_raw(row, "final") == "null" { return sh39_library_attributes(filename) == 4294967295; }
    text hex = sh39_library_field(row, "final"); DBuffer expected = d_buffer_create(text.byte_length(hex) / 2 + 1); DBuffer actual = sh39_library_read(filename, 128);
    bool okay = sh39_library_unhex(hex, expected) && sh39_library_same(expected, actual); d_buffer_destroy(expected); d_buffer_destroy(actual); return okay;
}
