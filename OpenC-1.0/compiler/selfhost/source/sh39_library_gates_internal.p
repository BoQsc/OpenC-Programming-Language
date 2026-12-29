import system.file;
import system.memory;
import system.path;
import system.text;

unsafe void sh39_library_bindings_json(ref DBuffer report, ref DBuffer bindings) {
    d_put_byte(report, 91); usize cursor = 0; usize count = 0;
    while cursor < bindings.length {
        usize first = cursor; while cursor < bindings.length && *(bindings.data + cursor) != cast(byte, 0) { cursor = cursor + 1; }
        if cursor == bindings.length || bindings.length - cursor < 66 { report.ok = false; break; }
        if count != 0 { d_put_byte(report, 44); } d_put(report, "{\"path\":"); sh39_library_json(report, text.from_utf8(bindings.data + first, cursor - first));
        d_put(report, ",\"sha256\":"); sh39_library_json(report, text.from_utf8(bindings.data + cursor + 1, 64)); d_put_byte(report, 125);
        cursor = cursor + 66; count = count + 1;
    }
    d_put_byte(report, 93);
}

unsafe bool sh39_library_hash_input(text filename, usize limit, ref DBuffer bindings) {
    DBuffer source = sh39_library_read(filename, limit); DBuffer digest = d_buffer_create(65);
    if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    d_put(bindings, filename); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10);
    bool okay = source.ok && digest.ok && digest.length == 64 && bindings.ok; d_buffer_destroy(source); d_buffer_destroy(digest); return okay;
}

unsafe bool sh39_library_runtime_sources(text project_path, ref DBuffer bindings) {
    text base = path.directory(project_path);
    DBuffer project = sh39_library_read(project_path, 131072); bool okay = project.ok && sh39_library_hash_input(project_path, 131072, bindings);
    text modules = sh39_library_raw(d_buffer_text(project), "modules"); JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(modules, state, 123) { d_buffer_destroy(project); return false; }
    while !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        project_json_string(modules, state); if !project_json_take(modules, state, 58) { break; }
        if !project_json_take(modules, state, 91) { break; }
        while !state.failed {
            project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 93 { break; }
            TextSpan path = project_json_string(modules, state); if state.failed { break; }
            text relative = sh39_library_slice(modules, path.start, path.length);
            okay = sh39_library_hash_input(sh39_library_join(base, relative), 16777216, bindings) && okay;
            project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 93 { break; } if !project_json_take(modules, state, 44) { break; }
        }
        if !project_json_take(modules, state, 93) { break; }
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; } if !project_json_take(modules, state, 44) { break; }
    }
    if !project_json_take(modules, state, 125) { okay = false; } d_buffer_destroy(project); return okay && !state.failed;
}

unsafe bool sh39_library_sources(text root, text group, text runtime_project, ref DBuffer bindings) {
    text name = sh39_library_slice(group, 5, text.byte_length(group) - 5);
    bool okay = sh39_library_hash_input(sh39_library_join(root, text.concat(text.concat("compiler/selfhost/verify_sh38_", name), ".py")), 131072, bindings);
    DBuffer registration = sh39_library_read(sh39_library_join(root, "standard_library/openc.project.json"), 131072);
    text modules = sh39_library_raw(d_buffer_text(registration), "modules"); text[10] names = {"file", "io", "memory", "process", "text", "data", "numeric", "utility", "document", "binary"}; usize index = 0;
    okay = registration.ok && sh39_library_hash_input(sh39_library_join(root, "standard_library/openc.project.json"), 131072, bindings) && okay;
    while index < 10 {
        bool selected = index < 5 || (index == 5 && group != "sh38-binary") || ((index == 6 || index == 7) && group == "sh38-utilities") || (index == 8 && group == "sh38-documents") || (index == 9 && group == "sh38-binary");
        if selected {
            text list = sh39_library_raw(modules, text.concat("system.", names[index])); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
            while !state.failed { text value = sh39_library_next(list, state); if value == "" { break; } text relative = sh39_library_decode(value); okay = sh39_library_hash_input(sh39_library_join(sh39_library_join(root, "standard_library"), relative), 131072, bindings) && okay; count = count + 1; }
            if count == 0 || state.failed { okay = false; }
        }
        index = index + 1;
    }
    d_buffer_destroy(registration);
    if group == "sh38-data" { okay = runtime_project != "" && sh39_library_hash_input(sh39_library_join(root, "programs/SH38_DATA_REPORT/main.p"), 131072, bindings) && sh39_library_runtime_sources(runtime_project, bindings) && okay; }
    if group == "sh38-documents" { okay = sh39_library_hash_input(sh39_library_join(root, "programs/SH38_LIVE_DOCUMENT/main.p"), 131072, bindings) && okay; }
    if group == "sh38-binary" { okay = sh39_library_hash_input(sh39_library_join(root, "programs/SH38_BINARY_TOOL/main.p"), 131072, bindings) && okay; }
    if group == "sh38-utilities" { okay = sh39_library_hash_input(sh39_library_join(root, "compiler/selfhost/verify_sh38_wide_copies.py"), 131072, bindings) && okay; }
    return okay && bindings.ok;
}

unsafe bool sh39_library_internal_project(text root, text directory, ref DBuffer probe, ref DBuffer report) {
    return sh39_library_internal_project_from(sh39_library_join(root, "compiler/selfhost/openc.project.json"), directory, probe, report);
}

unsafe bool sh39_library_internal_project_from(text runtime_project, text directory, ref DBuffer probe, ref DBuffer report) {
    text base = path.directory(runtime_project); DBuffer original = sh39_library_read(runtime_project, 131072);
    text modules = sh39_library_raw(d_buffer_text(original), "modules"); JsonState state = JsonState{cursor = 0, failed = false};
    DBuffer project = d_buffer_create(262144); ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{");
    bool okay = original.ok && probe.ok && sh39_library_write(sh39_library_join(directory, "main.p"), probe); usize renamed = 0; usize module_count = 0;
    if !project_json_take(modules, state, 123) { okay = false; }
    while okay && !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(modules, state); text module = sh39_library_slice(modules, key.start, key.length);
        if !project_json_take(modules, state, 58) || !project_json_take(modules, state, 91) { okay = false; break; }
        if module_count != 0 { d_put_byte(project, 44); } sh39_library_json(project, module); d_put(project, ":["); usize count = 0;
        while !state.failed {
            project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 93 { break; }
            TextSpan item = project_json_string(modules, state); text relative = sh39_library_slice(modules, item.start, item.length); text filename = sh39_library_join(base, relative);
            if module == "openc.selfhost.main" && cli_release_has_suffix(relative, "/main_driver.p") {
                DBuffer driver = sh39_library_read(filename, 262144); DBuffer changed = d_buffer_create(driver.length + 128);
                text pattern = "unsafe i32 main()"; usize first = native_find(d_buffer_text(driver), pattern);
                bool unique = first < driver.length && !native_contains(sh39_library_slice(d_buffer_text(driver), first + text.byte_length(pattern), driver.length - first - text.byte_length(pattern)), pattern);
                sh39_library_replace(changed, d_buffer_text(driver), pattern, "unsafe i32 unused_compiler_entry()"); filename = sh39_library_join(directory, "main_driver.p");
                okay = driver.ok && changed.ok && unique && sh39_library_write(filename, changed) && okay; renamed = renamed + 1; d_buffer_destroy(driver); d_buffer_destroy(changed);
            }
            if count != 0 { d_put_byte(project, 44); } sh39_library_json(project, filename); count = count + 1;
            project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 93 { break; } if !project_json_take(modules, state, 44) { break; }
        }
        if module == "openc.selfhost.main" { if count != 0 { d_put_byte(project, 44); } sh39_library_json(project, sh39_library_join(directory, "main.p")); }
        d_put_byte(project, 93); if !project_json_take(modules, state, 93) { okay = false; break; } module_count = module_count + 1;
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; } if !project_json_take(modules, state, 44) { break; }
    }
    if !project_json_take(modules, state, 125) { okay = false; } d_put(project, "}");
    text subsystem = sh39_library_raw(d_buffer_text(original), "subsystem"); if subsystem != "" { d_put(project, ",\"subsystem\":"); d_put(project, subsystem); }
    text manifest = sh39_library_field(d_buffer_text(original), "windows_manifest"); if manifest != "" { d_put(project, ",\"windows_manifest\":"); sh39_library_json(project, sh39_library_join(base, manifest)); }
    d_put(project, "}"); d_buffer_destroy(original); d_put(report, ",\"runtime_entry_renamed_exactly_once\":"); native_put_bool(report, renamed == 1);
    return okay && !state.failed && renamed == 1 && module_count != 0 && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project);
}

unsafe void sh39_library_u32(ref DBuffer target, usize value) {
    usize index = 0; while index < 4 { d_put_byte(target, cast(u8, (value >> (index * 8)) & 255)); index = index + 1; }
}

unsafe bool sh39_library_persistent(text compiler, text output, text directory, ref DBuffer report) {
    bool okay = sh39_library_mkdir(directory); text events = sh39_library_join(directory, "events.txt"); okay = sh39_library_put_file(events, "") && okay;
    DBuffer quoted = d_buffer_create(32768); sh39_library_json(quoted, events);
    DBuffer declaration = d_buffer_create(65536);
    d_put(declaration, "import system.file; import system.text; resource ScopeMarker { usize identifier; } void marker_destroy(own ScopeMarker value) { text before; status read=file.read_text("); d_put(declaration, d_buffer_text(quoted));
    d_put(declaration, ",out before); if !read.ok { return; } text identifier; status formatted=text.format_u64(cast(u64,value.identifier),out identifier); if !formatted.ok { return; } status written=file.write_text("); d_put(declaration, d_buffer_text(quoted));
    d_put(declaration, ",text.concat(before,identifier)); if !written.ok { return; } } ScopeMarker held=ScopeMarker{identifier=9}; scope marker_destroy(held);");
    DBuffer observer = d_buffer_create(32768); d_put(observer, "text observed; status read=file.read_text("); d_put(observer, d_buffer_text(quoted)); d_put(observer, ",out observed); if read.ok { io.println(observed); }");
    DBuffer second = d_buffer_create(65536); d_put(second, "void shift_source(){} { ScopeMarker child=ScopeMarker{identifier=3}; scope marker_destroy(child); } "); d_put(second, d_buffer_text(observer));
    DBuffer fourth = d_buffer_create(65536); d_put(fourth, "import system.file; "); d_put(fourth, d_buffer_text(observer));
    text[5] cells = {d_buffer_text(declaration), d_buffer_text(second), ":reset", d_buffer_text(fourth), ":quit"};
    DBuffer requests = d_buffer_create(1048576); usize index = 0;
    while index < 5 { d_put(requests, "SH28"); sh39_library_u32(requests, 1); sh39_library_u32(requests, 1); sh39_library_u32(requests, text.byte_length(cells[index])); d_put(requests, cells[index]); index = index + 1; }
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " --sh28-session-worker");
    Sh39Capture captured = sh39_capture_create(4194304); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = okay && requests.ok && command.ok && sh39_process_capture(d_buffer_text(command), directory, d_buffer_text(requests), 30000, captured);
    okay = ran && sh39_library_capture_ok(captured, 134217728, 4194304) && captured.exit_code == 0 && captured.errors.length == 0;
    usize cursor = 0; usize completed = 0; DBuffer printed = d_buffer_create(65536);
    while okay && cursor < captured.output.length {
        if captured.output.length - cursor < 16 || sh39_host_number(captured.output.data, cursor, 4) != 942819411 || sh39_host_number(captured.output.data, cursor + 4, 4) != 1 { okay = false; break; }
        usize kind = sh39_host_number(captured.output.data, cursor + 8, 4); usize length = sh39_host_number(captured.output.data, cursor + 12, 4); cursor = cursor + 16;
        if length > 1048576 || length > captured.output.length - cursor { okay = false; break; }
        if kind == 2 { d_put_raw(printed, captured.output.data + cursor, length); }
        else if kind == 5 {
            text wanted = ""; if completed == 1 { wanted = "3\n"; } if completed == 3 { wanted = "39\n"; }
            if length != 4 || sh39_host_number(captured.output.data, cursor, 4) != 0 || d_buffer_text(printed) != wanted { okay = false; } printed.length = 0; completed = completed + 1;
        } else if (kind == 3 || kind == 6) && length == 0 {} else { okay = false; }
        cursor = cursor + length;
    }
    DBuffer actual = sh39_library_read(events, 64); okay = completed == 5 && printed.length == 0 && actual.ok && d_buffer_text(actual) == "39" && okay;
    sh39_library_write(sh39_library_join(directory, "requests.bin"), requests); sh39_library_write(sh39_library_join(directory, "responses.bin"), captured.output);
    d_put(report, ",\"completed_cells\":"); d_put_usize(report, completed); d_put(report, ",\"events\":"); sh39_library_json(report, d_buffer_text(actual)); d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, captured);
    d_buffer_destroy(quoted); d_buffer_destroy(declaration); d_buffer_destroy(observer); d_buffer_destroy(second); d_buffer_destroy(fourth); d_buffer_destroy(requests); d_buffer_destroy(command); d_buffer_destroy(printed); d_buffer_destroy(actual); return okay;
}
