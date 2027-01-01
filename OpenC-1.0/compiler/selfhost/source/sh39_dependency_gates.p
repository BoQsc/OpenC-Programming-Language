import system.file;
import system.memory;
import system.text;

text sh39_dependency_fixture(usize index) {
    if index == 0 { return "tests/sh39/host/public.p"; }
    if index == 1 { return "tests/sh39/host/clock_math.p"; }
    if index == 2 { return "tests/sh39/host/limits.p"; }
    if index == 3 { return "tests/sh39/host/argv_measure.p"; }
    if index == 4 { return "tests/sh39/library-gates-task-snapshot.p"; }
    if index == 5 { return "tests/sh39/library-gates-task-snapshot-closed-negative.p"; }
    if index == 6 { return "tests/sh39/archive/stored.p"; }
    if index == 7 { return "tests/sh39/archive/reject.p"; }
    if index == 8 { return "tests/sh39/archive/read_file.p"; }
    return "";
}

text sh39_dependency_fixture_hash(usize index) {
    if index == 0 { return "2da62f60c09f8cdb560e4a7de6213e7f6ac03bfe34e199af39725523aeba019d"; }
    if index == 1 { return "49622e2a4f7f9327b2921ff7208de576078fcfbcceb69f5f4b40d02eee0f38dc"; }
    if index == 2 { return "25c9f8c8f0ce9e9c91ae8478d7f59f52c04b00492e06e5c98356465869d92ee7"; }
    if index == 3 { return "f0a2a0f37402c91b08f0a6143e8811d8ac3a3be7ff4a062ad39ef37ee48b0724"; }
    if index == 4 { return "83b0d0b2735c03af8490afac0f811e921a600c3c7eeff520687708767d9c29df"; }
    if index == 5 { return "be9bc2674707af90e397cdfd2e6ae51b1e89eaabe04bfbf7e66fa9646194645e"; }
    if index == 6 { return "d060ba9eadc3f8cc5bb4fdea3fc7a783a7fbf5cb40ce9a3832cd4acae28f676d"; }
    if index == 7 { return "f3b258fbe87ef40ada99928e0698f061d5688a2537a6cd1c8c5d171d83f0cd51"; }
    if index == 8 { return "a45948bcfef908a317654c019bf4139fc3c734103782bdd77bdfe3d70ff34ed9"; }
    return "";
}

text sh39_dependency_fixture_name(usize index) {
    if index == 0 { return "host-public"; }
    if index == 1 { return "clock-math"; }
    if index == 2 { return "host-limits"; }
    if index == 3 { return "host-argv"; }
    if index == 4 { return "task-snapshot"; }
    if index == 5 { return "task-consumed-rejection"; }
    if index == 6 { return "archive-stored"; }
    if index == 7 { return "archive-malformed"; }
    if index == 8 { return "archive-file-bound"; }
    return "";
}

text sh39_dependency_expected(usize index) {
    if index == 0 { return "host-public-ok\n"; }
    if index == 1 { return "host-clock-math-ok\n"; }
    if index == 2 { return "host-limits-ok\n"; }
    if index == 3 { return "host-argv-measure-ok\n"; }
    if index == 4 { return "task-resource-snapshot-ok\n"; }
    if index == 5 { return ""; }
    if index == 6 { return "stored-zip-ok\n"; }
    if index == 7 { return "stored-zip-reject-ok\n"; }
    if index == 8 { return "stored-zip-file-reject-ok\n"; }
    return "";
}

unsafe bool sh39_dependency_sdk(text root, text directory, ref DBuffer bindings) {
    DBuffer original = sh39_library_read(sh39_library_join(root, "standard_library/openc.project.json"), 131072);
    text modules = sh39_library_raw(d_buffer_text(original), "modules");
    DBuffer project = d_buffer_create(32768);
    d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app\":[\"main.p\"]");
    text names = "file\0io\0memory\0path\0process\0text\0task\0host\0archive\0";
    bool okay = original.ok && sh39_library_hash_input(sh39_library_join(root, "standard_library/openc.project.json"), 131072, bindings);
    usize index = 0;
    while index < 9 {
        text module = text.concat("system.", sh39_ci_table_value(names, index)); text list = sh39_library_raw(modules, module);
        d_put_byte(project, 44); sh39_library_json(project, module); d_put(project, ":[");
        JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
        while !state.failed {
            text raw = sh39_library_next(list, state); if raw == "" { break; }
            text relative = sh39_library_decode(raw);
            if count != 0 { d_put_byte(project, 44); }
            sh39_library_json(project, text.concat("@openc/standard_library/", relative));
            okay = sh39_library_hash_input(sh39_library_join(sh39_library_join(root, "standard_library"), relative), 1048576, bindings) && okay;
            count = count + 1;
        }
        okay = !state.failed && count != 0 && okay; d_put_byte(project, 93); index = index + 1;
    }
    d_put(project, "}}"); okay = project.ok && okay;
    if directory != "" { okay = sh39_library_write(sh39_library_join(directory, "openc.project.json"), project) && okay; }
    d_buffer_destroy(project); d_buffer_destroy(original); return okay;
}

unsafe bool sh39_dependency_bindings(text root, ref DBuffer bindings) {
    bool okay = sh39_dependency_sdk(root, "", bindings); usize index = 0;
    while index < 9 {
        text filename = sh39_library_join(root, sh39_dependency_fixture(index));
        okay = sh39_library_hash(filename, sh39_dependency_fixture_hash(index)) && sh39_library_hash_input(filename, 131072, bindings) && okay;
        index = index + 1;
    }
    text[3] sources = {"sh39_dependency_gates.p", "sh39_dependency_gates_host.p", "sh39_dependency_gates_closure.p"}; index = 0;
    while index < 3 { okay = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[index])), 131072, bindings) && okay; index = index + 1; }
    return okay && bindings.ok;
}

unsafe bool sh39_dependency_observe(ref DBuffer command, text root, usize timeout, ref Sh39Capture captured) {
    return command.ok && sh39_process_capture(d_buffer_text(command), root, "", timeout, captured) &&
        sh39_library_capture_ok(captured, 268435456, 8388608);
}

unsafe bool sh39_dependency_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    if output == "" || sh39_library_attributes(output) != 4294967295 {
        d_put(report, "{\"schema\":\"openc.sh39.dependency_gate_error.v1\",\"gate\":"); sh39_library_json(report, gate_name);
        d_put(report, ",\"status\":\"FAIL\",\"error\":\"fresh output directory required; existing evidence not modified\"}\n"); return false;
    }
    if gate_name == "sh39-host-archive" { return sh39_dependency_host_gate(compiler, root, output, report); }
    if gate_name == "sh39-dependency-closure" { return sh39_dependency_closure_gate(compiler, root, output, report); }
    return false;
}
