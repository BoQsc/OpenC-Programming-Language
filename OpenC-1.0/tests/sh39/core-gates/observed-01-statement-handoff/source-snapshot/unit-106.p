import system.file;
import system.memory;
import system.text;

text sh39_lsp_case_name(usize index) {
    if index == 0 { return "help_discovers_lsp"; }
    if index == 1 { return "initialize_capabilities"; }
    if index == 2 { return "server_identity"; }
    if index == 3 { return "did_open_diagnostics"; }
    if index == 4 { return "stable_diagnostic_contract"; }
    if index == 5 { return "invalid_document_not_formatted"; }
    if index == 6 { return "did_change_clears_diagnostics"; }
    if index == 7 { return "sh10_formatter_edit"; }
    if index == 8 { return "did_close_clears_diagnostics"; }
    if index == 9 { return "closed_document_error"; }
    if index == 10 { return "unknown_method_error"; }
    if index == 11 { return "shutdown_response"; }
    if index == 12 { return "request_after_shutdown_error"; }
    if index == 13 { return "shutdown_exit"; }
    if index == 14 { return "request_before_initialize_error"; }
    if index == 15 { return "exit_without_shutdown"; }
    if index == 16 { return "duplicate_initialize_error"; }
    if index == 17 { return "deterministic_transcript"; }
    if index == 18 { return "content_length_utf8_framing"; }
    return "";
}

unsafe bool sh39_lsp_stream(ref Sh39Capture capture, usize frames) {
    text stream = d_buffer_text(capture.output); CliLspDecode first = cli_lsp_audit_decode(stream, 0);
    if !first.valid || first.frames != frames || !sh28_utf8_valid(stream) { return false; }
    usize index = 0;
    while index < frames {
        CliLspDecode decoded = cli_lsp_audit_decode(stream, index);
        if !decoded.valid || !sh39_json_valid(decoded.body) || sh39_json_field(decoded.body, "jsonrpc") != "\"2.0\"" { return false; }
        index = index + 1;
    }
    return true;
}

unsafe text sh39_lsp_body(ref Sh39Capture capture, usize frame) {
    CliLspDecode decoded = cli_lsp_audit_decode(d_buffer_text(capture.output), frame);
    if !decoded.valid { return ""; } return decoded.body;
}

unsafe usize sh39_lsp_object_members(text source) {
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    if !project_json_take(source, state, 123) { return ~cast(usize, 0); }
    project_json_skip_space(source, state);
    while byte_at_or_zero(source, state.cursor) != 125 && !state.failed {
        project_json_string(source, state); if !project_json_take(source, state, 58) || !sh39_json_value(source, state, 1) { return ~cast(usize, 0); }
        count = count + 1; project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 125 { break; }
        if !project_json_take(source, state, 44) { return ~cast(usize, 0); }
    }
    if !project_json_take(source, state, 125) { return ~cast(usize, 0); }
    project_json_skip_space(source, state); if state.failed || state.cursor != text.byte_length(source) { return ~cast(usize, 0); } return count;
}

unsafe bool sh39_lsp_diagnostics(text rows) {
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed {
        text row = sh39_scripting_next(rows, state); if row == "" { break; }
        if sh39_json_field(row, "source") != "\"openc\"" || !starts_with_ascii(sh39_json_field(row, "code"), 0, "\"OPENC-") ||
            sh39_json_integer(row, "severity") != 1 || sh39_json_field(row, "range") == "" || sh39_json_field(row, "data") == "" { return false; }
        count = count + 1;
    }
    return !state.failed && count != 0;
}

unsafe bool sh39_lsp_primary_pass(usize index, ref Sh39Capture capture, text fixture) {
    if !sh39_lsp_stream(capture, 10) { return false; }
    usize frame = 0;
    if index == 2 || index == 3 { frame = 1; } if index == 4 { frame = 2; } if index == 5 { frame = 3; }
    if index == 6 { frame = 4; } if index == 7 { frame = 5; } if index == 8 { frame = 6; }
    if index == 9 { frame = 7; } if index == 10 { frame = 8; } if index == 11 { frame = 9; }
    text response = sh39_lsp_body(capture, frame); text result = sh39_json_field(response, "result"); text params = sh39_json_field(response, "params");
    if index == 0 {
        text capabilities = sh39_json_field(result, "capabilities");
        return sh39_json_integer(response, "id") == 1 && sh39_json_field(capabilities, "positionEncoding") == "\"utf-8\"" &&
            sh39_json_field(capabilities, "documentFormattingProvider") == "true" && sh39_json_integer(sh39_json_field(capabilities, "textDocumentSync"), "change") == 2;
    }
    if index == 1 { return sh39_json_field(sh39_json_field(result, "serverInfo"), "name") == "\"openc-lsp\""; }
    if index == 2 { return sh39_json_field(response, "method") == "\"textDocument/publishDiagnostics\"" &&
        sh39_json_field(params, "uri") == sh39_json_field(fixture, "uri") && sh39_json_integer(params, "version") == 1 &&
        !sh39_project_empty_array(sh39_json_field(params, "diagnostics")); }
    if index == 3 { return sh39_lsp_diagnostics(sh39_json_field(params, "diagnostics")); }
    if index == 4 { return sh39_json_integer(response, "id") == 2 && sh39_project_empty_array(result); }
    if index == 5 { return sh39_json_field(response, "method") == "\"textDocument/publishDiagnostics\"" &&
        sh39_json_integer(params, "version") == 2 && sh39_project_empty_array(sh39_json_field(params, "diagnostics")); }
    if index == 6 {
        JsonState state = JsonState{cursor = 0, failed = false}; text first = sh39_scripting_next(result, state);
        return sh39_json_integer(response, "id") == 3 && sh39_json_field(first, "newText") == sh39_json_field(fixture, "formatted_source") &&
            sh39_scripting_next(result, state) == "" && !state.failed;
    }
    if index == 7 { return sh39_json_field(response, "method") == "\"textDocument/publishDiagnostics\"" && sh39_project_empty_array(sh39_json_field(params, "diagnostics")); }
    if index == 8 { return sh39_json_integer(response, "id") == 4 && sh39_json_field(sh39_json_field(response, "error"), "code") == "-32602"; }
    if index == 9 { return sh39_json_integer(response, "id") == 5 && sh39_json_field(sh39_json_field(response, "error"), "code") == "-32601"; }
    if index == 10 { return sh39_json_integer(response, "id") == 6 && result == "null" && sh39_lsp_object_members(response) == 3; }
    if index == 11 { return sh39_json_integer(response, "id") == 7 && sh39_json_field(sh39_json_field(response, "error"), "code") == "-32600"; }
    if index == 12 { return capture.exit_code == 0 && capture.errors.length == 0; }
    return false;
}

unsafe bool sh39_lsp_capture(ref Sh39RetainedRun run, ref DBuffer input, ref DBuffer command, ref Sh39Capture capture) {
    sh39_scripting_command(command, run.compiler, "lsp --stdio");
    return run.admitted && input.ok && sh39_retained_observe(command, run.root, d_buffer_text(input), 120000, capture);
}

unsafe bool sh39_lsp_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39RetainedRun run = sh39_retained_begin(compiler, root, output, "lsp", "scripts/verify_sh11_lsp.py",
        "0ce4ec46cf358b097b4f9c63f11c1c11e50145cd1e654873e6fa12c0cb65beb2", 19, report);
    ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_retained_destroy_owner(run_owner);
    text fixture_path = sh39_workflow_join(root, "tests/tooling/sh11/session.json");
    DBuffer fixture = sh39_library_read(fixture_path, 65536); ptr byte fixture_owner = reinterpret(ptr byte, &fixture); scope d_buffer_destroy_owner(fixture_owner);
    run.admitted = run.admitted && fixture.ok && sh39_json_valid(d_buffer_text(fixture)) &&
        sh39_json_field(d_buffer_text(fixture), "schema") == "\"openc.lsp_session.v1\"" &&
        sh39_hash_matches(fixture_path, "0f07f6bae1e86b88e6e2560359c6b5d782e7d5c05e26b56a8e91cccc21f7c7ec"); sh28_platform_release_text(fixture_path);
    DBuffer primary_input = cli_lsp_audit_primary_transcript(); DBuffer before_input = cli_lsp_audit_preinitialize_transcript(); DBuffer duplicate_input = cli_lsp_audit_duplicate_transcript();
    DBuffer primary_command = d_buffer_create(32768); DBuffer before_command = d_buffer_create(32768); DBuffer duplicate_command = d_buffer_create(32768); DBuffer repeat_command = d_buffer_create(32768);
    Sh39Capture primary = sh39_capture_create(4194304); Sh39Capture before = sh39_capture_create(4194304);
    Sh39Capture duplicate = sh39_capture_create(4194304); Sh39Capture repeat = sh39_capture_create(4194304);
    bool primary_complete = sh39_lsp_capture(run, primary_input, primary_command, primary);
    bool before_complete = sh39_lsp_capture(run, before_input, before_command, before);
    bool duplicate_complete = sh39_lsp_capture(run, duplicate_input, duplicate_command, duplicate);
    bool repeat_complete = sh39_lsp_capture(run, primary_input, repeat_command, repeat);
    DBuffer help_command = d_buffer_create(32768); sh39_scripting_command(help_command, compiler, "help"); Sh39Capture help = sh39_capture_create(4194304);
    bool help_complete = false; if run.admitted { help_complete = sh39_retained_observe(help_command, root, "", 30000, help); }
    usize index = 0;
    while index < 19 {
        text name = sh39_lsp_case_name(index);
        if index == 0 { sh39_retained_row(run, name, help_command, help, help_complete, help_complete && help.exit_code == 0 && native_contains(d_buffer_text(help.output), "openc lsp --stdio"), report); }
        else if index <= 13 { sh39_retained_row(run, name, primary_command, primary, primary_complete, primary_complete && sh39_lsp_primary_pass(index - 1, primary, d_buffer_text(fixture)), report); }
        else if index == 14 || index == 15 {
            text response = sh39_lsp_body(before, 0); bool passed = before_complete && sh39_lsp_stream(before, 1);
            if index == 14 { passed = passed && sh39_json_field(sh39_json_field(response, "error"), "code") == "-32002"; }
            else { passed = passed && before.exit_code == 1 && before.errors.length == 0; }
            sh39_retained_row(run, name, before_command, before, before_complete, passed, report);
        } else if index == 16 {
            text response = sh39_lsp_body(duplicate, 1);
            bool passed = duplicate_complete && sh39_lsp_stream(duplicate, 3) && sh39_json_integer(response, "id") == 2 &&
                sh39_json_field(sh39_json_field(response, "error"), "code") == "-32600" && duplicate.exit_code == 0 && duplicate.errors.length == 0;
            sh39_retained_row(run, name, duplicate_command, duplicate, duplicate_complete, passed, report);
        } else if index == 17 {
            bool passed = primary_complete && repeat_complete && primary.exit_code == repeat.exit_code && d_buffer_text(primary.output) == d_buffer_text(repeat.output) &&
                d_buffer_text(primary.errors) == d_buffer_text(repeat.errors) && sh39_lsp_stream(repeat, 10);
            DBuffer additional = d_buffer_create(12582912); d_put(additional, "[{\"command\":"); cli_json_text(additional, d_buffer_text(repeat_command));
            d_put(additional, ",\"measurement\":"); sh39_capture_report(additional, repeat); d_put(additional, "}]");
            sh39_retained_row_extra(run, name, primary_command, primary, primary_complete && repeat_complete, passed, d_buffer_text(additional), report); d_buffer_destroy(additional);
        } else { sh39_retained_row(run, name, primary_command, primary, primary_complete, primary_complete && sh39_lsp_stream(primary, 10), report); }
        index = index + 1;
    }
    sh39_capture_destroy_owner(reinterpret(ptr byte, &help)); sh39_capture_destroy_owner(reinterpret(ptr byte, &repeat));
    sh39_capture_destroy_owner(reinterpret(ptr byte, &duplicate)); sh39_capture_destroy_owner(reinterpret(ptr byte, &before)); sh39_capture_destroy_owner(reinterpret(ptr byte, &primary));
    d_buffer_destroy(primary_input); d_buffer_destroy(before_input); d_buffer_destroy(duplicate_input);
    d_buffer_destroy(primary_command); d_buffer_destroy(before_command); d_buffer_destroy(duplicate_command); d_buffer_destroy(repeat_command); d_buffer_destroy(help_command);
    return sh39_lsp_case_name(index) == "" && sh39_retained_finish(run, index, report);
}
