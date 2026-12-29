import system.memory;
import system.text;

text sh39_dependency_capture_name(usize index) {
    if index == 0 { return "separate-streams-and-exit"; }
    if index == 1 { return "binary-unicode-stdin"; }
    if index == 2 { return "working-directory"; }
    if index == 3 { return "timeout-job-cleanup"; }
    if index == 4 { return "bounded-output"; }
    if index == 5 { return "working-set-limit"; }
    if index == 6 { return "failed-launch"; }
    if index == 7 { return "reject-nul-directory"; }
    if index == 8 { return "reject-small-private-budget"; }
    if index == 9 { return "reject-large-private-budget"; }
    if index == 10 { return "reject-small-working-budget"; }
    if index == 11 { return "reject-large-working-budget"; }
    if index == 12 { return "reject-job-below-process-budget"; }
    if index == 13 { return "reject-excessive-job-budget"; }
    if index == 14 { return "explicit-corpus-budget"; }
    if index == 15 { return "default-budget-remains-strict"; }
    if index == 16 { return "orchestrator-does-not-inherit-root-private-cap"; }
    if index == 17 { return "scoped-private-cap-still-inherited"; }
    if index == 18 { return "orchestrator-root-private-still-enforced"; }
    if index == 19 { return "workflow-timeout-admission-and-real-enclosing-launch"; }
    return "";
}

unsafe bool sh39_dependency_oversized(text filename) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    usize[7] arguments = {sh28_platform_word(wide), 1073741824, 0, 0, 1, 128, 0}; usize handle = 0;
    status created = sh39_host_call("CreateFileW", reinterpret(ptr byte, &arguments), 7, handle);
    if !created.ok || handle == 0 || handle == ~cast(usize, 0) { return false; }
    usize[4] seek = {handle, 33554433, 0, 0}; usize moved = 0;
    status positioned = sh39_host_call("SetFilePointerEx", reinterpret(ptr byte, &seek), 4, moved);
    usize[1] single = {handle}; usize ended = 0;
    status resized = sh39_host_call("SetEndOfFile", reinterpret(ptr byte, &single), 1, ended);
    usize closed = 0; status released = sh39_host_call("CloseHandle", reinterpret(ptr byte, &single), 1, closed);
    return positioned.ok && moved != 0 && resized.ok && ended != 0 && released.ok && closed != 0;
}

unsafe bool sh39_dependency_fixture_run(text compiler, text root, text output, usize index, bool script, bool admitted, ref DBuffer report) {
    text mode = "native"; if script { mode = "script"; }
    text name = sh39_dependency_fixture_name(index); text directory = sh39_library_join(output, text.concat(text.concat(name, "-"), mode));
    text native_directory = sh39_library_join(output, text.concat(name, "-native")); text helper = sh39_library_join(native_directory, "program.exe");
    DBuffer original = sh39_library_read(sh39_library_join(root, sh39_dependency_fixture(index)), 131072);
    DBuffer authored = d_buffer_create(original.length + 256); d_put_raw(authored, original.data, original.length);
    if script {
        if index == 5 { d_put(authored, "\nmain();\n"); }
        else { d_put(authored, "\ni32 sdk_exit = main(); io.print(\"sdk-exit=\"); io.print(sdk_exit); io.println(\"\");\n"); }
    }
    DBuffer bindings = d_buffer_create(65536);
    bool prepared = admitted && original.ok && authored.ok && sh39_library_mkdir(directory) &&
        sh39_library_write(sh39_library_join(directory, "main.p"), authored) && sh39_dependency_sdk(root, directory, bindings);
    d_buffer_destroy(bindings); d_buffer_destroy(authored); d_buffer_destroy(original);
    d_put(report, "{\"name\":"); sh39_library_json(report, text.concat(text.concat(name, "-"), mode));
    d_put(report, ",\"mode\":"); sh39_library_json(report, mode); d_put(report, ",\"fixture\":"); sh39_library_json(report, sh39_dependency_fixture(index));
    d_put(report, ",\"fixture_sha256\":"); sh39_library_json(report, sh39_dependency_fixture_hash(index));
    DBuffer command = d_buffer_create(32768); bool passed = prepared;
    if !script && index != 5 {
        if prepared { d_put_byte(report, 44); passed = sh39_library_build(compiler, root, directory, false, report); }
    }
    if script {
        sh39_host_quote(command, compiler); d_put(command, " script"); sh39_library_arg(command, sh39_library_join(directory, "main.p")); d_put(command, " --");
        if index == 0 || index == 2 || index == 3 || index == 4 { sh39_library_arg(command, "--helper"); sh39_library_arg(command, helper); }
    } else if index == 5 {
        sh39_host_quote(command, compiler); d_put(command, " build"); sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json")));
        sh39_library_arg(command, text.concat("--output=", helper)); d_put(command, " --no-cache");
    } else { sh39_host_quote(command, helper); }
    if index == 6 { sh39_library_arg(command, sh39_library_join(directory, "native.zip")); }
    if index == 8 { sh39_library_arg(command, sh39_library_join(output, "oversized.zip")); }
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool executed = false; if passed { executed = sh39_dependency_observe(command, root, 120000, captured); }
    DBuffer expected = d_buffer_create(512); d_put(expected, sh39_dependency_expected(index));
    if script && index != 5 { d_put(expected, "sdk-exit=0\n"); }
    if index == 5 {
        bool rejected = native_contains(d_buffer_text(captured.errors), "OPENC-OWN-USE-AFTER-MOVE-001") || native_contains(d_buffer_text(captured.output), "OPENC-OWN-USE-AFTER-MOVE-001");
        passed = executed && captured.exit_code != 0 && rejected && sh39_library_attributes(helper) == 4294967295;
    } else { passed = executed && captured.exit_code == 0 && captured.errors.length == 0 && d_buffer_text(captured.output) == d_buffer_text(expected); }
    d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command)); d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, captured);
    d_put(report, ",\"expected_stdout\":"); sh39_library_json(report, d_buffer_text(expected)); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put_byte(report, 125);
    d_buffer_destroy(expected); d_buffer_destroy(command); return passed && report.ok;
}

unsafe bool sh39_dependency_captures(text compiler, text root, bool admitted, ref DBuffer report, ref usize passed) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool capture-check");
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = admitted && sh39_dependency_observe(command, root, 60000, captured) && captured.exit_code == 0 && captured.errors.length == 0;
    text contents = d_buffer_text(captured.output); bool valid = ran && sh39_json_valid(contents) &&
        sh39_library_field(contents, "schema") == "openc.sh39.process-tests.v1" && sh39_library_raw(contents, "passed") == "true";
    text rows = sh39_library_raw(contents, "cases"); JsonState state = JsonState{cursor = 0, failed = false}; usize index = 0;
    while index < 20 {
        text row = sh39_library_next(rows, state); bool okay = valid && row != "" && sh39_library_field(row, "name") == sh39_dependency_capture_name(index) && sh39_library_raw(row, "passed") == "true";
        d_put(report, ",{\"name\":"); sh39_library_json(report, sh39_dependency_capture_name(index)); d_put(report, ",\"mode\":\"embedded-capture\",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125);
        if okay { passed = passed + 1; } else { valid = false; } index = index + 1;
    }
    bool exact = sh39_library_next(rows, state) == "" && !state.failed; d_put(report, "],\"capture_command\":"); sh39_library_json(report, d_buffer_text(command));
    d_put(report, ",\"capture_measurement\":"); sh39_library_capture_json(report, captured); d_buffer_destroy(command); return valid && exact;
}

unsafe bool sh39_dependency_host_gate(text compiler, text root, text output, ref DBuffer report) {
    DBuffer image = sh39_library_read(compiler, 20971520); usize bytes = image.length; bool admitted = image.ok && bytes > 0 && bytes < 20971520; d_buffer_destroy(image);
    DBuffer digest = d_buffer_create(65); admitted = cli_workflow_sha256(compiler, digest) && digest.length == 64 && admitted;
    DBuffer before = d_buffer_create(2097152); admitted = sh39_dependency_bindings(root, before) && sh39_library_mkdir(output) && admitted;
    if admitted { admitted = sh39_dependency_oversized(sh39_library_join(output, "oversized.zip")); }
    d_put(report, "{\"schema\":\"openc.sh39.host_archive_gate.v1\",\"gate\":\"sh39-host-archive\",\"implementation_language\":\"OpenC\",\"partial\":false,\"python_invoked\":false,\"reused_legacy_report\":false,\"libraries\":\"embedded\",\"compiler_sha256\":"); sh39_library_json(report, d_buffer_text(digest));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, bytes); d_put(report, ",\"compiler_size_goal_met\":"); native_put_bool(report, bytes > 0 && bytes <= 12582912);
    d_put(report, ",\"compiler_redesign_warning\":"); native_put_bool(report, bytes >= 20971520); d_put(report, ",\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"frozen_source_bindings\":"); sh39_library_bindings_json(report, before); d_put(report, ",\"cases\":[");
    usize index = 0; usize passed = 0;
    while index < 9 {
        if index != 0 { d_put_byte(report, 44); } if sh39_dependency_fixture_run(compiler, root, output, index, false, admitted, report) { passed = passed + 1; }
        d_put_byte(report, 44); if sh39_dependency_fixture_run(compiler, root, output, index, true, admitted, report) { passed = passed + 1; } index = index + 1;
    }
    bool captures = sh39_dependency_captures(compiler, root, admitted, report, passed);
    DBuffer after = d_buffer_create(2097152); bool immutable = sh39_dependency_bindings(root, after) && sh39_library_same(before, after) && sh39_library_hash(compiler, d_buffer_text(digest));
    bool complete = admitted && immutable && captures && passed == 38 && report.ok;
    d_put(report, ",\"required_observations\":38,\"observations\":38,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); d_buffer_destroy(after); d_buffer_destroy(before); d_buffer_destroy(digest); return complete && written;
}
