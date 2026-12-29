import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

unsafe text sh39_library_join(text first, text second) { return text.concat(first, text.concat("/", second)); }

unsafe DBuffer sh39_library_read(text filename, usize limit) {
    return sh39_gate_read(filename, limit);
}

unsafe bool sh39_library_write(text filename, ref DBuffer data) {
    if !data.ok { return false; } status written = file.write_bytes(filename, data.data, data.length); return written.ok;
}

unsafe bool sh39_library_mkdir(text filename) {
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    usize returned = 0; usize[2] arguments = {sh28_platform_word(wide), 0};
    status called = sh39_host_call("CreateDirectoryW", reinterpret(ptr byte, &arguments), 2, returned); return called.ok && returned != 0;
}

unsafe usize sh39_library_attributes(text filename) {
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return 4294967295; } scope memory.free(wide);
    usize returned = 0; usize[1] arguments = {sh28_platform_word(wide)};
    status called = sh39_host_call("GetFileAttributesW", reinterpret(ptr byte, &arguments), 1, returned);
    if !called.ok { return 4294967295; } return returned & 4294967295;
}

unsafe bool sh39_library_remove(text filename) {
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    usize returned = 0; usize[1] arguments = {sh28_platform_word(wide)};
    status called = sh39_host_call("DeleteFileW", reinterpret(ptr byte, &arguments), 1, returned); return called.ok && returned != 0;
}

unsafe bool sh39_library_same(ref DBuffer first, ref DBuffer second) {
    if !first.ok || !second.ok || first.length != second.length { return false; }
    usize index = 0; while index < first.length { if *(first.data + index) != *(second.data + index) { return false; } index = index + 1; } return true;
}

unsafe text sh39_library_slice(text source, usize start, usize length) {
    return text.from_utf8(sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &source))) + start, length);
}

unsafe void sh39_library_json(ref DBuffer report, text value) { sh39_host_json(report, value); }

unsafe text sh39_library_field(text source, text name) {
    return sh39_library_decode(sh39_library_raw(source, name));
}

unsafe text sh39_library_raw(text source, text name) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(source, state, 123) { return ""; }
    text result = ""; bool found = false;
    while !state.failed {
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(source, state); if !project_json_take(source, state, 58) { return ""; }
        project_json_skip_space(source, state); usize start = state.cursor; if !sh39_json_value(source, state, 1) { return ""; }
        if span_equals_ascii(source, key.start, key.length, name) { if found { return ""; } found = true; result = sh39_library_slice(source, start, state.cursor - start); }
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { break; } if !project_json_take(source, state, 44) { return ""; }
    }
    if !project_json_take(source, state, 125) { return ""; } project_json_skip_space(source, state);
    if state.failed || state.cursor != text.byte_length(source) { return ""; } return result;
}

unsafe bool sh39_library_hash(text filename, text wanted) {
    DBuffer digest = d_buffer_create(65); bool hashed = cli_workflow_sha256(filename, digest);
    bool same = hashed && digest.ok && digest.length == 64 && d_buffer_text(digest) == wanted; d_buffer_destroy(digest); return same;
}

unsafe void sh39_library_arg(ref DBuffer command, text value) { d_put_byte(command, 32); if !sh39_host_quote(command, value) { command.ok = false; } }

unsafe bool sh39_library_capture_ok(ref Sh39Capture value, usize private_limit, usize output_limit) {
    return value.launched && value.complete && value.guarded_before_execution && !value.timed_out && !value.memory_exceeded &&
        !value.output_exceeded && value.output.ok && value.errors.ok && value.peak_private <= private_limit &&
        value.peak_job_private <= private_limit && value.peak_working_set <= 67108864 && value.output.length + value.errors.length <= output_limit;
}

unsafe void sh39_library_capture_json(ref DBuffer report, ref Sh39Capture value) {
    d_put(report, "{\"launched\":"); native_put_bool(report, value.launched); d_put(report, ",\"complete\":"); native_put_bool(report, value.complete);
    d_put(report, ",\"guarded_before_execution\":"); native_put_bool(report, value.guarded_before_execution);
    d_put(report, ",\"timed_out\":"); native_put_bool(report, value.timed_out); d_put(report, ",\"memory_limit_exceeded\":"); native_put_bool(report, value.memory_exceeded);
    d_put(report, ",\"output_exceeded\":"); native_put_bool(report, value.output_exceeded); d_put(report, ",\"exit_code\":");
    if value.exit_code < 0 { d_put(report, "-"); d_put_usize(report, cast(usize, -cast(i64, value.exit_code))); } else { d_put_usize(report, cast(usize, value.exit_code)); }
    d_put(report, ",\"elapsed_ms\":"); d_put_usize(report, value.elapsed_ms); d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, value.peak_private);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, value.peak_job_private); d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, value.peak_working_set);
    d_put(report, ",\"stdout\":"); sh39_library_json(report, d_buffer_text(value.output)); d_put(report, ",\"stderr\":"); sh39_library_json(report, d_buffer_text(value.errors)); d_put(report, "}");
}

unsafe bool sh39_library_project(text root, text directory, text group) {
    DBuffer registration = sh39_library_read(sh39_library_join(root, "standard_library/openc.project.json"), 131072);
    text modules = sh39_json_field(d_buffer_text(registration), "modules");
    DBuffer project = d_buffer_create(32768); ptr byte owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(owner);
    d_put(project, "{\"name\":\"retained-library-gate\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[\"main.p\"]");
    text[12] names = {"file", "io", "memory", "process", "text", "data", "numeric", "utility", "document", "binary", "path", "task"}; usize index = 0;
    bool okay = registration.ok;
    while index < 12 {
        bool selected = index < 5 || index == 10 || (index == 5 && group != "sh38-binary" && group != "sh39-external-actor") ||
            ((index == 6 || index == 7) && group == "sh38-utilities") || (index == 8 && group == "sh38-documents") || (index == 9 && group == "sh38-binary") || (index == 11 && group == "sh39-external-actor");
        if selected {
            text module = text.concat("system.", names[index]); text list = sh39_json_field(modules, module);
            JsonState state = JsonState{cursor = 0, failed = false};
            if !project_json_take(list, state, 91) { okay = false; break; }
            d_put(project, ","); sh39_library_json(project, module); d_put(project, ":["); usize count = 0;
            while !state.failed {
                project_json_skip_space(list, state); if byte_at_or_zero(list, state.cursor) == 93 { break; }
                TextSpan spelling = project_json_string(list, state); if state.failed { break; }
                if count != 0 { d_put_byte(project, 44); }
                DBuffer path = d_buffer_create(1024); d_put(path, "@openc/standard_library/"); d_put_slice(path, list, spelling.start, spelling.length);
                sh39_library_json(project, d_buffer_text(path)); d_buffer_destroy(path); count = count + 1;
                project_json_skip_space(list, state); if byte_at_or_zero(list, state.cursor) == 93 { break; }
                if !project_json_take(list, state, 44) { break; }
            }
            if !project_json_take(list, state, 93) || count == 0 { okay = false; } d_put_byte(project, 93);
        }
        index = index + 1;
    }
    d_put(project, "}}"); d_buffer_destroy(registration);
    return okay && project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project);
}

unsafe bool sh39_library_build(text compiler, text root, text directory, bool coff, ref DBuffer report) {
    DBuffer command = d_buffer_create(32768); ptr byte owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(owner);
    sh39_host_quote(command, compiler); if coff { d_put(command, " artifact"); } else { d_put(command, " build"); }
    sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json")));
    if coff { d_put(command, " --kind=module-coff-set"); sh39_library_arg(command, text.concat("--output=", sh39_library_join(directory, "objects"))); sh39_library_arg(command, text.concat("--linked-exe=", sh39_library_join(directory, "program.exe"))); }
    else { sh39_library_arg(command, text.concat("--output=", sh39_library_join(directory, "program.exe"))); d_put(command, " --no-cache"); }
    Sh39Capture built = sh39_capture_create(8388608); ptr byte captured_owner = reinterpret(ptr byte, &built); scope sh39_capture_destroy_owner(captured_owner);
    d_put(report, "\"build_command\":"); sh39_library_json(report, d_buffer_text(command)); d_put(report, ",\"compiler_measurement\":");
    bool ran = false;
    if command.ok { ran = sh39_compiler_observation_run(compiler, sh39_library_join(directory, "openc.project.json"), d_buffer_text(command), root, built, report); }
    else { d_put(report, "null"); }
    DBuffer digest = d_buffer_create(64); text image = sh39_library_join(directory, "program.exe");
    bool bound = ran && cli_workflow_sha256(image, digest);
    d_put(report, ",\"built_program\":"); sh39_library_json(report, image);
    d_put(report, ",\"built_program_sha256\":"); sh39_library_json(report, d_buffer_text(digest)); d_buffer_destroy(digest);
    return ran && bound && sh39_library_capture_ok(built, 268435456, 8388608) && built.exit_code == 0 && report.ok;
}
