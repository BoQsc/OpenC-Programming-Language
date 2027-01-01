import system.memory;
import system.text;

text sh39_tool_review_path() { return "docs/sh39/maintained-tool-review.json"; }
text sh39_tool_review_sha256() { return "a3f4d1af119b58339f668aebf3943f518bacade3068dca7028067d7980246bd7"; }

unsafe bool sh39_tool_review_bytes(text source) {
    DBuffer digest = d_buffer_create(65);
    winmd_sha256_hex(sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &source))), text.byte_length(source), digest);
    bool valid = digest.ok && d_buffer_text(digest) == sh39_tool_review_sha256(); d_buffer_destroy(digest); return valid;
}

bool sh39_tool_review_gate(text name) {
    usize index = 0;
    while index < sh39_required_gate_count() {
        if sh39_qualification_gate_name(index) == name { return sh39_qualification_native_port(index) || sh39_qualification_component_port(index); }
        index = index + 1;
    }
    return false;
}

unsafe usize sh39_tool_review_status(text source, text path, text sha256) {
    JsonState state = JsonState{cursor = 0, failed = false}; text entries = sh39_library_raw(source, "resolutions");
    while !state.failed {
        text row = sh39_library_next(entries, state); if row == "" { break; }
        if sh39_library_field(row, "path") == path && sh39_library_field(row, "sha256") == sha256 {
            text disposition = sh39_library_field(row, "disposition"); if disposition == "native" { return 1; } if disposition == "historical" { return 2; } return 0;
        }
    }
    return 0;
}

unsafe bool sh39_tool_review_workflows(text root, text entries, bool preserved, usize required) {
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; bool valid = true;
    while valid && !state.failed {
        text row = sh39_library_next(entries, state); if row == "" { break; }
        text key = "path"; if preserved { key = "archived_path"; }
        text path = sh39_library_field(row, key); text sha256 = sh39_library_field(row, "sha256");
        valid = sh39_digest_valid(sha256) && sh39_library_hash(sh39_audit_path(root, path), sha256); count = count + 1;
    }
    return valid && !state.failed && count == required;
}

unsafe DBuffer sh39_tool_review_load(text root) {
    DBuffer source = sh39_library_read(sh39_audit_path(root, sh39_tool_review_path()), 524288);
    bool valid = source.ok && sh39_tool_review_bytes(d_buffer_text(source));
    valid = valid && sh39_tool_review_workflows(root, sh39_library_raw(d_buffer_text(source), "workflow_sources"), false, 13) &&
        sh39_tool_review_workflows(root, sh39_library_raw(d_buffer_text(source), "preserved_product_workflows"), true, 5);
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize native = 0; usize historical = 0;
    text entries = sh39_library_raw(d_buffer_text(source), "resolutions");
    while valid && !state.failed {
        text row = sh39_library_next(entries, state); if row == "" { break; }
        text path = sh39_library_field(row, "path"); text hash = sh39_library_field(row, "sha256"); text disposition = sh39_library_field(row, "disposition");
        valid = path != "" && sh39_digest_valid(hash) && sh39_library_field(row, "contract") != "" && sh39_library_field(row, "replacement") != "";
        JsonState gates = JsonState{cursor = 0, failed = false}; usize gate_count = 0; text required = sh39_library_raw(row, "required_gates");
        while valid && !gates.failed {
            text item = sh39_library_next(required, gates); if item == "" { break; }
            DBuffer name = d_buffer_create(256); valid = sh39_json_string(item, name) && sh39_tool_review_gate(d_buffer_text(name)); d_buffer_destroy(name); gate_count = gate_count + 1;
        }
        if disposition == "native" { native = native + 1; valid = valid && gate_count != 0; }
        else if disposition == "historical" { historical = historical + 1; valid = valid && gate_count == 0; }
        else { valid = false; }
        valid = valid && !gates.failed; count = count + 1;
    }
    source.ok = valid && !state.failed && count == 245 && native == 173 && historical == 72; return source;
}

unsafe bool sh39_tool_review_contracts(text root) {
    DBuffer source = sh39_tool_review_load(root); DBuffer changed = d_buffer_create(524288);
    bool valid = source.ok && sh39_tool_review_gate("sh39-compiler-runtime") && !sh39_tool_review_gate("unported-placeholder") &&
        sh39_tool_review_status(d_buffer_text(source), "compiler/selfhost/verify_sh28_eval.py", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa") == 0 &&
        sh39_tool_review_status(d_buffer_text(source), "unreviewed-tool.py", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa") == 0;
    text fields = "\"required_product_gates\": 87\0\"required_bootstrap_generations\": 20\0\"historical_is_not_pass\": true\0\"unknown_sources_fail\": true\0"; usize index = 0;
    while index < 4 { changed.length = 0; sh39_library_replace(changed, d_buffer_text(source), sh39_ci_table_value(fields, index), "\"unknown\": false"); valid = valid && changed.ok && d_buffer_text(changed) != d_buffer_text(source) && !sh39_tool_review_bytes(d_buffer_text(changed)); index = index + 1; }
    d_buffer_destroy(source); d_buffer_destroy(changed); return valid;
}
