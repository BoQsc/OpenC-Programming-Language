import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh39Audit { text inventory; text deferred; text review; usize files; usize converted_needed; usize deferred_count; usize native_count; usize historical_count; usize errors; usize rows; }

unsafe text sh39_audit_slice(text source, usize start, usize length) {
    ptr byte data = sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &source))); return text.from_utf8(data + start, length);
}

unsafe text sh39_audit_path(text root, text relative) {
    if text.byte_length(relative) == 0 { return root; }
    if cli_has_prefix(relative, "@repository/.github/") || relative == "@repository/.github" {
        return text.concat(root, text.concat("/../", cli_remove_prefix(relative, "@repository/")));
    }
    return text.concat(root, text.concat("/", relative));
}

unsafe text sh39_audit_field(text source, text field) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(source, state, 123) { return ""; }
    text result = ""; bool found = false;
    while !state.failed {
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(source, state); if !project_json_take(source, state, 58) { return ""; }
        project_json_skip_space(source, state);
        if span_equals_ascii(source, key.start, key.length, field) {
            if found || byte_at_or_zero(source, state.cursor) != 34 { return ""; }
            TextSpan value = project_json_string(source, state); if state.failed { return ""; }
            result = sh39_audit_slice(source, value.start, value.length); found = true;
        } else { project_json_skip_value(source, state); }
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { break; }
        if !project_json_take(source, state, 44) { return ""; }
    }
    if !project_json_take(source, state, 125) { return ""; } project_json_skip_space(source, state);
    if state.failed || state.cursor != text.byte_length(source) { return ""; } return result;
}

usize sh39_audit_hash(text source) {
    usize hash = 2166136261; usize index = 0;
    while index < text.byte_length(source) { hash = (hash * 131 + cast(usize, byte_at_or_zero(source, index))) % cast(usize, 4294967291); index = index + 1; }
    return hash;
}

bool sh39_audit_suffix(text name, text suffix) {
    usize length = text.byte_length(name); usize count = text.byte_length(suffix); if length < count { return false; }
    usize index = 0;
    while index < count {
        u8 value = byte_at_or_zero(name, length - count + index); if value >= 65 && value <= 90 { value = value + 32; }
        if value != byte_at_or_zero(suffix, index) { return false; } index = index + 1;
    }
    return true;
}

bool sh39_audit_script(text name) {
    return sh39_audit_suffix(name, ".py") || sh39_audit_suffix(name, ".ps1") || sh39_audit_suffix(name, ".bat") || sh39_audit_suffix(name, ".cmd");
}

unsafe void sh39_audit_problem(ref Sh39Audit audit, text reason, text relative) {
    audit.errors = audit.errors + 1; io.error(reason); io.error(": "); io.error(relative); io.error("\n");
}

unsafe status sh39_audit_row(text source, ref JsonState state, out text row) {
    project_json_skip_space(source, state); usize start = state.cursor;
    project_json_skip_value(source, state);
    if state.failed || state.cursor <= start { return status{code = 2}; }
    row = sh39_audit_slice(source, start, state.cursor - start); return status{code = 0};
}

unsafe status sh39_audit_entries(text inventory, out text entries) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(inventory, state, 123) { return status{code = 2}; }
    bool found = false; text result = "";
    while !state.failed {
        project_json_skip_space(inventory, state); if byte_at_or_zero(inventory, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(inventory, state); if !project_json_take(inventory, state, 58) { return status{code = 2}; }
        text value; status read = sh39_audit_row(inventory, state, out value); if !read.ok { return read; }
        if span_equals_ascii(inventory, key.start, key.length, "entries") { if found { return status{code = 2}; } result = value; found = true; }
        project_json_skip_space(inventory, state); if byte_at_or_zero(inventory, state.cursor) == 125 { break; }
        if !project_json_take(inventory, state, 44) { return status{code = 2}; }
    }
    if !project_json_take(inventory, state, 125) { return status{code = 2}; } project_json_skip_space(inventory, state);
    if state.failed || state.cursor != text.byte_length(inventory) || !found { return status{code = 2}; }
    entries = result; return status{code = 0};
}

unsafe status sh39_audit_find(text entries, text relative, out text row, out usize matches) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(entries, state, 91) { return status{code = 2}; }
    usize count = 0; text result = "";
    while !state.failed {
        project_json_skip_space(entries, state); if byte_at_or_zero(entries, state.cursor) == 93 { break; }
        text value; status read = sh39_audit_row(entries, state, out value); if !read.ok { return read; }
        if sh39_audit_field(value, "path") == relative { result = value; count = count + 1; }
        project_json_skip_space(entries, state); if byte_at_or_zero(entries, state.cursor) == 93 { break; }
        if !project_json_take(entries, state, 44) { return status{code = 2}; }
    }
    if !project_json_take(entries, state, 93) { return status{code = 2}; }
    row = result; matches = count; return status{code = 0};
}

unsafe void sh39_audit_file(text root, text relative, ref Sh39Audit audit) {
    audit.files = audit.files + 1; text row; usize matches;
    status found = sh39_audit_find(audit.inventory, relative, out row, out matches);
    if !found.ok { sh39_audit_problem(audit, "malformed inventory", relative); return; }
    if matches != 1 { sh39_audit_problem(audit, "unclassified or duplicate first-party launcher", relative); return; }
    text classification = sh39_audit_field(row, "classification");
    if classification != "CONVERT" && classification != "independentoracle" && classification != "platformexternal" && classification != "historical" { sh39_audit_problem(audit, "invalid classification", relative); return; }
    if text.byte_length(sh39_audit_field(row, "reason")) == 0 || text.byte_length(sh39_audit_field(row, "replacement")) == 0 { sh39_audit_problem(audit, "missing rationale/replacement", relative); }
    text source; status loaded = file.read_text(sh39_audit_path(root, relative), out source);
    if !loaded.ok { sh39_audit_problem(audit, "unreadable launcher", relative); return; }
    text expected = sh39_audit_field(row, "content_hash");
    if text.byte_length(expected) == 0 || sh39_audit_hash(source) != native_parse_usize(expected) { sh39_audit_problem(audit, "launcher content drift", relative); }
    DBuffer digest = d_buffer_create(65); ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    winmd_sha256_hex(sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &source))), text.byte_length(source), digest);
    if !digest.ok || digest.length != 64 || d_buffer_text(digest) != sh39_audit_field(row, "sha256") { sh39_audit_problem(audit, "launcher SHA-256 drift", relative); }
    if classification == "CONVERT" {
        if sh39_deferred_script(audit.deferred, relative, d_buffer_text(digest)) { audit.deferred_count = audit.deferred_count + 1; io.print("DEFERRED-RESEARCH "); io.println(relative); }
        else {
            usize reviewed = sh39_tool_review_status(audit.review, relative, d_buffer_text(digest));
            if reviewed == 1 { audit.native_count = audit.native_count + 1; io.print("NATIVE-REPLACEMENT "); io.println(relative); }
            else if reviewed == 2 { audit.historical_count = audit.historical_count + 1; io.print("HISTORICAL-NOT-PORTED "); io.println(relative); }
            else { audit.converted_needed = audit.converted_needed + 1; io.print("CONVERT "); io.println(relative); }
        }
    }
}

bool sh39_audit_excluded(text relative) {
    return relative == ".git" || relative == "build-output" || relative == "third_party" || relative == "history" || relative == ".venv" || relative == ".codex";
}

unsafe void sh39_audit_close(usize handle) {
    usize returned = 0; usize[1] arguments = {handle}; sh39_host_call("FindClose", reinterpret(ptr byte, &arguments), 1, returned);
}

unsafe bool sh39_audit_name(ptr byte data, ref DBuffer name) {
    usize index = 0; name.length = 0;
    while index < 260 {
        usize value = sh39_host_number(data, 44 + index * 2, 2); index = index + 1;
        if value == 0 { return name.ok; }
        if value >= 55296 && value <= 56319 {
            if index == 260 { return false; }
            usize low = sh39_host_number(data, 44 + index * 2, 2); index = index + 1;
            if low < 56320 || low > 57343 { return false; } value = 65536 + (value - 55296) * 1024 + low - 56320;
        } else if value >= 56320 && value <= 57343 { return false; }
        sh28_platform_put_scalar(name, value);
    }
    return false;
}

unsafe bool sh39_audit_exists(text filename) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    usize[1] arguments = {sh28_platform_word(wide)}; usize bits = 0;
    status queried = sh39_host_call("GetFileAttributesW", reinterpret(ptr byte, &arguments), 1, bits);
    return queried.ok && (bits & 4294967295) != 4294967295 && (bits & 1040) == 0;
}

unsafe void sh39_audit_walk(text root, text relative, usize depth, ref Sh39Audit audit) {
    if depth > 32 { sh39_audit_problem(audit, "directory depth limit", relative); return; }
    usize kernel; status kernel_opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !kernel_opened.ok { sh39_audit_problem(audit, "platform unavailable", relative); return; } scope sh28_platform_library_close(kernel);
    usize first; status found_first = sh28_platform_symbol(kernel, "FindFirstFileW", out first);
    if !found_first.ok { sh39_audit_problem(audit, "directory platform unavailable", relative); return; }
    usize next; status found_next = sh28_platform_symbol(kernel, "FindNextFileW", out next);
    if !found_next.ok { sh39_audit_problem(audit, "directory platform unavailable", relative); return; }
    usize last_error; status found_error = sh28_platform_symbol(kernel, "GetLastError", out last_error);
    if !found_error.ok { sh39_audit_problem(audit, "directory platform unavailable", relative); return; }
    ptr byte wide = sh28_platform_utf16(text.concat(sh39_audit_path(root, relative), "/*"));
    if wide == null { sh39_audit_problem(audit, "invalid directory path", relative); return; } scope memory.free(wide);
    ptr byte data = memory.alloc(592); if data == null { sh39_audit_problem(audit, "directory allocation failure", relative); return; } scope memory.free(data);
    usize[2] arguments = {sh28_platform_word(wide), sh28_platform_word(data)};
    usize handle = sh28_platform_call(first, reinterpret(ptr byte, &arguments), 2);
    if handle == ~cast(usize, 0) { sh39_audit_problem(audit, "unreadable directory", relative); return; } scope sh39_audit_close(handle);
    DBuffer name = d_buffer_create(1041); ptr byte name_owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(name_owner);
    while true {
        if !sh39_audit_name(data, name) { sh39_audit_problem(audit, "invalid directory entry", relative); return; }
        text entry = d_buffer_text(name); text child = entry; if text.byte_length(relative) != 0 { child = text.concat(relative, text.concat("/", entry)); }
        if entry != "." && entry != ".." && entry != "__pycache__" && !sh39_audit_excluded(child) {
            usize attributes = sh39_host_number(data, 0, 4);
            if (attributes & 1024) != 0 { sh39_audit_problem(audit, "unscanned reparse point", child); }
            else if (attributes & 16) != 0 { sh39_audit_walk(root, child, depth + 1, audit); }
            else if sh39_audit_script(entry) { sh39_audit_file(root, child, audit); }
            if audit.files > 4096 { sh39_audit_problem(audit, "launcher count limit", child); return; }
        }
        arguments[0] = handle; arguments[1] = sh28_platform_word(data);
        usize returned = sh28_platform_call(next, reinterpret(ptr byte, &arguments), 2);
        if returned == 0 {
            usize error = sh28_platform_call(last_error, null, 0);
            if error != 18 { sh39_audit_problem(audit, "directory enumeration failed", relative); } break;
        }
    }
}

unsafe i32 sh39_audit_command() {
    usize option = 2; while option < process.argument_count() { if process.argument(option) == "--refresh" { return sh39_audit_refresh_command(); } option = option + 1; }
    text root = ""; text output_path = ""; usize argument = 2;
    while argument < process.argument_count() {
        text value = process.argument(argument);
        if cli_has_prefix(value, "--root=") { root = cli_remove_prefix(value, "--root="); }
        else if cli_has_prefix(value, "--output=") { output_path = cli_remove_prefix(value, "--output="); }
        else { return 64; } argument = argument + 1;
    }
    if text.byte_length(root) == 0 { io.error("usage: openc tool audit --root=ROOT [--output=JSON]\n"); return 64; }
    text inventory; status loaded = file.read_text(sh39_audit_path(root, "docs/sh39/dependency_inventory.json"), out inventory);
    if !loaded.ok { return 1; } if text.byte_length(inventory) > 8388608 { return 1; }
    if sh39_audit_field(inventory, "schema") != "openc.dependencies.v1" { return 1; }
    text entries; status parsed = sh39_audit_entries(inventory, out entries); if !parsed.ok { return 1; }
    DBuffer deferred = sh39_deferred_manifest(root); ptr byte deferred_owner = reinterpret(ptr byte, &deferred); scope d_buffer_destroy_owner(deferred_owner);
    if !deferred.ok { io.error("error[OPENC-RESEARCH-POLICY]: deferred research catalog or preserved workflow identity is invalid\n"); return 1; }
    DBuffer review = sh39_tool_review_load(root); ptr byte review_owner = reinterpret(ptr byte, &review); scope d_buffer_destroy_owner(review_owner);
    if !review.ok { io.error("error[OPENC-TOOL-REVIEW]: maintained-tool review or workflow identity is invalid\n"); return 1; }
    Sh39Audit audit = Sh39Audit{inventory = entries, deferred = d_buffer_text(deferred), review = d_buffer_text(review), files = 0, converted_needed = 0, deferred_count = 0, native_count = 0, historical_count = 0, errors = 0, rows = 0};
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(entries, state, 91) { return 1; }
    while !state.failed {
        project_json_skip_space(entries, state); if byte_at_or_zero(entries, state.cursor) == 93 { break; }
        text row; status read = sh39_audit_row(entries, state, out row); if !read.ok { return 1; }
        text relative = sh39_audit_field(row, "path");
        if !sh39_audit_script(relative) || native_contains(relative, "..") || native_contains(relative, "\\") || native_contains(relative, ":") || byte_at_or_zero(relative, 0) == 47 { sh39_audit_problem(audit, "invalid inventory path", relative); }
        else if !sh39_audit_exists(sh39_audit_path(root, relative)) { sh39_audit_problem(audit, "stale inventory entry", relative); }
        audit.rows = audit.rows + 1; if audit.rows > 4096 { return 1; }
        project_json_skip_space(entries, state); if byte_at_or_zero(entries, state.cursor) == 93 { break; }
        if !project_json_take(entries, state, 44) { return 1; }
    }
    if !project_json_take(entries, state, 93) { return 1; }
    sh39_audit_walk(root, "", 0, audit);
    if sh39_audit_repository_present(root) { sh39_audit_walk(root, "@repository/.github", 0, audit); }
    if audit.files != audit.rows { sh39_audit_problem(audit, "inventory/scan count mismatch", root); }
    DBuffer report = d_buffer_create(1024); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.dependency_audit.v2\",\"scanned_files\":"); d_put_usize(report, audit.files);
    d_put(report, ",\"inventory_rows\":"); d_put_usize(report, audit.rows);
    d_put(report, ",\"convert_remaining\":"); d_put_usize(report, audit.converted_needed);
    d_put(report, ",\"native_replacements\":"); d_put_usize(report, audit.native_count);
    d_put(report, ",\"retired_history_warnings\":"); d_put_usize(report, audit.historical_count);
    d_put(report, ",\"original_classifications_preserved\":true,\"history_is_not_pass\":true,\"maintained_review_sha256\":"); sh39_host_json(report, sh39_tool_review_sha256());
    d_put(report, ",\"deferred_research_warnings\":"); d_put_usize(report, audit.deferred_count);
    d_put(report, ",\"deferred_research_is_not_pass\":true,\"deferred_catalog_sha256\":"); sh39_host_json(report, sh39_deferred_manifest_sha256());
    d_put(report, ",\"errors\":"); d_put_usize(report, audit.errors);
    d_put(report, ",\"status\":\""); if audit.errors == 0 && audit.converted_needed == 0 { d_put(report, "PASS"); } else { d_put(report, "FAIL"); } d_put(report, "\"}\n");
    if !report.ok { return 1; }
    if text.byte_length(output_path) != 0 { status written = file.write_text(output_path, d_buffer_text(report)); if !written.ok { return 1; } }
    io.print(d_buffer_text(report)); if audit.errors != 0 || audit.converted_needed != 0 { return 1; } return 0;
}
