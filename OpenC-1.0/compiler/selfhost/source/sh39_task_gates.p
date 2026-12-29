import system.file;
import system.memory;
import system.text;

text sh39_task_inventory_digest() { return "37fc604eef3787508ac597fd3f95a14e86e1b14e8f7c89b64fc53b8f1399ab66"; }

unsafe text sh39_task_full_path(text filename) {
    ptr byte input = sh28_platform_utf16(filename); ptr byte output = memory.alloc(65536); if input == null || output == null { memory.free(input); memory.free(output); return ""; } scope memory.free(input); scope memory.free(output);
    usize returned = 0; usize[4] arguments = {sh28_address(input), 32768, sh28_address(output), 0}; status normalized = sh39_host_call("GetFullPathNameW", reinterpret(ptr byte, &arguments), 4, returned); if !normalized.ok || returned == 0 || returned >= 32768 { return ""; }
    DBuffer encoded = d_buffer_create(returned * 3 + 1); usize index = 0;
    while index < returned { usize scalar = sh39_host_number(output, index * 2, 2); index = index + 1;
        if scalar >= 55296 && scalar <= 56319 { if index == returned { encoded.ok = false; break; } usize low = sh39_host_number(output, index * 2, 2); index = index + 1; if low < 56320 || low > 57343 { encoded.ok = false; break; } scalar = 65536 + (scalar - 55296) * 1024 + low - 56320; }
        else if scalar >= 56320 && scalar <= 57343 { encoded.ok = false; break; } sh28_platform_put_scalar(encoded, scalar);
    }
    text result = ""; if encoded.ok { result = text.concat(d_buffer_text(encoded), ""); } d_buffer_destroy(encoded); return result;
}

unsafe bool sh39_task_project(text root, text directory) {
    DBuffer registration = sh39_library_read(sh39_library_join(root, "standard_library/openc.project.json"), 131072);
    text modules = sh39_library_raw(d_buffer_text(registration), "modules");
    DBuffer project = d_buffer_create(32768); ptr byte owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(owner);
    d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[\"main.p\"]");
    text[7] names = {"file", "io", "memory", "path", "process", "task", "text"}; usize index = 0; bool okay = registration.ok;
    while index < 7 {
        text module = text.concat("system.", names[index]); text list = sh39_library_raw(modules, module); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
        d_put_byte(project, 44); sh39_library_json(project, module); d_put(project, ":[");
        while !state.failed { text raw = sh39_library_next(list, state); if raw == "" { break; } if count != 0 { d_put_byte(project, 44); }
            sh39_library_json(project, text.concat("@openc/standard_library/", sh39_library_decode(raw))); count = count + 1; }
        if state.failed || count == 0 { okay = false; } d_put_byte(project, 93); index = index + 1;
    }
    d_put(project, "}}"); d_buffer_destroy(registration); return sh39_library_write(sh39_library_join(directory, "openc.project.json"), project) && okay;
}

unsafe bool sh39_task_prepare(text compiler, text root, text directory, text filename, text digest, bool script, bool authored, ref DBuffer report) {
    bool okay = sh39_library_mkdir(directory) && sh39_library_hash(filename, digest);
    DBuffer source = sh39_library_read(filename, 131072); DBuffer generated = d_buffer_create(131136); ptr byte owner = reinterpret(ptr byte, &generated); scope d_buffer_destroy_owner(owner);
    if authored && (native_contains(d_buffer_text(source), "unsafe") || native_contains(d_buffer_text(source), "external(")) { okay = false; }
    d_put_raw(generated, source.data, source.length); okay = source.ok && sh39_library_write(sh39_library_join(directory, "main.p"), generated) && sh39_task_project(root, directory) && okay; d_buffer_destroy(source);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " check"); sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json")));
    Sh39Capture checked = sh39_capture_create(1048576); ptr byte checked_owner = reinterpret(ptr byte, &checked); scope sh39_capture_destroy_owner(checked_owner);
    bool ran = okay && command.ok && sh39_process_capture(d_buffer_text(command), root, "", 120000, checked);
    d_put(report, "\"check\":"); sh39_library_capture_json(report, checked); d_buffer_destroy(command);
    okay = ran && sh39_library_capture_ok(checked, 268435456, 1048576) && checked.exit_code == 0 && okay;
    if script { d_put(generated, "\nprocess.exit(main());\n"); okay = sh39_library_write(sh39_library_join(directory, "main.p"), generated) && okay; }
    else { d_put(report, ",\"build\":{"); if okay { okay = sh39_library_build(compiler, root, directory, false, report); } d_put_byte(report, 125); }
    return okay && generated.ok && sh39_library_hash(filename, digest);
}

unsafe text sh39_task_argument(text value, text helper, text working, text marker) {
    if value == "$HELPER" { return helper; } if value == "$WORKING" { return working; } if value == "$MARKER" { return marker; } return value;
}

unsafe bool sh39_task_bindings(text root, ref DBuffer bindings) {
    text[8] files = {"compiler/selfhost/verify_sh38_tasks.py", "standard_library/system.task/source/task.p", "standard_library/system.task/imports.json", "standard_library/system.task/README.md",
        "programs/SH38_TASK_PIPELINE/main.p", "programs/SH38_TASK_PIPELINE/openc.project.json", "programs/SH38_TASK_PIPELINE/README.md", "standard_library/openc.project.json"};
    usize index = 0; bool okay = true; while index < 8 { okay = sh39_library_hash_input(sh39_library_join(root, files[index]), 131072, bindings) && okay; index = index + 1; } return okay;
}

unsafe bool sh39_task_case(text compiler, text root, text output, text row, bool script, text helper, text working, bool helper_ready, ref DBuffer report) {
    text name = sh39_library_field(row, "name"); text mode = "native"; if script { mode = "script"; } text identity = text.concat(name, text.concat(":", mode));
    text directory = sh39_library_join(output, text.concat(name, text.concat("-", mode))); text marker = sh39_library_join(directory, "live-marker.txt");
    d_put(report, "{\"id\":"); sh39_library_json(report, identity); d_put(report, ",\"name\":"); sh39_library_json(report, name); d_put(report, ",\"mode\":"); sh39_library_json(report, mode); d_put_byte(report, 44);
    bool okay = sh39_task_prepare(compiler, root, directory, sh39_library_join(root, sh39_library_field(row, "source")), sh39_library_field(row, "source_sha256"), script, sh39_library_raw(row, "safe_authored") == "true", report);
    okay = helper_ready && sh39_library_attributes(sh39_library_join(directory, "OpenC-control-absent.exe")) == 4294967295 && okay;
    DBuffer command = d_buffer_create(32768); if script { sh39_host_quote(command, compiler); d_put(command, " script"); sh39_library_arg(command, sh39_library_join(directory, "main.p")); d_put(command, " --"); }
    else { sh39_host_quote(command, sh39_library_join(directory, "program.exe")); }
    JsonState arguments_state = JsonState{cursor = 0, failed = false}; text arguments = sh39_library_raw(row, "arguments");
    while !arguments_state.failed { text argument = sh39_library_next(arguments, arguments_state); if argument == "" { break; } sh39_library_arg(command, sh39_task_argument(sh39_library_decode(argument), helper, working, marker)); }
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = okay && !arguments_state.failed && command.ok && sh39_process_capture(d_buffer_text(command), directory, "", 90000, captured);
    text expected_errors = sh39_library_field(row, "stderr"); text actual_errors = d_buffer_text(captured.errors); bool errors_match = actual_errors == expected_errors;
    if sh39_library_raw(row, "stderr_order_independent") == "true" { errors_match = actual_errors == "producer-error\nconsumer-error\n" || actual_errors == "consumer-error\nproducer-error\n"; }
    okay = ran && sh39_library_capture_ok(captured, 134217728, 1048576) && captured.exit_code == cast(i32, sh39_json_integer(row, "exit")) && d_buffer_text(captured.output) == sh39_library_field(row, "stdout") && errors_match && okay;
    if sh39_library_raw(row, "marker_required") == "true" { DBuffer contents = sh39_library_read(marker, 128); okay = contents.ok && d_buffer_text(contents) == "consumer-read-before-producer-exit" && okay; d_buffer_destroy(contents); }
    d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command)); d_buffer_destroy(command); d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, captured);
    d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125); return okay && report.ok;
}

unsafe bool sh39_task_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    if gate_name != "sh38-tasks" { return false; }
    text inventory_path = sh39_library_join(root, "tests/sh39/task-gates/inventory.json"); DBuffer inventory = sh39_library_read(inventory_path, 131072); ptr byte owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(owner);
    text spec = d_buffer_text(inventory); bool admitted = inventory.ok && sh39_json_valid(spec) && sh39_json_integer(spec, "required_observations") == 38 && sh39_library_hash(inventory_path, sh39_task_inventory_digest());
    DBuffer compiler_hash = d_buffer_create(65); DBuffer compiler_image = sh39_library_read(compiler, 20971520); usize compiler_bytes = compiler_image.length;
    admitted = compiler_image.ok && compiler_bytes != 0 && compiler_bytes < 20971520 && cli_workflow_sha256(compiler, compiler_hash) && compiler_hash.length == 64 && admitted; d_buffer_destroy(compiler_image);
    admitted = sh39_library_hash(sh39_library_join(root, sh39_library_field(spec, "authority")), sh39_library_field(spec, "authority_sha256")) && sh39_library_mkdir(output) && admitted;
    DBuffer before = d_buffer_create(131072); admitted = sh39_task_bindings(root, before) && admitted;
    d_put(report, "{\"schema\":\"openc.sh39.tasks.v1\",\"gate\":\"sh38-tasks\",\"implementation_language\":\"OpenC\",\"libraries\":\"embedded\",\"execution\":\"both\",\"python_invoked\":false,\"reused_legacy_report\":false,\"partial\":false,\"compiler_sha256\":"); sh39_library_json(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, compiler_bytes); d_put(report, ",\"compiler_size_goal_met\":"); native_put_bool(report, compiler_bytes != 0 && compiler_bytes <= 12582912);
    d_put(report, ",\"frozen_source_bindings\":"); sh39_library_bindings_json(report, before); d_put(report, ",\"helper\":{");
    text helper_directory = sh39_library_join(output, "helper"); bool helper_ready = admitted && sh39_task_prepare(compiler, root, helper_directory, sh39_library_join(root, sh39_library_field(spec, "helper")), sh39_library_field(spec, "helper_sha256"), false, false, report);
    text helper = sh39_library_join(helper_directory, "program.exe"); d_put(report, ",\"status\":"); sh39_put_status(report, helper_ready); d_put(report, "},\"cases\":[");
    text working = sh39_task_full_path(sh39_library_join(output, "cwd space 世界🙂")); bool ready = admitted && working != "" && sh39_library_mkdir(working); text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    if ready { while !state.failed { text row = sh39_library_next(rows, state); if row == "" { break; } usize mode = 0;
        while mode < 2 { if count != 0 { d_put_byte(report, 44); } if sh39_task_case(compiler, root, output, row, mode == 1, helper, working, helper_ready, report) { passed = passed + 1; } count = count + 1; mode = mode + 1; } if count > 38 { state.failed = true; break; }
    } }
    DBuffer after = d_buffer_create(131072); bool immutable = sh39_task_bindings(root, after) && sh39_library_same(before, after) && sh39_library_hash(inventory_path, sh39_task_inventory_digest()) && sh39_library_hash(compiler, d_buffer_text(compiler_hash));
    bool complete = admitted && helper_ready && ready && !state.failed && count == 38 && passed == 38 && immutable;
    d_put(report, "],\"required_observations\":38,\"observations\":"); d_put_usize(report, count); d_put(report, ",\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"coverage\":[\"process-streams\",\"pipelines\",\"timeouts-cancellation\",\"limits-cleanup\"],\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); d_buffer_destroy(compiler_hash); d_buffer_destroy(before); d_buffer_destroy(after); return complete && written;
}
