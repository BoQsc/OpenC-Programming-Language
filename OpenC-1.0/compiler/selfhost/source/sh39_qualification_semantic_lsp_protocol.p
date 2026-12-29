import system.text;

text sh39_slsp_method(usize request) {
    if request == 2 || request == 3 { return "textDocument/documentSymbol"; }
    if request == 4 { return "textDocument/hover"; }
    if request == 5 || request == 12 { return "textDocument/definition"; }
    if request == 6 { return "textDocument/references"; }
    if request == 7 { return "textDocument/completion"; }
    if request == 8 { return "textDocument/prepareRename"; }
    if request >= 9 && request <= 11 { return "textDocument/rename"; }
    return "";
}

unsafe DBuffer sh39_slsp_request(text fixture, usize request) {
    text documents = sh39_json_field(fixture, "documents"); text document = sh39_json_field(documents, "main");
    if request == 2 { document = sh39_json_field(documents, "types"); }
    DBuffer message = d_buffer_create(32768); d_put(message, "{\"jsonrpc\":\"2.0\",\"id\":"); d_put_usize(message, request);
    d_put(message, ",\"method\":"); cli_json_text(message, sh39_slsp_method(request)); d_put(message, ",\"params\":{\"textDocument\":{\"uri\":");
    d_put(message, sh39_json_field(document, "uri")); d_put(message, "}");
    if request >= 4 {
        d_put(message, ",\"position\":");
        if request == 7 { d_put(message, "{\"line\":6,\"character\":11}"); }
        else {
            text position = "point_use"; if request == 4 { position = "area_declaration"; }
            d_put(message, sh39_json_field(sh39_json_field(fixture, "positions"), position));
        }
    }
    if request == 6 { d_put(message, ",\"context\":{\"includeDeclaration\":true}"); }
    if request >= 9 && request <= 11 {
        text name = "Vertex"; if request == 10 { name = "struct"; } if request == 11 { name = "area"; }
        d_put(message, ",\"newName\":"); cli_json_text(message, name);
    }
    d_put(message, "}}"); return message;
}

unsafe DBuffer sh39_slsp_input(text fixture, bool reverse) {
    DBuffer input = d_buffer_create(131072); DBuffer initialize = d_buffer_create(32768);
    d_put(initialize, "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{\"rootUri\":");
    d_put(initialize, sh39_json_field(fixture, "root_uri")); d_put(initialize, ",\"capabilities\":{}}}");
    cli_lsp_audit_put_frame(input, d_buffer_text(initialize)); input.ok = input.ok && initialize.ok; d_buffer_destroy(initialize);
    cli_lsp_audit_put_frame(input, "{\"jsonrpc\":\"2.0\",\"method\":\"initialized\",\"params\":{}}");
    text[3] names = {"types", "main", "outside"}; text documents = sh39_json_field(fixture, "documents"); usize index = 0;
    while index < 3 {
        usize chosen = index; if reverse { chosen = 2 - index; } text document = sh39_json_field(documents, names[chosen]);
        DBuffer open_message = d_buffer_create(32768);
        d_put(open_message, "{\"jsonrpc\":\"2.0\",\"method\":\"textDocument/didOpen\",\"params\":{\"textDocument\":{\"uri\":");
        d_put(open_message, sh39_json_field(document, "uri")); d_put(open_message, ",\"languageId\":\"openc\",\"version\":"); d_put_usize(open_message, index + 1);
        d_put(open_message, ",\"text\":"); d_put(open_message, sh39_json_field(document, "source")); d_put(open_message, "}}}");
        cli_lsp_audit_put_frame(input, d_buffer_text(open_message)); input.ok = input.ok && open_message.ok; d_buffer_destroy(open_message); index = index + 1;
    }
    usize request = 2;
    while request <= 11 { DBuffer message = sh39_slsp_request(fixture, request); cli_lsp_audit_put_frame(input, d_buffer_text(message)); input.ok = input.ok && message.ok; d_buffer_destroy(message); request = request + 1; }
    DBuffer close_message = d_buffer_create(32768); d_put(close_message, "{\"jsonrpc\":\"2.0\",\"method\":\"textDocument/didClose\",\"params\":{\"textDocument\":{\"uri\":");
    d_put(close_message, sh39_json_field(sh39_json_field(documents, "types"), "uri")); d_put(close_message, "}}}");
    cli_lsp_audit_put_frame(input, d_buffer_text(close_message)); input.ok = input.ok && close_message.ok; d_buffer_destroy(close_message);
    DBuffer definition = sh39_slsp_request(fixture, 12); cli_lsp_audit_put_frame(input, d_buffer_text(definition)); input.ok = input.ok && definition.ok; d_buffer_destroy(definition);
    cli_lsp_audit_put_frame(input, "{\"jsonrpc\":\"2.0\",\"id\":13,\"method\":\"shutdown\",\"params\":null}");
    cli_lsp_audit_put_frame(input, "{\"jsonrpc\":\"2.0\",\"method\":\"exit\",\"params\":null}"); return input;
}

unsafe text sh39_slsp_item(text array, usize wanted) {
    JsonState state = JsonState{cursor = 0, failed = false}; usize index = 0;
    while !state.failed { text item = sh39_scripting_next(array, state); if item == "" { return ""; } if index == wanted { return item; } index = index + 1; }
    return "";
}

unsafe usize sh39_slsp_count(text array) {
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed { text item = sh39_scripting_next(array, state); if item == "" { break; } count = count + 1; }
    if state.failed { return ~cast(usize, 0); } return count;
}

unsafe DBuffer sh39_slsp_record(text fixture, ref Sh39Capture capture) {
    DBuffer record = d_buffer_create(1048576);
    d_put(record, "{\"schema\":\"openc.semantic_lsp_transcript.v1\",\"server\":\"openc-lsp\",\"target\":\"windows-x86_64-hosted\",\"transport\":\"stdio-content-length\",\"projectRoot\":");
    d_put(record, sh39_json_field(fixture, "root_uri")); d_put(record, ",\"documents\":[");
    text[3] names = {"outside", "main", "types"}; usize index = 0;
    while index < 3 { if index != 0 { d_put(record, ","); } d_put(record, sh39_json_field(sh39_json_field(sh39_json_field(fixture, "documents"), names[index]), "uri")); index = index + 1; }
    d_put(record, "],\"semanticMethods\":[\"textDocument/documentSymbol\",\"textDocument/hover\",\"textDocument/definition\",\"textDocument/references\",\"textDocument/completion\",\"textDocument/prepareRename\",\"textDocument/rename\"],\"messages\":[");
    usize request = 2;
    while request <= 12 {
        if request != 2 { d_put(record, ","); } DBuffer message = sh39_slsp_request(fixture, request);
        d_put(record, "{\"direction\":\"client-to-server\",\"message\":"); d_put(record, d_buffer_text(message)); record.ok = record.ok && message.ok; d_buffer_destroy(message);
        d_put(record, "},{\"direction\":\"server-to-client\",\"message\":"); usize frame = request + 2; if request == 12 { frame = 15; }
        text body = sh39_lsp_body(capture, frame); if body == "" { record.ok = false; } else { d_put(record, body); } d_put(record, "}"); request = request + 1;
    }
    d_put(record, "]}"); return record;
}

unsafe bool sh39_slsp_schema(text document) {
    if !sh39_json_valid(document) || sh39_lsp_object_members(document) != 8 ||
        sh39_json_field(document, "schema") != "\"openc.semantic_lsp_transcript.v1\"" || sh39_json_field(document, "server") != "\"openc-lsp\"" ||
        sh39_json_field(document, "target") != "\"windows-x86_64-hosted\"" || sh39_json_field(document, "transport") != "\"stdio-content-length\"" { return false; }
    DBuffer decoded = d_buffer_create(32768); bool valid = sh39_json_string(sh39_json_field(document, "projectRoot"), decoded) && decoded.length != 0;
    text documents = sh39_json_field(document, "documents"); usize document_count = sh39_slsp_count(documents); if document_count < 2 || document_count == ~cast(usize, 0) { valid = false; }
    usize index = 0;
    while valid && index < document_count {
        decoded.length = 0; text item = sh39_slsp_item(documents, index); valid = sh39_json_string(item, decoded) && decoded.length != 0;
        usize previous = 0; while previous < index { if item == sh39_slsp_item(documents, previous) { valid = false; } previous = previous + 1; } index = index + 1;
    }
    text methods = sh39_json_field(document, "semanticMethods"); if sh39_slsp_count(methods) != 7 { valid = false; }
    text[7] expected = {"\"textDocument/documentSymbol\"", "\"textDocument/hover\"", "\"textDocument/definition\"", "\"textDocument/references\"", "\"textDocument/completion\"", "\"textDocument/prepareRename\"", "\"textDocument/rename\""};
    index = 0; while index < 7 { usize seen = 0; usize candidate = 0; while candidate < 7 { if sh39_slsp_item(methods, candidate) == expected[index] { seen = seen + 1; } candidate = candidate + 1; } valid = valid && seen == 1; index = index + 1; }
    text messages = sh39_json_field(document, "messages"); usize count = sh39_slsp_count(messages); valid = valid && count >= 14 && count != ~cast(usize, 0); index = 0;
    while valid && index < count {
        text message = sh39_slsp_item(messages, index); text direction = sh39_json_field(message, "direction");
        valid = sh39_lsp_object_members(message) == 2 && (direction == "\"client-to-server\"" || direction == "\"server-to-client\"") &&
            sh39_lsp_object_members(sh39_json_field(message, "message")) != ~cast(usize, 0); index = index + 1;
    }
    d_buffer_destroy(decoded); return valid;
}
