import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_scripting_mkdir(ref Sh28Host host, text directory) {
    sh28_host_bind(host, 219, "kernel32.dll", "CreateDirectoryW");
    sh28_host_bind(host, 212, "kernel32.dll", "GetLastError");
    Sh28Bytes wide = sh28_wide(directory);
    bool created = wide.ok && sh28_os(host, 219, sh28_address(wide.data), 0, 0, 0, 0, 0) != 0;
    usize error = sh28_os(host, 212, 0, 0, 0, 0, 0, 0);
    sh28_free(wide);
    if !created {
        DBuffer message = d_buffer_create(text.byte_length(directory) + 128);
        d_put(message, "SH-39 fixture fresh directory failed: "); d_put(message, directory); d_put(message, " Windows error=");
        d_put_usize(message, error); d_put(message, "\n"); io.error(d_buffer_text(message)); d_buffer_destroy(message);
    }
    return created;
}

unsafe void sh39_scripting_windows_path(ref DBuffer output, text value) {
    text absolute = sh39_workflow_absolute(value);
    usize index = 0;
    while index < text.byte_length(absolute) {
        u8 token = byte_at_or_zero(absolute, index);
        if token == 47 { token = 92; }
        d_put_byte(output, token); index = index + 1;
    }
    if absolute != "" { sh28_platform_release_text(absolute); }
}

unsafe text sh39_scripting_next(text array, ref JsonState state) {
    project_json_skip_space(array, state);
    if state.cursor == 0 {
        if !project_json_take(array, state, 91) { return ""; }
        project_json_skip_space(array, state);
    } else if byte_at_or_zero(array, state.cursor) == 44 {
        state.cursor = state.cursor + 1;
        project_json_skip_space(array, state);
    }
    if byte_at_or_zero(array, state.cursor) == 93 { return ""; }
    usize start = state.cursor;
    if !sh39_json_value(array, state, 1) { state.failed = true; return ""; }
    text result = project_slice(array, start, state.cursor - start);
    project_json_skip_space(array, state);
    u8 next = byte_at_or_zero(array, state.cursor);
    if next != 44 && next != 93 { state.failed = true; return ""; }
    return result;
}

unsafe bool sh39_scripting_exists(ref Sh28Host host, text filename) {
    sh28_host_bind(host, 207, "kernel32.dll", "GetFileAttributesW");
    Sh28Bytes wide = sh28_wide(filename);
    usize attributes = sh28_os(host, 207, sh28_address(wide.data), 0, 0, 0, 0, 0) & 4294967295;
    sh28_free(wide);
    return attributes != 4294967295;
}

unsafe void sh39_scripting_argument(ref DBuffer command, text value) {
    Sh28Bytes quoted = sh28_bytes(text.byte_length(value) * 2 + 8);
    sh28_quote(quoted, value);
    d_put(command, " "); d_put(command, sh28_view(quoted));
    command.ok = command.ok && quoted.ok;
    sh28_free(quoted);
}

unsafe void sh39_scripting_command(ref DBuffer command, text executable, text verb) {
    Sh28Bytes quoted = sh28_bytes(text.byte_length(executable) * 2 + 8);
    sh28_quote(quoted, executable); d_put(command, sh28_view(quoted)); sh28_free(quoted);
    if verb != "" { d_put(command, " "); d_put(command, verb); }
}

unsafe bool sh39_scripting_files(text value, text directory, bool create, bool absent, ref Sh28Host host) {
    if value == "" { return true; }
    JsonState state = JsonState{cursor = 0, failed = false};
    if absent {
        while !state.failed {
            text raw = sh39_scripting_next(value, state);
            if raw == "" { break; }
            DBuffer name = d_buffer_create(text.byte_length(raw) + 1);
            bool okay = sh39_json_string(raw, name) && sh39_relative_safe(d_buffer_text(name)) &&
                !sh39_scripting_exists(host, sh39_workflow_join(directory, d_buffer_text(name)));
            d_buffer_destroy(name);
            if !okay { return false; }
        }
        return !state.failed;
    }
    if !project_json_take(value, state, 123) { return false; }
    project_json_skip_space(value, state);
    while byte_at_or_zero(value, state.cursor) != 125 && !state.failed {
        TextSpan key = project_json_string(value, state);
        text raw_name = project_slice(value, key.start - 1, key.length + 2);
        DBuffer name = d_buffer_create(key.length + 1);
        if !sh39_json_string(raw_name, name) || !sh39_relative_safe(d_buffer_text(name)) { d_buffer_destroy(name); return false; }
        if !project_json_take(value, state, 58) { d_buffer_destroy(name); return false; }
        project_json_skip_space(value, state);
        usize start = state.cursor;
        if !sh39_json_value(value, state, 1) { d_buffer_destroy(name); return false; }
        DBuffer contents = d_buffer_create(state.cursor - start + 1);
        bool okay = sh39_json_string(project_slice(value, start, state.cursor - start), contents);
        text filename = sh39_workflow_join(directory, d_buffer_text(name));
        if create {
            cli_release_ensure_directory(path.directory(filename));
            status written = file.write_bytes(filename, contents.data, contents.length);
            okay = okay && written.ok;
        } else {
            DBuffer actual = sh39_scripting_read_raw(filename);
            okay = okay && actual.ok && d_buffer_text(actual) == d_buffer_text(contents);
            d_buffer_destroy(actual);
        }
        d_buffer_destroy(contents); d_buffer_destroy(name);
        if !okay { return false; }
        project_json_skip_space(value, state);
        if byte_at_or_zero(value, state.cursor) == 125 { break; }
        if !project_json_take(value, state, 44) { return false; }
    }
    return !state.failed && project_json_take(value, state, 125);
}

unsafe bool sh39_scripting_input(text fixture, ref DBuffer input) {
    text raw = sh39_json_field(fixture, "stdin");
    text hexadecimal = sh39_json_field(fixture, "stdin_hex");
    text repeated = sh39_json_field(fixture, "stdin_repeat");
    usize encodings = 0;
    if raw != "" { encodings = encodings + 1; }
    if hexadecimal != "" { encodings = encodings + 1; }
    if repeated != "" { encodings = encodings + 1; }
    if encodings > 1 { return false; }
    if raw != "" { return sh39_json_string(raw, input); }
    if hexadecimal != "" {
        DBuffer digits = d_buffer_create(text.byte_length(hexadecimal) + 1);
        bool okay = sh39_json_string(hexadecimal, digits) && digits.length % 2 == 0;
        usize index = 0;
        while okay && index < digits.length {
            usize high = lsp_hex_value(byte_at_or_zero(d_buffer_text(digits), index));
            usize low = lsp_hex_value(byte_at_or_zero(d_buffer_text(digits), index + 1));
            if high > 15 || low > 15 { okay = false; }
            else { d_put_byte(input, cast(u8, high * 16 + low)); }
            index = index + 2;
        }
        d_buffer_destroy(digits); return okay && input.ok;
    }
    if repeated != "" {
        usize count = sh39_json_integer(fixture, "stdin_repeat");
        if count > 1048576 { return false; }
        usize index = 0; while index < count { d_put(input, "x"); index = index + 1; }
        d_put(input, "\n");
    }
    return input.ok;
}

unsafe bool sh39_scripting_source(text fixture, ref DBuffer source, ref DBuffer expected) {
    text parts = sh39_json_field(fixture, "parts");
    if parts == "" {
        if !sh39_json_string(sh39_json_field(fixture, "source"), source) || source.length == 0 { return false; }
    } else {
        usize count = sh39_json_integer(fixture, "parts");
        if count < 1 || count > 1024 { return false; }
        d_put(source, "println(text(");
        usize index = 0;
        while index < count { if index != 0 { d_put(source, ", "); } d_put(source, "\"x\""); index = index + 1; }
        d_put(source, "));");
    }
    if !sh39_json_string(sh39_json_field(fixture, "stdout"), expected) { return false; }
    if sh39_json_field(fixture, "stdout_repeat") != "" {
        expected.length = 0;
        usize count = sh39_json_integer(fixture, "stdout_repeat");
        if count > 1048576 { return false; }
        usize index = 0; while index < count { d_put(expected, "x"); index = index + 1; }
        d_put(expected, "\n");
    }
    return source.ok && expected.ok;
}

unsafe void sh39_scripting_lf(text source, ref DBuffer output) {
    usize index = 0;
    while index < text.byte_length(source) {
        u8 value = byte_at_or_zero(source, index);
        if value != 13 || byte_at_or_zero(source, index + 1) != 10 { d_put_byte(output, value); }
        index = index + 1;
    }
}

unsafe bool sh39_scripting_sdk_source(text root, ref DBuffer body) {
    text sdk;
    status loaded = file.read_text(sh39_workflow_join(root, "standard_library/system.script/source/script.p"), out sdk);
    if !loaded.ok { return false; }
    body.length = 0;
    sh39_scripting_lf(sdk, body);
    sh28_platform_release_text(sdk);
    return body.ok;
}

unsafe bool sh39_scripting_project(text fixture, text root, text directory, text source_path, ref DBuffer project_path) {
    text overrides = sh39_json_field(fixture, "module_overrides");
    bool legacy = sh39_json_field(fixture, "legacy_builtin_providers") == "true";
    if overrides == "" && !legacy && sh39_json_field(fixture, "minimal_project") != "true" { return true; }
    DBuffer project = d_buffer_create(1048576);
    d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[");
    cli_json_text(project, "task.p"); d_put(project, "]");
    if legacy { d_put(project, ",\"system.file\":[],\"system.io\":[],\"system.memory\":[],\"system.path\":[],\"system.process\":[],\"system.text\":[]"); }
    bool okay = true;
    if overrides != "" {
        JsonState state = JsonState{cursor = 0, failed = false};
        if !project_json_take(overrides, state, 123) { okay = false; }
        project_json_skip_space(overrides, state);
        while okay && byte_at_or_zero(overrides, state.cursor) != 125 {
            TextSpan key = project_json_string(overrides, state);
            text name = project_slice(overrides, key.start, key.length);
            if name != "system.script" && name != "system.http" { okay = false; break; }
            if !project_json_take(overrides, state, 58) { okay = false; break; }
            project_json_skip_space(overrides, state);
            usize start = state.cursor;
            if !sh39_json_value(overrides, state, 1) { okay = false; break; }
            DBuffer body = d_buffer_create(1048576);
            okay = sh39_json_string(project_slice(overrides, start, state.cursor - start), body);
            if d_buffer_text(body) == "@sdk-copy" {
                if !sh39_scripting_sdk_source(root, body) { d_buffer_destroy(body); okay = false; break; }
                text suffix = sh39_json_field(fixture, "sdk_copy_suffix");
                if suffix != "" {
                    DBuffer decoded = d_buffer_create(text.byte_length(suffix) + 1);
                    okay = okay && sh39_json_string(suffix, decoded); d_put(body, d_buffer_text(decoded)); d_buffer_destroy(decoded);
                }
            }
            text filename = sh39_workflow_join(directory, "override-script.p");
            if name == "system.http" { filename = sh39_workflow_join(directory, "override-http.p"); }
            status written = file.write_bytes(filename, body.data, body.length);
            okay = okay && body.ok && written.ok;
            d_buffer_destroy(body);
            d_put(project, ","); cli_json_text(project, name); d_put(project, ":[");
            if name == "system.http" { cli_json_text(project, "override-http.p"); }
            else { cli_json_text(project, "override-script.p"); }
            d_put(project, "]");
            project_json_skip_space(overrides, state);
            if byte_at_or_zero(overrides, state.cursor) == 125 { break; }
            if !project_json_take(overrides, state, 44) { okay = false; }
        }
        okay = okay && !state.failed && project_json_take(overrides, state, 125);
    }
    d_put(project, "}}");
    d_put(project_path, sh39_workflow_join(directory, "openc.project.json"));
    okay = okay && project.ok && project_path.ok && sh39_write_new(d_buffer_text(project_path), d_buffer_text(project));
    d_buffer_destroy(project);
    return okay;
}
