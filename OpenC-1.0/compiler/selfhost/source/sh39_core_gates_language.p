import system.text;

unsafe bool sh39_core_language_project(text directory, bool reverse, bool script) {
    DBuffer project = d_buffer_create(4096); d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{");
    text app = "[\"main.p\"]"; if script { app = "[\"script.p\"]"; }
    if reverse { d_put(project, "\"library.beta\":[\"beta.p\"],\"library.alpha\":[\"alpha.p\"],\"app.main\":"); d_put(project, app); }
    else { d_put(project, "\"app.main\":"); d_put(project, app); d_put(project, ",\"library.alpha\":[\"alpha.p\"],\"library.beta\":[\"beta.p\"]"); }
    if script { d_put(project, ",\"system.file\":[],\"system.io\":[],\"system.memory\":[],\"system.path\":[],\"system.process\":[],\"system.text\":[]"); }
    d_put(project, "}}"); text filename = "native.project.json"; if script { filename = "openc.project.json"; }
    bool written = sh39_library_write(sh39_library_join(directory, filename), project); d_buffer_destroy(project); return written;
}

unsafe bool sh39_core_language_span(text source, ref Sh39Capture checked, ref Sh39Capture built) {
    text output = d_buffer_text(built.output); text prefix = "ACCEPTANCE_DETAIL locals initializer_type "; usize cursor = native_find(output, prefix); if cursor == text.byte_length(output) { return false; } cursor = cursor + text.byte_length(prefix);
    usize field = 0; usize offset = 0;
    while field < 3 {
        usize start = cursor; while byte_at_or_zero(output, cursor) >= 48 && byte_at_or_zero(output, cursor) <= 57 { cursor = cursor + 1; }
        if start == cursor { return false; } if field == 1 { offset = native_parse_usize(sh39_library_slice(output, start, cursor - start)); }
        if field < 2 { if byte_at_or_zero(output, cursor) != 32 { return false; } cursor = cursor + 1; } field = field + 1;
    }
    if offset > text.byte_length(source) { return false; } usize line = 1; usize column = 1; cursor = 0;
    while cursor < offset { if byte_at_or_zero(source, cursor) == 10 { line = line + 1; column = 1; } else { column = column + 1; } cursor = cursor + 1; }
    DBuffer location = d_buffer_create(128); d_put(location, "main.p:"); d_put_usize(location, line); d_put_byte(location, 58); d_put_usize(location, column); d_put_byte(location, 58);
    bool matched = location.ok && native_contains(d_buffer_text(built.errors), d_buffer_text(location)) && native_contains(d_buffer_text(checked.errors), d_buffer_text(location)); d_buffer_destroy(location); return matched;
}

unsafe bool sh39_core_language_case(text compiler, text output, text row, bool reverse, ref Sh39CoreRun run) {
    text name = sh39_library_field(row, "name"); text identity = name; if reverse { identity = text.concat(name, "-reordered"); }
    text directory = sh39_library_join(output, identity); text source = text.concat(sh39_library_field(row, "source"), "\n"); bool accepted = sh39_library_raw(row, "accepted") == "true";
    bool prepared = sh39_library_mkdir(directory) && sh39_library_put_file(sh39_library_join(directory, "main.p"), source) && sh39_library_put_file(sh39_library_join(directory, "alpha.p"), "export struct Item { i32 number; }\nstruct Secret { i32 number; }\nexport i32 visible() { return 7; }\ni32 hidden() { return 9; }\n") && sh39_library_put_file(sh39_library_join(directory, "beta.p"), "export struct Item { u64 other; }\n") && sh39_core_language_project(directory, reverse, false);
    text project = sh39_library_join(directory, "native.project.json"); text binary = sh39_library_join(directory, "program.exe");
    Sh39Capture checked = sh39_capture_create(2097152); Sh39Capture built = sh39_capture_create(2097152); Sh39Capture executed = sh39_capture_create(2097152); Sh39Capture scripted = sh39_capture_create(2097152);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " check"); sh39_library_arg(command, text.concat("--project=", project));
    bool check_ran = prepared && sh39_core_run(command, directory, 30000, 268435456, 67108864, 2097152, checked, run.observations);
    bool build_ran = prepared && sh39_core_extra_build(compiler, project, binary, directory, built, run);
    bool native_ok = check_ran && build_ran && (checked.exit_code == 0) == accepted && (built.exit_code == 0) == accepted;
    if accepted { bool ran = native_ok && sh39_core_execute(binary, directory, 10000, 268435456, 67108864, 2097152, executed, run.observations); native_ok = ran && executed.exit_code == cast(i32, sh39_json_integer(row, "expected_exit")) && native_ok; }
    else { native_ok = native_ok && sh39_library_attributes(binary) == 4294967295; }
    if starts_with_ascii(name, 0, "initializer-diagnostic-") { sh39_platform_check(run.checks, text.concat(identity, "_exact_byte_line_column"), check_ran && build_ran && sh39_core_language_span(source, checked, built)); }
    DBuffer script = d_buffer_create(text.byte_length(source) + 128); d_put(script, "import system.io;\n"); d_put(script, sh39_library_field(row, "source")); d_put(script, "\ni32 sh37_result = main(); io.print(sh37_result);\n");
    bool script_ready = prepared && script.ok && sh39_library_write(sh39_library_join(directory, "script.p"), script) && sh39_core_language_project(directory, reverse, true); d_buffer_destroy(script);
    command.length = 0; sh39_host_quote(command, compiler); d_put(command, " script"); sh39_library_arg(command, sh39_library_join(directory, "script.p"));
    bool script_ran = script_ready && sh39_core_run(command, directory, 30000, 268435456, 67108864, 2097152, scripted, run.observations);
    bool script_ok = script_ran && (scripted.exit_code == 0) == accepted;
    DBuffer expected = d_buffer_create(32); if accepted { d_put_usize(expected, sh39_json_integer(row, "expected_exit")); script_ok = script_ok && sh39_library_same(scripted.output, expected) && scripted.errors.length == 0; } d_buffer_destroy(expected);
    text[6] inputs = {"main.p", "alpha.p", "beta.p", "native.project.json", "script.p", "openc.project.json"}; bool bound = prepared; usize index = 0;
    while index < 6 { bound = sh39_core_extra_bind(sh39_library_join(directory, inputs[index]), 131072, run.bindings) && bound; index = index + 1; }
    if accepted && sh39_library_attributes(binary) != 4294967295 { bound = sh39_core_extra_bind(binary, 33554432, run.bindings) && bound; }
    bool passed = native_ok && script_ok && bound; sh39_platform_check(run.checks, identity, passed);
    d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &checked)); sh39_capture_destroy_owner(reinterpret(ptr byte, &built)); sh39_capture_destroy_owner(reinterpret(ptr byte, &executed)); sh39_capture_destroy_owner(reinterpret(ptr byte, &scripted)); return passed;
}

unsafe bool sh39_core_language_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39CoreRun run = sh39_core_begin(compiler, root, output, "compiler/selfhost/verify_sh37_language.py", "AUTHORITY_HASH", "sh39_core_gates_language.p"); ptr byte owner = reinterpret(ptr byte, &run); scope sh39_core_destroy(owner);
    text inventory_path = sh39_library_join(root, "tests/sh39/core-gates/sh37-language.json"); DBuffer inventory = sh39_library_read(inventory_path, 131072); text spec = d_buffer_text(inventory);
    bool admitted = run.disk && inventory.ok && sh39_core_extra_bind(inventory_path, 131072, run.bindings) && sh39_library_hash(inventory_path, "INVENTORY_HASH") && sh39_platform_bind(root, "compiler/selfhost/source/sh39_core_gates_extra.p", run.bindings) && sh39_library_field(spec, "schema") == "openc.sh39.sh37_language_inventory.v1" && sh39_json_integer(spec, "case_count") == 23 && sh39_library_raw(spec, "allow_selection") == "false";
    sh39_platform_check(run.checks, "complete_original_23_case_inventory_bound", admitted); text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while admitted && !state.failed { text row = sh39_library_next(rows, state); if row == "" { break; } if count >= 23 { state.failed = true; break; } sh39_core_language_case(compiler, output, row, false, run); sh39_core_language_case(compiler, output, row, true, run); count = count + 1; }
    sh39_platform_check(run.checks, "all_46_cases_in_both_module_orders_completed", admitted && !state.failed && count == 23); d_buffer_destroy(inventory); return sh39_core_finish(run, "sh37-language", report);
}
