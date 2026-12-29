import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

unsafe text sh39_library_next(text array, ref JsonState state) {
    project_json_skip_space(array, state);
    if state.cursor == 0 { if !project_json_take(array, state, 91) { return ""; } }
    else if byte_at_or_zero(array, state.cursor) == 44 { state.cursor = state.cursor + 1; }
    project_json_skip_space(array, state); if byte_at_or_zero(array, state.cursor) == 93 { state.cursor = state.cursor + 1; return ""; }
    usize start = state.cursor; if !sh39_json_value(array, state, 1) { state.failed = true; return ""; }
    text value = sh39_library_slice(array, start, state.cursor - start); project_json_skip_space(array, state);
    if byte_at_or_zero(array, state.cursor) != 44 && byte_at_or_zero(array, state.cursor) != 93 { state.failed = true; return ""; } return value;
}

unsafe text sh39_library_decode(text raw) {
    usize length = text.byte_length(raw); if length < 2 || byte_at_or_zero(raw, 0) != 34 || byte_at_or_zero(raw, length - 1) != 34 { return ""; }
    DBuffer decoded = d_buffer_create(length + 1); usize cursor = 1; usize end = length - 1;
    while decoded.ok && cursor < end {
        u8 value = byte_at_or_zero(raw, cursor); cursor = cursor + 1;
        if value != 92 { if value < 32 || value == 34 { decoded.ok = false; break; } d_put_byte(decoded, value); continue; }
        if cursor == end { decoded.ok = false; break; } u8 escaped = byte_at_or_zero(raw, cursor); cursor = cursor + 1;
        if escaped == 34 || escaped == 92 || escaped == 47 { d_put_byte(decoded, escaped); }
        else if escaped == 98 { d_put_byte(decoded, 8); } else if escaped == 102 { d_put_byte(decoded, 12); }
        else if escaped == 110 { d_put_byte(decoded, 10); } else if escaped == 114 { d_put_byte(decoded, 13); } else if escaped == 116 { d_put_byte(decoded, 9); }
        else if escaped == 117 {
            if end - cursor < 4 { decoded.ok = false; break; } usize scalar = 0; usize count = 0;
            while count < 4 { usize digit = sh39_library_digit(byte_at_or_zero(raw, cursor)); if digit > 15 { decoded.ok = false; break; } scalar = scalar * 16 + digit; cursor = cursor + 1; count = count + 1; }
            if !decoded.ok { break; }
            if scalar >= 55296 && scalar <= 56319 {
                if end - cursor < 6 || byte_at_or_zero(raw, cursor) != 92 || byte_at_or_zero(raw, cursor + 1) != 117 { decoded.ok = false; break; }
                cursor = cursor + 2; usize low = 0; count = 0;
                while count < 4 { usize digit = sh39_library_digit(byte_at_or_zero(raw, cursor)); if digit > 15 { decoded.ok = false; break; } low = low * 16 + digit; cursor = cursor + 1; count = count + 1; }
                if !decoded.ok || low < 56320 || low > 57343 { decoded.ok = false; break; } scalar = 65536 + (scalar - 55296) * 1024 + low - 56320;
            } else if scalar >= 56320 && scalar <= 57343 { decoded.ok = false; break; }
            sh28_platform_put_scalar(decoded, scalar);
        } else { decoded.ok = false; }
    }
    if !decoded.ok { d_buffer_destroy(decoded); return ""; } return d_buffer_text(decoded);
}

unsafe void sh39_library_replace(ref DBuffer target, text source, text pattern, text replacement) {
    usize cursor = 0; usize size = text.byte_length(pattern);
    if size == 0 { target.ok = false; return; }
    while cursor < text.byte_length(source) {
        if starts_with_ascii(source, cursor, pattern) { d_put(target, replacement); cursor = cursor + size; }
        else { d_put_byte(target, byte_at_or_zero(source, cursor)); cursor = cursor + 1; }
    }
}

unsafe text sh39_library_expand(text value, text compiler, text output, text directory, text mode) {
    DBuffer replaced = d_buffer_create(text.byte_length(value) + 32); sh39_library_replace(replaced, value, "@mode", mode); text expanded = d_buffer_text(replaced);
    if expanded == "@compiler" { d_buffer_destroy(replaced); return compiler; }
    text result = expanded;
    if starts_with_ascii(expanded, 0, "@output/") { result = sh39_library_join(output, sh39_library_slice(expanded, 8, text.byte_length(expanded) - 8)); }
    else if starts_with_ascii(expanded, 0, "@case/") { result = sh39_library_join(directory, sh39_library_slice(expanded, 6, text.byte_length(expanded) - 6)); }
    else { return expanded; }
    d_buffer_destroy(replaced); return result;
}

usize sh39_library_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); }
    if value >= 65 && value <= 70 { return cast(usize, value - 55); } return 256;
}

unsafe bool sh39_library_unhex(text value, ref DBuffer output) {
    if text.byte_length(value) % 2 != 0 { return false; } usize cursor = 0;
    while cursor < text.byte_length(value) {
        usize high = sh39_library_digit(byte_at_or_zero(value, cursor)); usize low = sh39_library_digit(byte_at_or_zero(value, cursor + 1));
        if high > 15 || low > 15 { return false; } d_put_byte(output, cast(u8, high * 16 + low)); cursor = cursor + 2;
    }
    return output.ok;
}

unsafe bool sh39_library_put_file(text filename, text value) {
    DBuffer data = d_buffer_create(text.byte_length(value) + 1); d_put(data, value); bool okay = sh39_library_write(filename, data); d_buffer_destroy(data); return okay;
}

unsafe bool sh39_library_assets(text output, text spec) {
    text assets = sh39_library_raw(spec, "assets"); if assets == "" { return true; }
    JsonState state = JsonState{cursor = 0, failed = false}; bool okay = true;
    while !state.failed {
        text asset = sh39_library_next(assets, state); if asset == "" { break; }
        text filename = sh39_library_join(output, sh39_library_field(asset, "path"));
        if sh39_library_raw(asset, "directory") == "true" { okay = sh39_library_mkdir(filename) && okay; continue; }
        text length_text = sh39_library_raw(asset, "length"); usize length = 0;
        if length_text != "" { length = native_parse_usize(length_text); }
        if length > 16777217 { return false; }
        if length_text != "" {
            text prefix = sh39_library_field(asset, "prefix"); text prefix_path = "";
            if prefix != "" { prefix_path = sh39_library_join(output, prefix); }
            usize largest_write = 0;
            okay = sh39_stream_padding(filename, length, prefix_path, largest_write) && largest_write <= 1048576 && okay;
        } else {
            text hex = sh39_library_field(asset, "hex"); DBuffer contents = d_buffer_create(text.byte_length(hex) / 2 + 1);
            okay = sh39_library_unhex(hex, contents) && sh39_library_write(filename, contents) && okay; d_buffer_destroy(contents);
        }
    }
    return okay && !state.failed;
}

unsafe usize sh39_library_wall_ms() {
    usize ticks = 0; usize returned = 0; usize[1] arguments = {sh28_platform_word(reinterpret(ptr byte, &ticks))};
    status called = sh39_host_call("GetSystemTimeAsFileTime", reinterpret(ptr byte, &arguments), 1, returned);
    if !called.ok || ticks / 10000 < 11644473600000 { return 0; } return ticks / 10000 - 11644473600000;
}

unsafe bool sh39_library_random(ref DBuffer bytes) {
    if bytes.length != 16386 { return false; } ptr byte seen = memory.alloc(256); if seen == null { return false; } scope memory.free(seen); usize line = 0;
    while line < 2 {
        usize index = 0; while index < 256 { *(seen + index) = cast(byte, 0); index = index + 1; }
        usize distinct = 0; index = 0;
        while index < 8192 {
            usize start = line * 8193 + index; usize high = sh39_library_digit(cast(u8, *(bytes.data + start))); usize low = sh39_library_digit(cast(u8, *(bytes.data + start + 1)));
            if high > 15 || low > 15 { return false; } usize value = high * 16 + low; if *(seen + value) == cast(byte, 0) { *(seen + value) = cast(byte, 1); distinct = distinct + 1; } index = index + 2;
        }
        if distinct <= 240 || *(bytes.data + line * 8193 + 8192) != cast(byte, 10) { return false; } line = line + 1;
    }
    usize comparison = 0; while comparison < 8192 { if *(bytes.data + comparison) != *(bytes.data + 8193 + comparison) { return true; } comparison = comparison + 1; } return false;
}

unsafe bool sh39_library_data_report(ref DBuffer bytes) {
    text value = d_buffer_text(bytes); if !sh39_json_valid(value) || sh39_library_raw(value, "count") != "2" { return false; }
    text files = sh39_library_raw(value, "files"); JsonState state = JsonState{cursor = 0, failed = false};
    text first = sh39_library_decode(sh39_library_next(files, state)); text second = sh39_library_decode(sh39_library_next(files, state)); text extra = sh39_library_next(files, state);
    return !state.failed && extra == "" && ((first == "first.txt" && second == "世界🙂.txt") || (second == "first.txt" && first == "世界🙂.txt"));
}

unsafe bool sh39_library_post(text group, text name, text directory, text output, text mode) {
    bool okay = true;
    if group == "sh38-documents" && name == "save-policy-and-load" {
        okay = sh39_library_attributes(sh39_library_join(directory, "must-not-exist.txt")) == 4294967295 && sh39_library_attributes(sh39_library_join(directory, "locked.txt")) == 4294967295;
        DBuffer expected = d_buffer_create(32); d_put(expected, "new 世界🙂"); DBuffer actual = sh39_library_read(sh39_library_join(directory, "saved 世界🙂.txt"), 128);
        okay = sh39_library_same(expected, actual) && okay; d_buffer_destroy(expected); d_buffer_destroy(actual);
        usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; } scope sh28_platform_library_close(kernel);
        usize find; status found = sh28_platform_symbol(kernel, "FindFirstFileW", out find); if !found.ok { return false; }
        ptr byte wide = sh28_platform_utf16(sh39_library_join(directory, "*.openc-save")); ptr byte data = memory.alloc(592);
        if wide == null || data == null { memory.free(wide); memory.free(data); return false; }
        usize[2] arguments = {sh28_platform_word(wide), sh28_platform_word(data)}; usize handle = sh28_platform_call(find, reinterpret(ptr byte, &arguments), 2);
        if handle != ~cast(usize, 0) { sh39_audit_close(handle); okay = false; } memory.free(wide); memory.free(data);
    }
    if group == "sh38-documents" && name == "sample" {
        DBuffer expected = d_buffer_create(32); d_put(expected, "Hi 世界🙂!"); DBuffer actual = sh39_library_read(sh39_library_join(output, text.concat(text.concat("output-", mode), ".txt")), 128);
        okay = sh39_library_same(expected, actual) && okay; d_buffer_destroy(expected); d_buffer_destroy(actual);
    }
    if group == "sh38-documents" && name == "no-overwrite" {
        DBuffer actual = sh39_library_read(sh39_library_join(output, text.concat(text.concat("conflict-", mode), ".txt")), 128);
        okay = actual.ok && d_buffer_text(actual) == "keep original" && okay; d_buffer_destroy(actual);
    }
    return okay;
}

unsafe bool sh39_library_case(text compiler, text root, text output, text group, text spec, text row, text mode, ref DBuffer programs, ref Sh39LibraryBatches batches, ref DBuffer report) {
    text name = sh39_library_field(row, "name"); text assertion = sh39_library_field(row, "assertion"); text program = sh39_library_field(row, "program");
    text identifier = text.concat(program, text.concat("-", mode)); text directory = sh39_library_join(output, identifier);
    DBuffer key = d_buffer_create(256); d_put(key, "\n"); d_put(key, identifier); d_put(key, "\n");
    bool reused_program = native_contains(d_buffer_text(programs), d_buffer_text(key)); key.length = 0; d_put(key, "\n!"); d_put(key, identifier); d_put_byte(key, 10);
    bool failed_program = native_contains(d_buffer_text(programs), d_buffer_text(key)); d_buffer_destroy(key);
    text retained_name = name; text identity = text.concat(name, text.concat("-", mode));
    if (group == "sh38-binary" && name != "child") || (group == "sh38-documents" && assertion != "external") { retained_name = identity; }
    if group == "sh38-utilities" {
        text operation = sh39_library_field(row, "operation"); DBuffer selected = d_buffer_create(256); d_put(selected, mode); d_put_byte(selected, 58);
        if program == "wide" { if assertion == "abi" { operation = "win64-copy-abi"; } d_put(selected, operation); retained_name = d_buffer_text(selected); }
        else { d_put(selected, operation); d_put_byte(selected, 58); d_put_usize(selected, sh39_json_integer(row, "batch")); retained_name = operation; }
        identity = d_buffer_text(selected);
    }
    d_put(report, "{\"name\":"); sh39_library_json(report, retained_name); d_put(report, ",\"id\":"); sh39_library_json(report, identity); d_put(report, ",\"fixture_name\":"); sh39_library_json(report, name); d_put(report, ",\"mode\":"); sh39_library_json(report, mode);
    d_put(report, ",\"assertion\":"); sh39_library_json(report, assertion); d_put(report, ",\"reused_legacy_report\":false,\"reused_current_gate_program\":"); native_put_bool(report, reused_program);
    if group == "sh38-utilities" && mode == "script" {
        text operation = sh39_library_field(row, "operation");
        if operation == "parse" || operation == "format" || operation == "vectors" {
            bool selected = sh39_library_script_batch(compiler, root, output, spec, row, operation, batches, report);
            d_put(report, ",\"status\":"); sh39_put_status(report, selected); d_put_byte(report, 125); return selected && report.ok;
        }
    }
    bool okay = !failed_program; text blocker = ""; if failed_program { blocker = "program build failed earlier in this fresh gate"; }
    if assertion == "persistent" { bool passed = sh39_library_persistent(compiler, output, directory, report); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}"); return passed && report.ok; }
    if !reused_program && !failed_program {
        okay = sh39_library_mkdir(directory);
        text source_path = sh39_library_join(root, sh39_library_field(row, "source"));
        okay = sh39_library_hash(source_path, sh39_library_field(row, "source_sha256")) && okay;
        DBuffer original = sh39_library_read(source_path, 131072); DBuffer source = d_buffer_create(262144);
        if assertion == "real-compiler" {
            DBuffer image = sh39_library_read(compiler, 20971520); usize sections = 0;
            if image.ok && image.length >= 64 { usize signature = sh39_host_number(image.data, 60, 4); if signature < image.length && image.length - signature >= 24 { sections = sh39_host_number(image.data, signature + 6, 2); } }
            DBuffer digits = d_buffer_create(32); d_put_usize(digits, sections); sh39_library_replace(source, d_buffer_text(original), "@SECTIONS@", d_buffer_text(digits)); d_buffer_destroy(digits); d_buffer_destroy(image); if sections == 0 { okay = false; }
        } else { d_put_raw(source, original.data, original.length); }
        if sh39_library_raw(row, "authored") == "true" && (native_contains(d_buffer_text(original), "unsafe") || native_contains(d_buffer_text(original), "external(")) { okay = false; }
        if mode == "script" {
            if group == "sh38-data" && assertion != "ownership-rejection" && sh39_library_raw(row, "authored") != "true" { d_put(source, "\ni32 test_exit = main(); io.print(\"test-exit=\"); io.print(test_exit); io.println(\"\");\n"); }
            else if assertion == "ownership-rejection" { d_put(source, "\nmain();\n"); }
            else { d_put(source, "\nprocess.exit(main());\n"); }
        }
        if mode == "internal-native" { okay = batches.runtime_project != "" && sh39_library_internal_project_from(batches.runtime_project, directory, source, report) && okay; }
        else { okay = original.ok && source.ok && sh39_library_write(sh39_library_join(directory, "main.p"), source) && sh39_library_project(root, directory, group) && okay; }
        d_buffer_destroy(original); d_buffer_destroy(source);
        if okay && mode != "script" && assertion != "ownership-rejection" { d_put(report, ","); okay = sh39_library_build(compiler, root, directory, mode == "module-coff", report); }
        if okay { d_put(programs, identifier); d_put(programs, "\n"); } else { d_put(programs, "!"); d_put(programs, identifier); d_put_byte(programs, 10); blocker = "fresh directory, fixture binding, project render or guarded build failed"; }
    }
    DBuffer command = d_buffer_create(65536); ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    if mode == "script" || assertion == "ownership-rejection" { sh39_host_quote(command, compiler); if mode == "script" { d_put(command, " script"); sh39_library_arg(command, sh39_library_join(directory, "main.p")); d_put(command, " --"); } else { d_put(command, " check"); sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json"))); } }
    else { sh39_host_quote(command, sh39_library_join(directory, "program.exe")); }
    JsonState arguments_state = JsonState{cursor = 0, failed = false}; text arguments = sh39_library_raw(row, "arguments");
    while !arguments_state.failed { text argument = sh39_library_next(arguments, arguments_state); if argument == "" { break; } sh39_library_arg(command, sh39_library_expand(sh39_library_decode(argument), compiler, output, directory, mode)); }
    if assertion == "external" { okay = sh39_library_external_prepare(row, directory) && okay; }
    if assertion == "internal" { okay = sh39_library_put_file(sh39_library_join(directory, "cleanup-events.txt"), "") && okay; }
    DBuffer expected = sh39_library_read(sh39_library_join(root, sh39_library_field(row, "stdout")), 1048576);
    DBuffer diagnostic = sh39_library_read(sh39_library_join(root, sh39_library_field(row, "stderr")), 1048576);
    okay = expected.ok && diagnostic.ok && sh39_library_hash(sh39_library_join(root, sh39_library_field(row, "stdout")), sh39_library_field(row, "stdout_sha256")) &&
        sh39_library_hash(sh39_library_join(root, sh39_library_field(row, "stderr")), sh39_library_field(row, "stderr_sha256")) && okay;
    if group == "sh38-data" && mode == "script" && assertion != "fault" && assertion != "ownership-rejection" && sh39_library_raw(row, "authored") != "true" {
        DBuffer augmented = d_buffer_create(expected.length + 32); d_put_raw(augmented, expected.data, expected.length); d_put(augmented, "test-exit=0\n"); d_buffer_destroy(expected); expected = augmented;
    }
    if assertion == "abi" {
        bool abi = okay && sh39_library_abi(compiler, root, output, sh39_library_join(directory, "program.exe"), report);
        d_put(report, ",\"status\":"); sh39_put_status(report, abi); d_put(report, "}"); d_buffer_destroy(expected); d_buffer_destroy(diagnostic); return abi && report.ok;
    }
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    usize before = sh39_library_wall_ms(); bool ran = false;
    if okay {
        if assertion == "external" { ran = sh39_library_external(compiler, root, output, directory, row, mode, d_buffer_text(command), captured, report); }
        else { usize timeout = 120000; if group == "sh38-utilities" && program != "wide" { timeout = 180000; } ran = command.ok && !arguments_state.failed && sh39_process_capture(d_buffer_text(command), directory, "", timeout, captured); }
    }
    usize after = sh39_library_wall_ms(); usize private_limit = sh39_json_integer(row, "private_limit"); if private_limit == ~cast(usize, 0) { private_limit = 134217728; }
    if assertion == "ownership-rejection" { private_limit = 268435456; }
    okay = ran && sh39_library_capture_ok(captured, private_limit, 1048576) && okay;
    usize exit_code = sh39_json_integer(row, "exit"); if exit_code == ~cast(usize, 0) { exit_code = 0; }
    if assertion == "fault" { okay = captured.exit_code != 0 && captured.errors.length != 0 && sh39_library_same(captured.output, expected) && okay; }
    else if assertion == "ownership-rejection" { okay = captured.exit_code != 0 && !native_contains(d_buffer_text(captured.output), "unexpected\n") &&
        (native_contains(d_buffer_text(captured.output), "OWN") || native_contains(d_buffer_text(captured.errors), "OWN") || native_contains(d_buffer_text(captured.output), "ownership") || native_contains(d_buffer_text(captured.errors), "ownership")) && okay; }
    else {
        okay = captured.exit_code == cast(i32, exit_code) && (assertion == "error-stderr" || sh39_library_same(captured.errors, diagnostic)) && okay;
        if assertion == "clock" {
            usize end = captured.output.length; if end != 0 && *(captured.output.data + end - 1) == cast(byte, 10) { end = end - 1; }
            if end != 0 && *(captured.output.data + end - 1) == cast(byte, 13) { end = end - 1; }
            text digits = text.from_utf8(captured.output.data, end); usize stamp = native_parse_usize(digits);
            okay = before != 0 && after != 0 && stamp + 2000 >= before && stamp <= after + 2000 && !native_contains(digits, "\n") && !native_contains(digits, "\r") && okay;
        }
        else if assertion == "random" { okay = sh39_library_random(captured.output) && okay; }
        else if assertion == "data-report" { okay = sh39_library_data_report(captured.output) && okay; }
        else if assertion == "error-stderr" { okay = captured.output.length == 0 && captured.errors.length != 0 && okay; }
        else { okay = sh39_library_same(captured.output, expected) && okay; }
    }
    okay = sh39_library_post(group, name, directory, output, mode) && okay;
    if assertion == "external" { okay = sh39_library_external_post(row, directory) && okay; }
    if !okay && blocker == "" { blocker = "retained output, diagnostic, exit, external state, resource or timing assertion failed"; }
    d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command)); d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, captured);
    d_put(report, ",\"blocker\":"); sh39_library_json(report, blocker); d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put(report, "}");
    d_buffer_destroy(expected); d_buffer_destroy(diagnostic); return okay && report.ok;
}

unsafe bool sh39_library_gate(text compiler, text root, text output, text gate_name, text runtime_project, ref DBuffer report) {
    usize required = sh39_library_expected_rows(gate_name); if required == 0 { return false; }
    text kind = sh39_library_slice(gate_name, 5, text.byte_length(gate_name) - 5);
    text inventory_path = sh39_library_join(root, text.concat(text.concat("tests/sh39/library-gates/", kind), "/inventory.json"));
    DBuffer inventory = sh39_library_read(inventory_path, 2097152); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    bool admitted = inventory.ok && sh39_library_hash(inventory_path, sh39_library_inventory_digest(gate_name)) && sh39_json_valid(d_buffer_text(inventory));
    text spec = d_buffer_text(inventory); DBuffer compiler_hash = d_buffer_create(65); ptr byte hash_owner = reinterpret(ptr byte, &compiler_hash); scope d_buffer_destroy_owner(hash_owner);
    DBuffer image = sh39_library_read(compiler, 20971520); usize compiler_bytes = image.length; admitted = image.ok && compiler_bytes != 0 && compiler_bytes < 20971520 && admitted; d_buffer_destroy(image);
    admitted = cli_workflow_sha256(compiler, compiler_hash) && compiler_hash.length == 64 && admitted;
    text authority = sh39_library_join(root, sh39_library_field(spec, "authority"));
    admitted = sh39_library_hash(authority, sh39_library_field(spec, "authority_sha256")) && admitted;
    admitted = sh39_library_mkdir(output) && admitted; bool prepared = admitted && sh39_library_assets(output, spec);
    DBuffer sources_before = d_buffer_create(2097152); ptr byte sources_owner = reinterpret(ptr byte, &sources_before); scope d_buffer_destroy_owner(sources_owner);
    admitted = sh39_library_sources(root, gate_name, runtime_project, sources_before) && admitted;
    d_put(report, "{\"schema\":\"openc.sh39.library_gate.v1\",\"gate\":"); sh39_library_json(report, gate_name);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"execution\":\"both\",\"libraries\":\"embedded\",\"python_invoked\":false,\"reused_legacy_report\":false,\"compiler_sha256\":"); sh39_library_json(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, compiler_bytes);
    d_put(report, ",\"runtime_project\":"); sh39_library_json(report, runtime_project);
    d_put(report, ",\"compiler_size_goal_bytes\":12582912,\"compiler_size_goal_met\":"); native_put_bool(report, compiler_bytes != 0 && compiler_bytes <= 12582912);
    d_put(report, ",\"compiler_redesign_warning_bytes\":20971520,\"compiler_redesign_warning\":"); native_put_bool(report, compiler_bytes >= 20971520);
    d_put(report, ",\"frozen_source_bindings\":"); sh39_library_bindings_json(report, sources_before);
    d_put(report, ",\"required_observations\":"); d_put_usize(report, required); d_put(report, ",\"cases\":[");
    DBuffer programs = d_buffer_create(32768); d_put(programs, "\n"); text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false};
    usize batch_capacity = 1; if gate_name == "sh38-utilities" { batch_capacity = 1048576; }
    Sh39LibraryBatches batches = sh39_library_batches(batch_capacity); ptr byte batches_owner = reinterpret(ptr byte, &batches); scope sh39_library_batches_destroy(batches_owner);
    batches.runtime_project = runtime_project;
    usize count = 0; usize passed = 0;
    if admitted && prepared {
        while !state.failed {
            text row = sh39_library_next(rows, state); if row == "" { break; }
            text modes = sh39_library_raw(row, "modes"); if modes == "" { modes = "[\"native\",\"script\"]"; }
            JsonState mode_state = JsonState{cursor = 0, failed = false};
            while !mode_state.failed {
                text raw_mode = sh39_library_next(modes, mode_state); if raw_mode == "" { break; } text mode = sh39_library_decode(raw_mode);
                if count != 0 { d_put(report, ","); }
                bool okay = sh39_library_case(compiler, root, output, gate_name, spec, row, mode, programs, batches, report); if okay { passed = passed + 1; }
                count = count + 1; if count > required { state.failed = true; break; }
            }
            if mode_state.failed { state.failed = true; }
        }
    }
    d_buffer_destroy(programs); DBuffer sources_after = d_buffer_create(2097152); bool immutable = sh39_library_sources(root, gate_name, runtime_project, sources_after) && sh39_library_same(sources_before, sources_after) &&
        sh39_library_hash(compiler, d_buffer_text(compiler_hash)) && sh39_library_hash(inventory_path, sh39_library_inventory_digest(gate_name)); d_buffer_destroy(sources_after);
    bool complete = admitted && prepared && !state.failed && count == required && passed == required && immutable;
    d_put(report, "],\"partial\":"); native_put_bool(report, !complete);
    d_put(report, ",\"observations\":"); d_put_usize(report, count); d_put(report, ",\"passed\":"); d_put_usize(report, passed);
    d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"coverage\":"); if complete { d_put(report, sh39_library_coverage(gate_name)); } else { d_put(report, "[]"); }
    if gate_name == "sh38-data" { d_put(report, ",\"allocator_probe_required\":true,\"cache_probe_required\":true,\"cache_hard_limit_bytes\":16777216"); }
    if gate_name == "sh38-binary" { d_put(report, ",\"hostile_fixtures\":30"); }
    if gate_name == "sh38-utilities" { d_put(report, ",\"parse_vectors\":326,\"format_vectors\":231,\"byte_vectors\":20"); }
    d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = report.ok && sh39_library_write(sh39_library_join(output, "report.json"), report); return complete && written;
}
