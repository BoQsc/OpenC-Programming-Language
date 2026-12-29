import system.file;
import system.memory;
import system.text;

text sh39_slsp_case_name(usize index) {
    text[23] names = {"semantic_capabilities", "completion_capability", "safe_rename_capability", "multi_document_synchronization", "document_symbols", "typed_symbol_details", "function_symbols", "typed_hover", "cross_document_definition", "project_references", "reference_order", "deterministic_completion", "project_root_boundary", "prepare_rename", "project_safe_rename", "rename_edit_order", "unsafe_rename_rejected", "rename_collision_rejected", "synchronized_close_removes_symbols", "semantic_session_shutdown", "open_order_independent_transcript", "semantic_transcript_schema", "standalone_native_provenance"};
    if index < 23 { return names[index]; } return "";
}

unsafe bool sh39_slsp_position(text position, usize line, usize character) {
    return sh39_json_integer(position, "line") == line && sh39_json_integer(position, "character") == character;
}

unsafe bool sh39_slsp_assert(usize index, ref Sh39Capture capture, text fixture) {
    if !sh39_lsp_stream(capture, 17) { return false; }
    text capabilities = sh39_json_field(sh39_json_field(sh39_lsp_body(capture, 0), "result"), "capabilities");
    if index == 0 { return sh39_json_field(capabilities, "documentSymbolProvider") == "true" && sh39_json_field(capabilities, "hoverProvider") == "true" && sh39_json_field(capabilities, "definitionProvider") == "true" && sh39_json_field(capabilities, "referencesProvider") == "true"; }
    if index == 1 { return sh39_json_field(sh39_json_field(capabilities, "completionProvider"), "resolveProvider") == "false"; }
    if index == 2 { return sh39_json_field(sh39_json_field(capabilities, "renameProvider"), "prepareProvider") == "true"; }
    if index == 3 {
        usize frame = 1; while frame <= 3 { text response = sh39_lsp_body(capture, frame); if sh39_json_field(response, "method") != "\"textDocument/publishDiagnostics\"" || !sh39_project_empty_array(sh39_json_field(sh39_json_field(response, "params"), "diagnostics")) { return false; } frame = frame + 1; } return true;
    }
    text symbols = sh39_json_field(sh39_lsp_body(capture, 4), "result"); text point = sh39_slsp_item(symbols, 0); text origin = sh39_slsp_item(symbols, 1);
    if index == 4 { return sh39_slsp_count(symbols) == 2 && sh39_json_field(point, "name") == "\"Point\"" && sh39_json_field(origin, "name") == "\"origin\""; }
    if index == 5 { return sh39_json_integer(point, "kind") == 23 && sh39_json_field(point, "detail") == "\"struct Point\"" && sh39_json_integer(origin, "kind") == 14 && sh39_json_field(origin, "detail") == "\"const origin: i32\""; }
    if index == 6 {
        text functions = sh39_json_field(sh39_lsp_body(capture, 5), "result"); text area = sh39_slsp_item(functions, 0); text main = sh39_slsp_item(functions, 1);
        return sh39_slsp_count(functions) == 2 && sh39_json_field(area, "name") == "\"area\"" && sh39_json_field(area, "detail") == "\"function area: i32\"" && sh39_json_integer(area, "kind") == 12 &&
            sh39_json_field(main, "name") == "\"main\"" && sh39_json_field(main, "detail") == "\"function main: i32\"" && sh39_json_integer(main, "kind") == 12;
    }
    if index == 7 { return sh39_json_field(sh39_json_field(sh39_json_field(sh39_lsp_body(capture, 6), "result"), "contents"), "value") == "\"```openc\\nfunction area: i32\\n```\""; }
    text documents = sh39_json_field(fixture, "documents"); text main_uri = sh39_json_field(sh39_json_field(documents, "main"), "uri"); text types_uri = sh39_json_field(sh39_json_field(documents, "types"), "uri");
    if index == 8 {
        text definitions = sh39_json_field(sh39_lsp_body(capture, 7), "result"); text definition = sh39_slsp_item(definitions, 0);
        return sh39_slsp_count(definitions) == 1 && sh39_json_field(definition, "uri") == types_uri && sh39_slsp_position(sh39_json_field(sh39_json_field(definition, "range"), "start"), 0, 7);
    }
    if index == 9 || index == 10 {
        text references = sh39_json_field(sh39_lsp_body(capture, 8), "result"); text first = sh39_json_field(sh39_slsp_item(references, 0), "uri"); text second = sh39_json_field(sh39_slsp_item(references, 1), "uri"); text third = sh39_json_field(sh39_slsp_item(references, 2), "uri");
        return sh39_slsp_count(references) == 3 && first == main_uri && second == main_uri && third == types_uri;
    }
    if index == 11 || index == 12 {
        text completion = sh39_json_field(sh39_lsp_body(capture, 9), "result"); text items = sh39_json_field(completion, "items");
        if index == 12 { usize item = 0; usize count = sh39_slsp_count(items); if count == ~cast(usize, 0) { return false; } while item < count { if sh39_json_field(sh39_slsp_item(items, item), "label") == "\"Foreign\"" { return false; } item = item + 1; } return true; }
        return sh39_json_field(completion, "isIncomplete") == "false" && sh39_slsp_count(items) == 4 &&
            sh39_json_field(sh39_slsp_item(items, 0), "label") == "\"Point\"" && sh39_json_field(sh39_slsp_item(items, 1), "label") == "\"area\"" &&
            sh39_json_field(sh39_slsp_item(items, 2), "label") == "\"main\"" && sh39_json_field(sh39_slsp_item(items, 3), "label") == "\"origin\"";
    }
    if index == 13 { text prepared = sh39_json_field(sh39_lsp_body(capture, 10), "result"); return sh39_json_field(prepared, "placeholder") == "\"Point\"" && sh39_slsp_position(sh39_json_field(sh39_json_field(prepared, "range"), "start"), 0, 9); }
    if index == 14 || index == 15 {
        text changes = sh39_json_field(sh39_json_field(sh39_lsp_body(capture, 11), "result"), "changes");
        text main_name = sh39_decoded_field(sh39_json_field(documents, "main"), "uri"); text types_name = sh39_decoded_field(sh39_json_field(documents, "types"), "uri");
        text main_edits = sh39_json_field(changes, main_name); text types_edits = sh39_json_field(changes, types_name);
        bool valid = sh39_lsp_object_members(changes) == 2 && sh39_slsp_count(main_edits) == 2 && sh39_slsp_count(types_edits) == 1;
        if index == 14 {
            valid = valid && sh39_json_field(sh39_slsp_item(main_edits, 0), "newText") == "\"Vertex\"" && sh39_json_field(sh39_slsp_item(main_edits, 1), "newText") == "\"Vertex\"" && sh39_json_field(sh39_slsp_item(types_edits, 0), "newText") == "\"Vertex\"";
            JsonState state = JsonState{cursor = 0, failed = false}; bool ordered = project_json_take(changes, state, 123); TextSpan first_key = project_json_string(changes, state);
            ordered = ordered && project_slice(changes, first_key.start, first_key.length) == main_name && project_json_take(changes, state, 58) && sh39_json_value(changes, state, 1) && project_json_take(changes, state, 44);
            TextSpan second_key = project_json_string(changes, state); valid = valid && ordered && project_slice(changes, second_key.start, second_key.length) == types_name;
        } else { valid = valid && sh39_slsp_position(sh39_json_field(sh39_json_field(sh39_slsp_item(main_edits, 0), "range"), "start"), 0, 9) && sh39_slsp_position(sh39_json_field(sh39_json_field(sh39_slsp_item(main_edits, 1), "range"), "start"), 5, 4); }
        sh28_platform_release_text(main_name); sh28_platform_release_text(types_name); return valid;
    }
    if index == 16 || index == 17 { usize frame = 12; if index == 17 { frame = 13; } return sh39_json_field(sh39_json_field(sh39_lsp_body(capture, frame), "error"), "code") == "-32602"; }
    if index == 18 { return sh39_project_empty_array(sh39_json_field(sh39_json_field(sh39_lsp_body(capture, 14), "params"), "diagnostics")) && sh39_project_empty_array(sh39_json_field(sh39_lsp_body(capture, 15), "result")); }
    if index == 19 { return sh39_json_field(sh39_lsp_body(capture, 16), "result") == "null" && capture.exit_code == 0 && capture.errors.length == 0; }
    return false;
}

unsafe bool sh39_semantic_lsp_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39RetainedRun run = sh39_retained_begin(compiler, root, output, "semantic-lsp", "scripts/verify_sh12_semantic_lsp.py", "e0c39e702c7275e277fed5f56666bfe463b0595f661be5eba68cee9a83650eb9", 23, report);
    ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_retained_destroy_owner(run_owner);
    text fixture_path = sh39_workflow_join(root, "tests/tooling/sh12/session.json");
    DBuffer fixture = sh39_library_read(fixture_path, 65536); ptr byte fixture_owner = reinterpret(ptr byte, &fixture); scope d_buffer_destroy_owner(fixture_owner);
    run.admitted = run.admitted && fixture.ok && sh39_json_valid(d_buffer_text(fixture)) && sh39_hash_matches(fixture_path, "b00f5082fbf5248e95891e59314d5bcfa075ab19847737d5a76072fd3457287a") &&
        sh39_hash_matches(sh39_workflow_join(root, "schemas/SEMANTIC_LSP_TRANSCRIPT.schema.json"), "590becd9f7745ecc26ed0f2686fd0bb47f1bbc32a5f4d3025b682d13fa200bee"); sh28_platform_release_text(fixture_path);
    DBuffer first_input = sh39_slsp_input(d_buffer_text(fixture), false); DBuffer second_input = sh39_slsp_input(d_buffer_text(fixture), true);
    DBuffer first_command = d_buffer_create(32768); DBuffer second_command = d_buffer_create(32768);
    Sh39Capture first = sh39_capture_create(4194304); Sh39Capture second = sh39_capture_create(4194304);
    bool first_complete = sh39_lsp_capture(run, first_input, first_command, first); bool second_complete = sh39_lsp_capture(run, second_input, second_command, second);
    DBuffer first_record = sh39_slsp_record(d_buffer_text(fixture), first); DBuffer second_record = sh39_slsp_record(d_buffer_text(fixture), second);
    bool records_written = run.fresh && first_record.ok && second_record.ok && sh39_write_new(sh39_workflow_join(output, "semantic-lsp-transcript-a.json"), d_buffer_text(first_record)) && sh39_write_new(sh39_workflow_join(output, "semantic-lsp-transcript-b.json"), d_buffer_text(second_record));
    usize index = 0;
    while index < 23 {
        bool complete = first_complete && second_complete; bool passed = false;
        if index < 20 { passed = complete && sh39_slsp_assert(index, first, d_buffer_text(fixture)) && sh39_slsp_assert(index, second, d_buffer_text(fixture)); }
        if index == 20 { passed = complete && records_written && d_buffer_text(first_record) == d_buffer_text(second_record); }
        if index == 21 { passed = complete && records_written && sh39_slsp_schema(d_buffer_text(first_record)) && sh39_slsp_schema(d_buffer_text(second_record)); }
        if index == 22 {
            text filename = text.concat(compiler, ".build.json"); DBuffer record = sh39_library_read(filename, 1048576);
            passed = record.ok && sh39_json_field(d_buffer_text(record), "schema") == "\"openc-sh5-windows-build-v1\"" && sh39_native_record_valid(d_buffer_text(record));
            complete = record.ok; d_buffer_destroy(record); sh28_platform_release_text(filename);
        }
        DBuffer additional = d_buffer_create(12582912); d_put(additional, "["); sh39_eval_extra(additional, "opposite-open-order", second_command, second); d_put(additional, "]");
        sh39_retained_row_extra(run, sh39_slsp_case_name(index), first_command, first, complete, passed && additional.ok, d_buffer_text(additional), report); d_buffer_destroy(additional); index = index + 1;
    }
    sh39_capture_destroy_owner(reinterpret(ptr byte, &first)); sh39_capture_destroy_owner(reinterpret(ptr byte, &second));
    d_buffer_destroy(first_input); d_buffer_destroy(second_input); d_buffer_destroy(first_command); d_buffer_destroy(second_command); d_buffer_destroy(first_record); d_buffer_destroy(second_record);
    return sh39_retained_finish(run, 23, report);
}
