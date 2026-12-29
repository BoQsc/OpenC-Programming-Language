import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh39AuditCensus { DBuffer scripts; DBuffer sources; DBuffer usages; DBuffer reference_blobs; usize errors; usize files; usize bytes; }

unsafe text sh39_audit_raw(text source, text field) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(source, state, 123) { return ""; }
    text result = ""; bool found = false;
    while !state.failed {
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(source, state); if !project_json_take(source, state, 58) { return ""; }
        text value; status read = sh39_audit_row(source, state, out value); if !read.ok { return ""; }
        if span_equals_ascii(source, key.start, key.length, field) { if found { return ""; } found = true; result = value; }
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { break; } if !project_json_take(source, state, 44) { return ""; }
    }
    if !project_json_take(source, state, 125) { return ""; } project_json_skip_space(source, state);
    if state.failed || state.cursor != text.byte_length(source) { return ""; } return result;
}

unsafe bool sh39_audit_repository_present(text root) {
    ptr byte wide = sh28_platform_utf16(sh39_audit_path(root, "@repository/.github")); if wide == null { return false; } scope memory.free(wide);
    usize result = 0; usize[1] arguments = {sh28_platform_word(wide)};
    status queried = sh39_host_call("GetFileAttributesW", reinterpret(ptr byte, &arguments), 1, result);
    return queried.ok && (result & 4294967295) != 4294967295 && (result & 1040) == 16;
}

bool sh39_audit_textual(text name) {
    return sh39_audit_script(name) || sh39_audit_suffix(name, ".p") || sh39_audit_suffix(name, ".md") || sh39_audit_suffix(name, ".json") ||
        sh39_audit_suffix(name, ".yml") || sh39_audit_suffix(name, ".yaml") || sh39_audit_suffix(name, ".toml") || sh39_audit_suffix(name, ".txt");
}

unsafe void sh39_audit_collect(text root, text relative, usize depth, ref Sh39AuditCensus census) {
    if depth > 32 { census.errors = census.errors + 1; return; }
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { census.errors = census.errors + 1; return; } scope sh28_platform_library_close(kernel);
    usize first; status found_first = sh28_platform_symbol(kernel, "FindFirstFileW", out first); if !found_first.ok { census.errors = census.errors + 1; return; }
    usize next; status found_next = sh28_platform_symbol(kernel, "FindNextFileW", out next); if !found_next.ok { census.errors = census.errors + 1; return; }
    usize last; status found_last = sh28_platform_symbol(kernel, "GetLastError", out last); if !found_last.ok { census.errors = census.errors + 1; return; }
    ptr byte wide = sh28_platform_utf16(text.concat(sh39_audit_path(root, relative), "/*")); if wide == null { census.errors = census.errors + 1; return; } scope memory.free(wide);
    ptr byte data = memory.alloc(592); if data == null { census.errors = census.errors + 1; return; } scope memory.free(data);
    usize[2] arguments = {sh28_platform_word(wide), sh28_platform_word(data)}; usize handle = sh28_platform_call(first, reinterpret(ptr byte, &arguments), 2);
    if handle == ~cast(usize, 0) { census.errors = census.errors + 1; return; } scope sh39_audit_close(handle);
    DBuffer name = d_buffer_create(1041); ptr byte owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(owner);
    while true {
        if !sh39_audit_name(data, name) { census.errors = census.errors + 1; return; } text entry = d_buffer_text(name); text child = entry;
        if relative != "" { child = text.concat(relative, text.concat("/", entry)); }
        if entry != "." && entry != ".." && entry != "__pycache__" && !sh39_audit_excluded(child) {
            usize attributes = sh39_host_number(data, 0, 4);
            if (attributes & 1024) != 0 { census.errors = census.errors + 1; }
            else if (attributes & 16) != 0 { sh39_audit_collect(root, child, depth + 1, census); }
            else {
                if sh39_audit_script(child) { d_put(census.scripts, child); d_put_byte(census.scripts, 10); }
                if sh39_audit_textual(child) && child != "docs/sh39/dependency_inventory.json" { d_put(census.sources, child); d_put_byte(census.sources, 10); }
            }
        }
        if !census.scripts.ok || !census.sources.ok { census.errors = census.errors + 1; return; }
        arguments[0] = handle; arguments[1] = sh28_platform_word(data); usize returned = sh28_platform_call(next, reinterpret(ptr byte, &arguments), 2);
        if returned == 0 { if sh28_platform_call(last, null, 0) != 18 { census.errors = census.errors + 1; } break; }
    }
}

unsafe text sh39_audit_line(text source, ref usize cursor) {
    usize start = cursor; usize length = text.byte_length(source); while cursor < length && byte_at_or_zero(source, cursor) != 10 { cursor = cursor + 1; }
    usize end = cursor; if end > start && byte_at_or_zero(source, end - 1) == 13 { end = end - 1; } if cursor < length { cursor = cursor + 1; }
    return sh39_audit_slice(source, start, end - start);
}

bool sh39_audit_less(text first, text second) {
    usize index = 0; while index < text.byte_length(first) && index < text.byte_length(second) {
        u8 left = byte_at_or_zero(first, index); u8 right = byte_at_or_zero(second, index); if left != right { return left < right; } index = index + 1;
    } return text.byte_length(first) < text.byte_length(second);
}

unsafe text sh39_audit_next_path(text paths, text previous) {
    usize cursor = 0; text result = ""; while cursor < text.byte_length(paths) { text value = sh39_audit_line(paths, cursor);
        if sh39_audit_less(previous, value) && (result == "" || sh39_audit_less(value, result)) { result = value; }
    } return result;
}

unsafe text sh39_audit_basename(text filename) {
    usize index = 0; usize start = 0; while index < text.byte_length(filename) { if byte_at_or_zero(filename, index) == 47 { start = index + 1; } index = index + 1; }
    return sh39_audit_slice(filename, start, text.byte_length(filename) - start);
}

bool sh39_audit_module_byte(u8 value) { return (value >= 65 && value <= 90) || (value >= 97 && value <= 122) || (value >= 48 && value <= 57) || value == 95 || value == 46; }

unsafe bool sh39_audit_import_reference(text line, text stem) {
    usize cursor = 0; while byte_at_or_zero(line, cursor) == 32 || byte_at_or_zero(line, cursor) == 9 { cursor = cursor + 1; }
    text trimmed = sh39_audit_slice(line, cursor, text.byte_length(line) - cursor); bool imported = cli_has_prefix(trimmed, "import "); bool from_import = cli_has_prefix(trimmed, "from ");
    if !imported && !from_import { return false; } cursor = 7; if from_import { cursor = 5; }
    while cursor < text.byte_length(trimmed) {
        while byte_at_or_zero(trimmed, cursor) == 32 || byte_at_or_zero(trimmed, cursor) == 9 { cursor = cursor + 1; }
        usize first = cursor; usize last = cursor; while sh39_audit_module_byte(byte_at_or_zero(trimmed, cursor)) { if byte_at_or_zero(trimmed, cursor) == 46 { last = cursor + 1; } cursor = cursor + 1; }
        if cursor == first { break; } if sh39_audit_slice(trimmed, last, cursor - last) == stem { return true; }
        if from_import { if sh39_audit_slice(trimmed, first, cursor - first) != "." { return false; } text suffix = sh39_audit_slice(trimmed, cursor, text.byte_length(trimmed) - cursor); usize offset = native_find(suffix, "import "); if offset > text.byte_length(suffix) { return false; } cursor = cursor + offset + 7; from_import = false; }
        else { while cursor < text.byte_length(trimmed) && byte_at_or_zero(trimmed, cursor) != 44 { cursor = cursor + 1; } if cursor == text.byte_length(trimmed) { break; } cursor = cursor + 1; }
    } return false;
}

unsafe void sh39_audit_reference_json(text line, ref DBuffer output) {
    if sh28_utf8_valid(line) { sh39_host_json(output, line); return; }
    d_put(output, "null,\"reference_hex\":\""); usize index = 0;
    while index < text.byte_length(line) { usize value = cast(usize, byte_at_or_zero(line, index)); d_put(output, project_hex_digit(value / 16)); d_put(output, project_hex_digit(value % 16)); index = index + 1; } d_put_byte(output, 34);
}

unsafe void sh39_audit_reference(text line, ref Sh39AuditCensus census, ref DBuffer output, text filename, text source_hash, usize offset) {
    if text.byte_length(line) <= 1024 { sh39_audit_reference_json(line, output); return; }
    DBuffer hash = d_buffer_create(65); ptr byte hash_owner = reinterpret(ptr byte, &hash); scope d_buffer_destroy_owner(hash_owner);
    ptr byte data = sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &line))); winmd_sha256_hex(data, text.byte_length(line), hash);
    if !hash.ok || hash.length != 64 { output.ok = false; return; }
    if !sh39_digest_valid(source_hash) { output.ok = false; return; }
    text digest = d_buffer_text(hash); DBuffer key = d_buffer_create(70); ptr byte key_owner = reinterpret(ptr byte, &key); scope d_buffer_destroy_owner(key_owner);
    d_put_byte(key, 34); d_put(key, digest); d_put(key, "\":{");
    if !key.ok { output.ok = false; return; }
    if !native_contains(d_buffer_text(census.reference_blobs), d_buffer_text(key)) {
        if census.reference_blobs.length != 0 { d_put_byte(census.reference_blobs, 44); }
        sh39_host_json(census.reference_blobs, digest); d_put(census.reference_blobs, ":{\"source\":"); sh39_host_json(census.reference_blobs, filename);
        d_put(census.reference_blobs, ",\"source_sha256\":"); sh39_host_json(census.reference_blobs, source_hash); d_put(census.reference_blobs, ",\"offset\":"); d_put_usize(census.reference_blobs, offset);
        d_put(census.reference_blobs, ",\"bytes\":"); d_put_usize(census.reference_blobs, text.byte_length(line)); d_put_byte(census.reference_blobs, 125);
    }
    d_put(output, "null,\"reference_sha256\":"); sh39_host_json(output, digest);
}

unsafe void sh39_audit_refresh_error(text reason, text filename, ref Sh39AuditCensus census) {
    census.errors = census.errors + 1; io.error("dependency refresh "); io.error(reason); io.error(": "); io.error(filename); io.error("\n");
}

unsafe void sh39_audit_census(text root, ref Sh39AuditCensus census) {
    Sh39AuditMatcher matcher = sh39_audit_match_create(d_buffer_text(census.scripts)); ptr byte matcher_owner = reinterpret(ptr byte, &matcher); scope sh39_audit_match_destroy(matcher_owner);
    if !matcher.ok { sh39_audit_refresh_error("reference matcher construction failed", root, census); return; }
    DBuffer reference = d_buffer_create(8192); ptr byte reference_owner = reinterpret(ptr byte, &reference); scope d_buffer_destroy_owner(reference_owner);
    Sh39AuditPaths sorted = sh39_audit_sort_paths(d_buffer_text(census.sources)); scope memory.free(sorted.rows);
    if !sorted.ok { sh39_audit_refresh_error("reference source ordering failed", root, census); return; } usize source_index = 0;
    while source_index < sorted.count {
        text filename = sh39_audit_sorted_path(d_buffer_text(census.sources), sorted, source_index); source_index = source_index + 1;
        ptr byte data; usize length; status loaded = cli_coff_read_bounded_object(sh39_audit_path(root, filename), 16777216, out data, out length);
        if loaded.ok {
            scope memory.free(data); text source = text.from_utf8(data, length);
            DBuffer source_hash = d_buffer_create(65); ptr byte source_hash_owner = reinterpret(ptr byte, &source_hash); scope d_buffer_destroy_owner(source_hash_owner);
            census.files = census.files + 1; census.bytes = census.bytes + text.byte_length(source);
            if text.byte_length(source) > 16777216 || census.bytes > 268435456 || census.files > 32768 { sh39_audit_refresh_error("source census bound", filename, census); return; }
            usize cursor = 0; usize number = 0;
            while cursor < text.byte_length(source) {
                usize line_offset = cursor; text line = sh39_audit_line(source, cursor); number = number + 1; usize hit = 0; bool encoded = false;
                if !sh39_audit_match_line(matcher, line) { sh39_audit_refresh_error("reference matcher failed", filename, census); return; }
                while hit < matcher.hits {
                    usize index = read_usize(matcher.matched, hit * 8); hit = hit + 1;
                    text script = sh39_audit_slice(d_buffer_text(census.scripts), read_usize(matcher.scripts, index * 16), read_usize(matcher.scripts, index * 16 + 8));
                    bool referenced = sh39_audit_match_referenced(matcher, d_buffer_text(census.scripts), line, index);
                    if filename != script && referenced {
                        if !encoded {
                            if text.byte_length(line) > 1024 && source_hash.length == 0 { winmd_sha256_hex(data, length, source_hash); }
                            reference.length = 0; sh39_audit_reference(line, census, reference, filename, d_buffer_text(source_hash), line_offset); encoded = true;
                        }
                        d_put(census.usages, script); d_put_byte(census.usages, 0); d_put(census.usages, filename); d_put_byte(census.usages, 0);
                        d_put_usize(census.usages, number); d_put_byte(census.usages, 0); d_put(census.usages, d_buffer_text(reference)); d_put_byte(census.usages, 10);
                    }
                }
                if !census.usages.ok || !reference.ok || !census.reference_blobs.ok { sh39_audit_refresh_error("reference census bound", filename, census); return; }
            }
        } else {
            sh39_audit_refresh_error("unreadable or over-bound source", filename, census); return;
        }
    }
}

unsafe text sh39_audit_zero(text source, ref usize cursor) {
    usize start = cursor; while cursor < text.byte_length(source) && byte_at_or_zero(source, cursor) != 0 { cursor = cursor + 1; }
    text result = sh39_audit_slice(source, start, cursor - start); if cursor < text.byte_length(source) { cursor = cursor + 1; } return result;
}

unsafe void sh39_audit_usages(text filename, ref Sh39AuditCensus census, ref DBuffer report) {
    d_put_byte(report, 91); usize cursor = 0; usize count = 0; text usages = d_buffer_text(census.usages);
    while cursor < census.usages.length {
        text target = sh39_audit_zero(usages, cursor); text caller = sh39_audit_zero(usages, cursor); text number = sh39_audit_zero(usages, cursor); text line = sh39_audit_line(usages, cursor);
        if target == filename { if count != 0 { d_put_byte(report, 44); } d_put(report, "{\"source\":"); sh39_host_json(report, caller); d_put(report, ",\"line\":"); d_put(report, number);
            d_put(report, ",\"reference\":"); d_put(report, line); d_put(report, ",\"kind\":\"lexical-reference-not-execution-proof\"}"); count = count + 1; }
    } d_put_byte(report, 93);
}

unsafe void sh39_audit_calls(text source, bool imports, ref DBuffer report) {
    d_put_byte(report, 91); usize cursor = 0; usize number = 0; usize count = 0;
    while cursor < text.byte_length(source) {
        text line = sh39_audit_line(source, cursor); number = number + 1; usize offset = 0; while byte_at_or_zero(line, offset) == 32 || byte_at_or_zero(line, offset) == 9 { offset = offset + 1; }
        text trimmed = sh39_audit_slice(line, offset, text.byte_length(line) - offset);
        bool include = cli_has_prefix(trimmed, "import ") || cli_has_prefix(trimmed, "from ");
        if !imports { include = native_contains(line, "subprocess") || native_contains(line, "Popen") || native_contains(line, "python") || native_contains(line, "powershell") || native_contains(line, "ctypes") || native_contains(line, "Start-Process") || native_contains(line, "process.run") || native_contains(line, "urllib") || native_contains(line, "requests."); }
        if include { if count != 0 { d_put_byte(report, 44); } d_put(report, "{\"line\":"); d_put_usize(report, number); d_put(report, ",\"text\":"); sh39_host_json(report, line); d_put(report, ",\"kind\":\"lexical-unresolved\"}"); count = count + 1; }
    } d_put_byte(report, 93);
}

unsafe bool sh39_audit_manual(text row, ref DBuffer report) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(row, state, 123) { return false; }
    usize count = 0; while !state.failed {
        project_json_skip_space(row, state); if byte_at_or_zero(row, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(row, state); text name = sh39_audit_slice(row, key.start, key.length); if !project_json_take(row, state, 58) { return false; }
        text value; status read = sh39_audit_row(row, state, out value); if !read.ok { return false; }
        if name != "content_hash" && name != "sha256" && name != "observed_usages" && name != "host_calls" && name != "python_imports" {
            if count != 0 { d_put_byte(report, 44); } sh39_host_json(report, name); d_put_byte(report, 58); d_put(report, value); count = count + 1;
        }
        project_json_skip_space(row, state); if byte_at_or_zero(row, state.cursor) == 125 { break; } if !project_json_take(row, state, 44) { return false; }
    } return project_json_take(row, state, 125) && count != 0 && !state.failed;
}

unsafe i32 sh39_audit_refresh_command() {
    text root = ""; text output = ""; usize argument = 2;
    while argument < process.argument_count() { text value = process.argument(argument);
        if value == "--refresh" { }
        else if cli_has_prefix(value, "--root=") { if root != "" { return 64; } root = cli_remove_prefix(value, "--root="); }
        else if cli_has_prefix(value, "--output=") { if output != "" { return 64; } output = cli_remove_prefix(value, "--output="); }
        else { return 64; } argument = argument + 1;
    }
    if root == "" || output == "" { io.error("usage: openc tool audit --refresh --root=ROOT --output=NEW-INVENTORY.json\n"); return 64; }
    text inventory; status loaded = file.read_text(sh39_audit_path(root, "docs/sh39/dependency_inventory.json"), out inventory); if !loaded.ok { return 1; }
    text entries; status parsed = sh39_audit_entries(inventory, out entries); if !parsed.ok { return 1; }
    Sh39AuditCensus census = Sh39AuditCensus{scripts = d_buffer_create(1048576), sources = d_buffer_create(4194304), usages = d_buffer_create(16777216), reference_blobs = d_buffer_create(16777216), errors = 0, files = 0, bytes = 0};
    sh39_audit_collect(root, "", 0, census); if sh39_audit_repository_present(root) { sh39_audit_collect(root, "@repository/.github", 0, census); }
    sh39_audit_census(root, census);
    DBuffer report = d_buffer_create(16777216); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.dependencies.v1\",\"revision\":"); text revision = sh39_audit_raw(inventory, "revision"); if revision == "" { revision = "\"unspecified\""; } d_put(report, revision);
    d_put(report, ",\"scope\":\"Authored first-party scripts plus the enclosing repository .github scripts; lexical census includes CI YAML.\",\"exclusions\":"); text exclusions = sh39_audit_raw(inventory, "exclusions"); if exclusions == "" { exclusions = "[]"; } d_put(report, exclusions);
    text notes = sh39_audit_raw(inventory, "notes"); if notes != "" { d_put(report, ",\"notes\":"); d_put(report, notes); }
    text review = sh39_audit_raw(inventory, "manual_review"); if review != "" { d_put(report, ",\"manual_review\":"); d_put(report, review); }
    d_put(report, ",\"entries\":["); text previous = ""; usize count = 0; usize unknown = 0;
    while true {
        text filename = sh39_audit_next_path(d_buffer_text(census.scripts), previous); if filename == "" { break; } previous = filename;
        if count != 0 { d_put_byte(report, 44); } d_put_byte(report, 10); d_put_byte(report, 123); text row; usize matches;
        status found = sh39_audit_find(entries, filename, out row, out matches); if !found.ok { census.errors = census.errors + 1; break; }
        if matches == 1 { if !sh39_audit_manual(row, report) { census.errors = census.errors + 1; } }
        else { d_put(report, "\"path\":"); sh39_host_json(report, filename); d_put(report, ",\"classification\":\"CONVERT\",\"reason\":\"New first-party launcher requires explicit review; never automatically exempted.\",\"replacement\":\"REVIEW REQUIRED: implement native workflow and migrate callers.\",\"entrypoint\":true"); unknown = unknown + 1; }
        text source; status read = file.read_text(sh39_audit_path(root, filename), out source); if !read.ok { census.errors = census.errors + 1; break; }
        DBuffer digest = d_buffer_create(65); winmd_sha256_hex(sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &source))), text.byte_length(source), digest);
        d_put(report, ",\"content_hash\":\""); d_put_usize(report, sh39_audit_hash(source)); d_put(report, "\",\"sha256\":"); sh39_host_json(report, d_buffer_text(digest)); if !digest.ok || digest.length != 64 { census.errors = census.errors + 1; } d_buffer_destroy(digest);
        d_put(report, ",\"observed_usages\":"); sh39_audit_usages(filename, census, report); d_put(report, ",\"host_calls\":"); sh39_audit_calls(source, false, report);
        d_put(report, ",\"python_imports\":"); sh39_audit_calls(source, true, report); d_put_byte(report, 125); count = count + 1; if count > 4096 { census.errors = census.errors + 1; break; }
    }
    d_put(report, "],\"reference_blob_encoding\":\"source-byte-range-sha256.v1\",\"reference_blobs\":{"); d_put(report, d_buffer_text(census.reference_blobs));
    d_put(report, "},\"census\":{\"producer\":\"openc tool audit --refresh\",\"foreign_runtime_invoked\":false,\"source_files\":"); d_put_usize(report, census.files);
    d_put(report, ",\"source_bytes\":"); d_put_usize(report, census.bytes); d_put(report, ",\"scripts\":"); d_put_usize(report, count); d_put(report, ",\"new_review_required\":"); d_put_usize(report, unknown);
    d_put(report, ",\"errors\":"); d_put_usize(report, census.errors); d_put(report, ",\"reference_semantics\":\"lexical candidates, not proof of execution or automatic retirement\"}}\n");
    bool okay = census.errors == 0 && census.scripts.ok && census.sources.ok && census.usages.ok && census.reference_blobs.ok && report.ok;
    d_buffer_destroy(census.scripts); d_buffer_destroy(census.sources); d_buffer_destroy(census.usages); d_buffer_destroy(census.reference_blobs);
    if !okay { io.error("dependency refresh incomplete; inventory not written\n"); return 1; }
    status written = file.write_text(output, d_buffer_text(report)); if !written.ok { return 1; } if unknown != 0 { return 2; } return 0;
}
