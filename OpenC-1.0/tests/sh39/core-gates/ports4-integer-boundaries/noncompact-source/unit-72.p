import system.file;
import system.memory;
import system.path;
import system.text;

text sh39_scripting_route_name(usize index) {
    if index == 0 { return "native-run-arguments-streams"; }
    if index == 1 { return "native-build-independent"; }
    if index == 2 { return "native-project-main-not-entry"; }
    if index == 3 { return "native-syntax-original-location"; }
    if index == 4 { return "native-declaration-original-location"; }
    if index == 5 { return "native-statement-original-location"; }
    if index == 6 { return "native-compile-no-effects-preserve-output"; }
    if index == 7 { return "native-argument-errors"; }
    if index == 8 { return "native-tooling-entry-provenance"; }
    return "";
}

unsafe void sh39_scripting_build_arguments(ref DBuffer command, text compiler, text source, text program, bool run) {
    text verb = "build --script";
    if run { verb = "run --script"; }
    sh39_scripting_command(command, compiler, verb);
    sh39_scripting_argument(command, source);
    if !run { cli_workflow_command_named_argument(command, "--output=", program); d_put(command, " --no-cache"); }
}

unsafe Sh39ScriptObservation sh39_scripting_route_observe(ref Sh28Host host, text command, text directory, text label, ref DBuffer input, ref DBuffer report, ref bool first) {
    DBuffer before = d_buffer_create(1048576);
    DBuffer after = d_buffer_create(1048576);
    bool observed_before = sh39_scripting_temporaries(host, before);
    Sh39ScriptObservation observed = sh39_scripting_observe(host, command, directory, label, input, "", 30000);
    bool observed_after = sh39_scripting_temporaries(host, after);
    observed.guarded = observed.guarded && observed_before && observed_after &&
        sh39_scripting_no_new_temporaries(d_buffer_text(before), d_buffer_text(after));
    d_buffer_destroy(before); d_buffer_destroy(after);
    if !first { d_put(report, ","); }
    first = false;
    sh39_scripting_put_observation(report, command, observed);
    return observed;
}

unsafe void sh39_scripting_word(ref DBuffer output, usize value) {
    usize index = 0;
    while index < 8 { d_put_byte(output, cast(u8, value & 255)); value = value >> 8; index = index + 1; }
}

text sh39_scripting_marker_variant(usize index) {
    if index == 0 { return "no-marker"; }
    if index == 1 { return "no-map"; }
    if index == 2 { return "invalid-map"; }
    if index == 3 { return "forged-map"; }
    if index == 4 { return "wrong-source"; }
    return "duplicate-marker";
}

unsafe bool sh39_scripting_provenance_route(text compiler, text directory, text task, text program, ref Sh28Host host, ref DBuffer report) {
    text original = "external(c, \"GetCurrentProcessId\") unsafe u32 native_id();\nvoid __openc_sh38_script_entry() { unsafe { u32 identifier = native_id(); } }\n";
    DBuffer generated = d_buffer_create(4096);
    d_put(generated, "// openc-sh38-script-entry-v1\n"); d_put(generated, original); d_put(generated, "i32 main() { return 0; }\n");
    if !sh39_write_new(task, d_buffer_text(generated)) { d_buffer_destroy(generated); return false; }
    DBuffer map_path = d_buffer_create(text.byte_length(task) + 16); d_put(map_path, task); d_put(map_path, ".sh38-map");
    DBuffer forged = d_buffer_create(16384); d_put(forged, "OCS38MAP");
    text original_path = sh39_workflow_join(directory, "original.p");
    sh39_scripting_word(forged, text.byte_length(original_path)); sh39_scripting_word(forged, text.byte_length(original));
    sh39_scripting_word(forged, generated.length); sh39_scripting_word(forged, 0);
    d_put(forged, original_path); d_put(forged, original); d_put(forged, d_buffer_text(generated));
    bool okay = forged.ok;
    bool first = true;
    usize variant = 0;
    DBuffer empty = d_buffer_create(1);
    while variant < 6 {
        cli_cache_discard_temporary(d_buffer_text(map_path));
        if variant >= 2 {
            if variant == 2 { status invalid_written = file.write_text(d_buffer_text(map_path), "invalid"); okay = okay && invalid_written.ok; }
            else { status map_written = file.write_bytes(d_buffer_text(map_path), forged.data, forged.length); okay = okay && map_written.ok; }
        }
        DBuffer manifest = d_buffer_create(32768);
        d_put(manifest, "{\"modules\":{\"app.main\":[\"task 世界.p\"]}");
        if variant != 0 {
            d_put(manifest, ",\"_openc_tooling_script_entry_v1\":");
            if variant == 4 { cli_json_text(manifest, sh39_workflow_join(directory, "other.p")); }
            else { cli_json_text(manifest, task); }
        }
        if variant == 5 { d_put(manifest, ",\"_openc_tooling_script_entry_v1\":"); cli_json_text(manifest, task); }
        d_put(manifest, "}");
        text project = sh39_workflow_join(directory, "openc.project.json");
        status project_written = file.write_text(project, d_buffer_text(manifest));
        DBuffer command = d_buffer_create(32768); sh39_scripting_command(command, compiler, "build");
        cli_workflow_command_named_argument(command, "--project=", project); cli_workflow_command_named_argument(command, "--output=", program); d_put(command, " --no-cache");
        Sh39ScriptObservation observed = sh39_scripting_route_observe(host, d_buffer_text(command), directory, sh39_scripting_marker_variant(variant), empty, report, first);
        okay = okay && project_written.ok && manifest.ok && command.ok && observed.guarded && observed.exit_code != 0 &&
            !sh39_scripting_exists(host, program) && sh39_scripting_pattern(d_buffer_text(observed.stderr), "unsafe", 0);
        sh39_scripting_observation_free(observed); d_buffer_destroy(command); d_buffer_destroy(manifest);
        variant = variant + 1;
    }
    d_buffer_destroy(empty); d_buffer_destroy(forged); d_buffer_destroy(generated); d_buffer_destroy(map_path);
    return okay;
}

unsafe bool sh39_scripting_argument_route(text compiler, text directory, text task, ref Sh28Host host, ref DBuffer report) {
    text source = "println(\"MUST_NOT_RUN\");\n";
    if !sh39_write_new(task, source) { return false; }
    bool okay = true;
    bool first = true;
    DBuffer empty = d_buffer_create(1);
    usize variant = 0;
    while variant < 5 {
        DBuffer command = d_buffer_create(32768);
        if variant == 1 || variant == 3 { sh39_scripting_command(command, compiler, "run --script"); }
        else { sh39_scripting_command(command, compiler, "build --script"); }
        if variant >= 2 { sh39_scripting_argument(command, task); }
        if variant == 3 { d_put(command, " unseparated"); }
        if variant == 4 { cli_workflow_command_named_argument(command, "--output=", task); }
        DBuffer label = d_buffer_create(64); d_put(label, "invalid-"); d_put_usize(label, variant);
        Sh39ScriptObservation observed = sh39_scripting_route_observe(host, d_buffer_text(command), directory, d_buffer_text(label), empty, report, first);
        DBuffer actual = sh39_scripting_read_raw(task);
        okay = okay && command.ok && observed.guarded && observed.exit_code != 0 && observed.stderr.length != 0 &&
            !native_contains(d_buffer_text(observed.stdout), "MUST_NOT_RUN") && actual.ok && d_buffer_text(actual) == source;
        d_buffer_destroy(actual); sh39_scripting_observation_free(observed); d_buffer_destroy(label); d_buffer_destroy(command);
        variant = variant + 1;
    }
    d_buffer_destroy(empty);
    return okay;
}

unsafe bool sh39_scripting_route(text compiler, text directory, usize index, ref Sh28Host host, ref DBuffer report) {
    if !sh39_scripting_mkdir(host, directory) { return false; }
    text task = sh39_workflow_join(directory, "task 世界.p");
    text program = sh39_workflow_join(directory, "explicit.exe");
    if index == 7 { return sh39_scripting_argument_route(compiler, directory, task, host, report); }
    if index == 8 { return sh39_scripting_provenance_route(compiler, directory, task, program, host, report); }
    DBuffer source = d_buffer_create(32768);
    DBuffer input = d_buffer_create(65536);
    DBuffer command = d_buffer_create(65536);
    DBuffer expected = d_buffer_create(65536);
    bool okay = true;
    bool first = true;
    if index == 0 {
        d_put(source, "import system.io; import system.process;\nprintln(process.current_directory()); usize index=0; while index < process.argument_count() { println(\"[\",process.argument(index),\"]\"); index=index+1; } text line; status received=io.read_line(out line); if received.ok { println(line); } else { process.exit(3); } io.error(\"error-stream\\n\"); process.exit(7);\n");
        d_put(input, "input 世界🙂\n");
        sh39_scripting_build_arguments(command, compiler, task, program, true);
        d_put(command, " --"); sh39_scripting_argument(command, ""); sh39_scripting_argument(command, "世界🙂");
        sh39_scripting_argument(command, "two words"); sh39_scripting_argument(command, "quoted\"value"); sh39_scripting_argument(command, "trailing\\");
        sh39_scripting_windows_path(expected, directory); d_put(expected, "\n[]\n[世界🙂]\n[two words]\n[quoted\"value]\n[trailing\\]\ninput 世界🙂\n");
    } else if index == 1 { d_put(source, "println(\"independent \", 42, true);\n"); }
    else if index == 2 {
        d_put(source, "i32 main(){println(\"WRONG ENTRY\");return 9;} println(\"script-entry\");\n");
        DBuffer project = d_buffer_create(32768); d_put(project, "{\"modules\":{\"A\":[\"task 世界.p\"]}}");
        okay = sh39_write_new(sh39_workflow_join(directory, "openc.project.json"), d_buffer_text(project)); d_buffer_destroy(project);
        sh39_scripting_build_arguments(command, compiler, task, program, true); d_put(expected, "script-entry\n");
    } else if index == 3 {
        d_put_byte(source, 239); d_put_byte(source, 187); d_put_byte(source, 191);
        d_put(source, "// Unicode 世界🙂\r\ntext okay=\"value\";\r\ntext bad = ;\r\n");
    } else if index == 4 { d_put(source, "// Unicode 世界🙂\nvoid helper(){does_not_exist();}\nprintln(\"MUST_NOT_RUN\");\n"); }
    else if index == 5 { d_put(source, "// Unicode 世界🙂\nprintln(\"MUST_NOT_RUN\");\ni32 bad = true;\n"); }
    else if index == 6 {
        d_put(source, "println(\"MUST_NOT_RUN\"); write(\"sentinel.txt\",\"bad\"); does_not_exist();\n");
        okay = sh39_write_new(program, "existing explicit output must survive failed validation");
    }
    okay = okay && source.ok && sh39_write_new(task, d_buffer_text(source));
    if index != 0 && index != 2 { sh39_scripting_build_arguments(command, compiler, task, program, false); }
    Sh39ScriptObservation observed = sh39_scripting_route_observe(host, d_buffer_text(command), directory, "first", input, report, first);
    okay = okay && command.ok && observed.guarded;
    if index == 0 { okay = okay && observed.exit_code == 7 && d_buffer_text(observed.stdout) == d_buffer_text(expected) && d_buffer_text(observed.stderr) == "error-stream\n"; }
    else if index == 2 { okay = okay && observed.exit_code == 0 && d_buffer_text(observed.stdout) == d_buffer_text(expected) && observed.stderr.length == 0; }
    else if index == 1 {
        okay = okay && observed.exit_code == 0 && observed.stdout.length == 0 && observed.stderr.length == 0 && sh39_scripting_exists(host, program);
        DBuffer record = d_buffer_create(text.byte_length(program) + 16); d_put(record, program); d_put(record, ".build.json");
        okay = okay && !sh39_scripting_exists(host, d_buffer_text(record)); d_buffer_destroy(record);
        text alone = sh39_workflow_join(directory, "standalone"); bool alone_created = sh39_scripting_mkdir(host, alone);
        text copied = sh39_workflow_join(alone, "program.exe"); okay = okay && alone_created && sh39_snapshot_file(program, copied, true);
        command.length = 0; sh39_scripting_command(command, copied, "");
        Sh39ScriptObservation executed = sh39_scripting_route_observe(host, d_buffer_text(command), alone, "execution", input, report, first);
        okay = okay && executed.guarded && executed.exit_code == 0 && d_buffer_text(executed.stdout) == "independent 42true\n" && executed.stderr.length == 0;
        sh39_scripting_observation_free(executed);
    } else {
        okay = okay && observed.exit_code != 0;
        if index != 6 { okay = okay && !sh39_scripting_exists(host, program); }
        if index == 3 {
            DBuffer location = d_buffer_create(text.byte_length(task) + 32); sh39_scripting_windows_path(location, task); d_put(location, ":3:12:");
            okay = okay && native_contains(d_buffer_text(observed.stderr), d_buffer_text(location)); d_buffer_destroy(location);
        }
        if index == 4 { okay = okay && sh39_scripting_location(d_buffer_text(observed.stderr), "task 世界.p", 2); }
        if index == 5 { okay = okay && sh39_scripting_location(d_buffer_text(observed.stderr), "task 世界.p", 3); }
        if index == 6 {
            DBuffer preserved = sh39_scripting_read_raw(program);
            okay = okay && preserved.ok && d_buffer_text(preserved) == "existing explicit output must survive failed validation" &&
                !sh39_scripting_exists(host, sh39_workflow_join(directory, "sentinel.txt")) && !native_contains(d_buffer_text(observed.stdout), "MUST_NOT_RUN");
            d_buffer_destroy(preserved);
            command.length = 0; sh39_scripting_build_arguments(command, compiler, task, program, true);
            Sh39ScriptObservation rejected = sh39_scripting_route_observe(host, d_buffer_text(command), directory, "run", input, report, first);
            okay = okay && rejected.guarded && rejected.exit_code != 0 && !sh39_scripting_exists(host, sh39_workflow_join(directory, "sentinel.txt")) &&
                !native_contains(d_buffer_text(rejected.stdout), "MUST_NOT_RUN");
            sh39_scripting_observation_free(rejected);
        }
    }
    sh39_scripting_observation_free(observed);
    d_buffer_destroy(expected); d_buffer_destroy(command); d_buffer_destroy(source); d_buffer_destroy(input);
    return okay && report.ok;
}
