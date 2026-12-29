import system.memory;
import system.text;

bool sh39_dependency_reviewed_class(text path, text classification) {
    if classification == "CONVERT" { return true; }
    if path == "build/build_windows.ps1" { return classification == "historical"; }
    if path == "build/clean_windows.ps1" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/__init__.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/__main__.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/backend_c.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/cli.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/commands.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/compiler.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/conformance.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/consteval.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/diagnostics.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/explain.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/flow.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/formatter.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/ir.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/lexer.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/lower.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/lsp.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/model.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/ownership.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/parser.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/project.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/semantic.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/source.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/symbols.py" { return classification == "historical"; }
    if path == "compiler/bootstrap/python/openc/typesys.py" { return classification == "historical"; }
    if path == "tests/python/test_bootstrap_source.py" { return classification == "historical"; }
    return false;
}

unsafe usize sh39_dependency_indent(text line) {
    usize index = 0; while byte_at_or_zero(line, index) == 32 { index = index + 1; } return index;
}

unsafe bool sh39_dependency_foreign_line(text line) {
    return cli_has_prefix(line, "python ") || cli_has_prefix(line, "python3 ") || cli_has_prefix(line, "py -") ||
        cli_has_prefix(line, "powershell ") || cli_has_prefix(line, "pwsh ") || cli_has_prefix(line, "cmd ") ||
        native_contains(line, " python ") || native_contains(line, "actions/setup-python@") ||
        native_contains(line, "sys.executable") || native_contains(line, "subprocess.") ||
        cli_has_prefix(line, "$") || cli_has_prefix(line, "if (") || cli_has_prefix(line, "foreach (") ||
        cli_has_prefix(line, "set ") || cli_has_prefix(line, "call ");
}

unsafe usize sh39_dependency_workflow(text root, text path, ref DBuffer report, ref DBuffer bindings, ref bool valid) {
    DBuffer source = sh39_library_read(sh39_audit_path(root, path), 131072);
    bool loaded = source.ok && sh39_library_hash_input(sh39_audit_path(root, path), 131072, bindings); valid = loaded && valid;
    d_put(report, "{\"path\":"); sh39_library_json(report, path); d_put(report, ",\"active_foreign_or_shell_calls\":[");
    usize cursor = 0; usize number = 0; usize run_indent = 0; bool in_run = false; usize calls = 0;
    while loaded && cursor < source.length {
        text line = sh39_audit_line(d_buffer_text(source), cursor); number = number + 1;
        usize indentation = sh39_dependency_indent(line); text trimmed = sh39_audit_slice(line, indentation, text.byte_length(line) - indentation);
        if trimmed == "" || cli_has_prefix(trimmed, "#") { continue; }
        if in_run && indentation <= run_indent { in_run = false; }
        bool run_start = cli_has_prefix(trimmed, "run:") || cli_has_prefix(trimmed, "- run:");
        text command = trimmed;
        if run_start {
            run_indent = indentation; in_run = true; usize offset = 4; if cli_has_prefix(trimmed, "- run:") { offset = 6; }
            while byte_at_or_zero(trimmed, offset) == 32 { offset = offset + 1; }
            command = sh39_audit_slice(trimmed, offset, text.byte_length(trimmed) - offset);
        }
        bool foreign = (in_run && sh39_dependency_foreign_line(command)) || native_contains(trimmed, "uses: actions/setup-python@");
        if foreign {
            if calls != 0 { d_put_byte(report, 44); } d_put(report, "{\"line\":"); d_put_usize(report, number);
            d_put(report, ",\"command\":"); sh39_library_json(report, command); d_put(report, ",\"kind\":\"active-run-or-runtime-setup-review-required\"}"); calls = calls + 1;
        }
    }
    d_put(report, "],\"calls\":"); d_put_usize(report, calls); d_put(report, ",\"loaded\":"); native_put_bool(report, loaded); d_put_byte(report, 125);
    d_buffer_destroy(source); return calls;
}

unsafe bool sh39_dependency_workflows(text root, ref DBuffer report, ref DBuffer bindings, ref usize count, ref usize calls) {
    Sh39AuditCensus census = Sh39AuditCensus{scripts = d_buffer_create(65536), sources = d_buffer_create(1048576), usages = d_buffer_create(1), reference_blobs = d_buffer_create(1), errors = 0, files = 0, bytes = 0};
    bool valid = sh39_audit_repository_present(root); if valid { sh39_audit_collect(root, "@repository/.github/workflows", 0, census); }
    d_put_byte(report, 91); text previous = "";
    while valid {
        text path = sh39_audit_next_path(d_buffer_text(census.sources), previous); if path == "" { break; } previous = path;
        if sh39_audit_suffix(path, ".yml") || sh39_audit_suffix(path, ".yaml") {
            if count != 0 { d_put_byte(report, 44); } calls = calls + sh39_dependency_workflow(root, path, report, bindings, valid); count = count + 1;
        }
    }
    d_put_byte(report, 93); valid = valid && census.errors == 0 && census.sources.ok && count != 0;
    d_buffer_destroy(census.scripts); d_buffer_destroy(census.sources); d_buffer_destroy(census.usages); d_buffer_destroy(census.reference_blobs); return valid && report.ok;
}

unsafe bool sh39_dependency_closure_gate(text compiler, text root, text output, ref DBuffer report) {
    bool review_contracts = sh39_dependency_reviewed_class("compiler/selfhost/lexer_parity.py", "CONVERT") &&
        sh39_dependency_reviewed_class("build/build_windows.ps1", "historical") &&
        !sh39_dependency_reviewed_class("compiler/selfhost/lexer_parity.py", "independentoracle") &&
        !sh39_dependency_reviewed_class("compiler/selfhost/sh28_offline_rule.ps1", "platformexternal") &&
        !sh39_dependency_reviewed_class("unreviewed-first-party.py", "historical");
    DBuffer digest = d_buffer_create(65); DBuffer before = d_buffer_create(2097152);
    DBuffer image = sh39_library_read(compiler, 20971520); usize bytes = image.length;
    bool admitted = image.ok && bytes > 0 && bytes < 20971520 && cli_workflow_sha256(compiler, digest) && digest.length == 64 && sh39_library_mkdir(output); d_buffer_destroy(image);
    text inventory_path = sh39_library_join(root, "docs/sh39/dependency_inventory.json"); DBuffer inventory = sh39_library_read(inventory_path, 8388608);
    bool parsed = inventory.ok && sh39_json_valid(d_buffer_text(inventory)) && sh39_library_field(d_buffer_text(inventory), "schema") == "openc.dependencies.v1";
    admitted = sh39_library_hash_input(inventory_path, 8388608, before) && parsed && admitted;
    DBuffer deferred = sh39_deferred_manifest(root);
    admitted = deferred.ok && sh39_library_hash_input(sh39_audit_path(root, sh39_deferred_manifest_path()), 65536, before) && admitted;
    DBuffer reviewed = sh39_tool_review_load(root);
    admitted = reviewed.ok && sh39_library_hash_input(sh39_audit_path(root, sh39_tool_review_path()), 524288, before) && admitted;
    DBuffer command = d_buffer_create(32768); text audit_path = sh39_library_join(output, "audit.json");
    sh39_host_quote(command, compiler); d_put(command, " tool audit"); sh39_library_arg(command, text.concat("--root=", root)); sh39_library_arg(command, text.concat("--output=", audit_path));
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = false; if admitted { ran = sh39_dependency_observe(command, root, 120000, captured); }
    DBuffer audit = sh39_library_read(audit_path, 65536); bool audit_valid = ran && audit.ok && sh39_json_valid(d_buffer_text(audit)) && sh39_library_field(d_buffer_text(audit), "schema") == "openc.dependency_audit.v2";
    d_put(report, "{\"schema\":\"openc.sh39.dependency_closure_gate.v2\",\"gate\":\"sh39-dependency-closure\",\"implementation_language\":\"OpenC\",\"partial\":false,\"foreign_runtime_invoked\":false,\"reused_legacy_report\":false,\"compiler_sha256\":"); sh39_library_json(report, d_buffer_text(digest));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, bytes); d_put(report, ",\"compiler_size_goal_met\":"); native_put_bool(report, bytes > 0 && bytes <= 12582912);
    d_put(report, ",\"audit_command\":"); sh39_library_json(report, d_buffer_text(command)); d_put(report, ",\"audit_measurement\":"); sh39_library_capture_json(report, captured);
    d_put(report, ",\"audit\":"); if audit_valid { d_put(report, d_buffer_text(audit)); } else { d_put(report, "null"); }
    d_put(report, ",\"remaining\":["); JsonState state = JsonState{cursor = 0, failed = false}; usize remaining = 0; usize invalid_classes = 0; usize rows = 0; usize deferred_count = 0; usize native_count = 0; usize historical_count = 0;
    text entries = sh39_library_raw(d_buffer_text(inventory), "entries");
    while parsed && !state.failed {
        text row = sh39_library_next(entries, state); if row == "" { break; } rows = rows + 1; if rows > 4096 { parsed = false; break; }
        text path = sh39_library_field(row, "path"); text classification = sh39_library_field(row, "classification");
        if !sh39_dependency_reviewed_class(path, classification) { invalid_classes = invalid_classes + 1; }
        if classification == "CONVERT" {
            if deferred.ok && sh39_deferred_script(d_buffer_text(deferred), path, sh39_library_field(row, "sha256")) { deferred_count = deferred_count + 1; continue; }
            usize disposition = sh39_tool_review_status(d_buffer_text(reviewed), path, sh39_library_field(row, "sha256"));
            if reviewed.ok && disposition == 1 { native_count = native_count + 1; continue; }
            if reviewed.ok && disposition == 2 { historical_count = historical_count + 1; continue; }
            if remaining != 0 { d_put_byte(report, 44); } d_put(report, "{\"path\":"); sh39_library_json(report, path);
            d_put(report, ",\"reason\":"); sh39_library_json(report, sh39_library_field(row, "reason")); d_put(report, ",\"replacement\":"); sh39_library_json(report, sh39_library_field(row, "replacement"));
            text migration = sh39_library_raw(row, "migration"); if migration != "" { d_put(report, ",\"migration\":"); d_put(report, migration); }
            d_put_byte(report, 125); remaining = remaining + 1;
        }
    }
    d_put_byte(report, 93);
    d_put(report, ",\"workflow_callsites\":"); usize workflows = 0; usize calls = 0;
    bool workflows_valid = sh39_dependency_workflows(root, report, before, workflows, calls);
    d_put(report, ",\"reviewed_mapping\":"); text review = sh39_library_raw(d_buffer_text(inventory), "manual_review"); if review == "" { d_put(report, "null"); } else { d_put(report, review); }
    bool immutable = sh39_library_hash(compiler, d_buffer_text(digest)); DBuffer after = d_buffer_create(2097152);
    immutable = sh39_library_hash_input(inventory_path, 8388608, after) && immutable;
    DBuffer deferred_after = sh39_deferred_manifest(root);
    immutable = deferred_after.ok && sh39_library_same(deferred, deferred_after) && sh39_library_hash_input(sh39_audit_path(root, sh39_deferred_manifest_path()), 65536, after) && immutable;
    DBuffer reviewed_after = sh39_tool_review_load(root);
    immutable = reviewed_after.ok && sh39_library_same(reviewed, reviewed_after) && sh39_library_hash_input(sh39_audit_path(root, sh39_tool_review_path()), 524288, after) && immutable;
    DBuffer ignored = d_buffer_create(1048576); usize after_workflows = 0; usize after_calls = 0;
    immutable = sh39_dependency_workflows(root, ignored, after, after_workflows, after_calls) && sh39_library_same(before, after) && immutable; d_buffer_destroy(ignored);
    bool integrity = review_contracts && admitted && parsed && !state.failed && rows != 0 && audit_valid && sh39_json_integer(d_buffer_text(audit), "errors") == 0 &&
        sh39_json_integer(d_buffer_text(audit), "inventory_rows") == rows && sh39_json_integer(d_buffer_text(audit), "scanned_files") == rows &&
        sh39_json_integer(d_buffer_text(audit), "convert_remaining") == remaining && sh39_json_integer(d_buffer_text(audit), "deferred_research_warnings") == deferred_count && deferred_count == 38 &&
        sh39_json_integer(d_buffer_text(audit), "native_replacements") == native_count && native_count == 173 && sh39_json_integer(d_buffer_text(audit), "retired_history_warnings") == historical_count && historical_count == 72 &&
        invalid_classes == 0 && workflows_valid && immutable;
    bool complete = integrity && remaining == 0 && calls == 0 && captured.exit_code == 0 && sh39_library_field(d_buffer_text(audit), "status") == "PASS" && report.ok;
    d_put(report, ",\"inventory_rows\":"); d_put_usize(report, rows); d_put(report, ",\"convert_remaining\":"); d_put_usize(report, remaining); d_put(report, ",\"invalid_classifications\":"); d_put_usize(report, invalid_classes);
    d_put(report, ",\"workflow_files\":"); d_put_usize(report, workflows); d_put(report, ",\"active_foreign_or_shell_calls\":"); d_put_usize(report, calls);
    d_put(report, ",\"native_replacements\":"); d_put_usize(report, native_count); d_put(report, ",\"retired_history_warnings\":"); d_put_usize(report, historical_count);
    d_put(report, ",\"history_is_not_pass\":true,\"original_classifications_preserved\":true,\"maintained_review_sha256\":"); sh39_library_json(report, sh39_tool_review_sha256());
    d_put(report, ",\"deferred_research_warnings\":"); d_put_usize(report, deferred_count); d_put(report, ",\"deferred_research_is_not_pass\":true,\"deferred_research\":");
    if deferred.ok { d_put(report, d_buffer_text(deferred)); } else { d_put(report, "null"); }
    d_put(report, ",\"audit_integrity_pass\":"); native_put_bool(report, integrity); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"callsite_scan_limitations\":\"Lexical current YAML run/setup candidates, not a dynamic shell or Python dependency proof. Unreviewed non-CONVERT classifications fail closed; retained first-party verifiers cannot become oracles.\",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report);
    d_buffer_destroy(reviewed_after); d_buffer_destroy(reviewed); d_buffer_destroy(deferred_after); d_buffer_destroy(deferred); d_buffer_destroy(after); d_buffer_destroy(inventory); d_buffer_destroy(audit); d_buffer_destroy(command); d_buffer_destroy(before); d_buffer_destroy(digest); return complete && written;
}
