import system.text;

usize cd_occurrences(text source, text needle) {
    if needle == "" { return 0; } usize offset = 0; usize count = 0;
    while offset <= text.byte_length(source) {
        usize found = cd_find(source, needle, offset); if found == ~cast(usize, 0) { break; }
        count = count + 1; offset = found + text.byte_length(needle);
    }
    return count;
}

unsafe ptr Sh39CDNode cd_run_session(ref Sh39ReferenceGate gate, ref Sh39CD context, ptr Sh39CDNode fixture) {
    text id = cd_join(context, "session/", cd_s(fixture, "id")); text directory = cd_case_directory(context, id);
    bool fresh = sh39_links_attributes(directory) == 4294967295 && cli_release_ensure_directory(directory);
    ptr Sh39CDNode row = cd_obj(context); cd_puts(context, row, "id", id); cd_puts(context, row, "origin", "session"); cd_set(context, row, "expected", fixture); cd_set(context, row, "reasons", cd_arr(context));
    DBuffer command = d_buffer_create(32768); cd_compiler_command(command, gate.compiler, "repl", "");
    Sh39Capture captured = sh39_capture_create(4194304); bool observed = false;
    if fresh { observed = cd_observe(gate, cd_join(context, id, ":repl"), command, directory, cd_s(fixture, "input"), 10000, false, captured); }
    usize code = 0; if cd_get(fixture, "code") != null { if !cd_return_bits(cd_s(fixture, "code"), code) { context.ok = false; } }
    if !observed || cast(usize, reinterpret(u32, captured.exit_code)) != code { cd_case_reason(context, row, "repl-exit-or-timeout"); }
    text stdout = d_buffer_text(captured.output); text stderr = d_buffer_text(captured.errors);
    if stdout != cd_s(fixture, "stdout") { cd_case_reason(context, row, "repl-output-differs"); }
    ptr Sh39CDNode declared = cd_get(fixture, "diagnostics"); ptr Sh39CDNode diagnostic = null; if declared != null { diagnostic = (*declared).child; }
    while diagnostic != null {
        text marker = cd_join(context, cd_join(context, "error[", (*diagnostic).key), "]");
        if cd_occurrences(stderr, marker) != cd_uint(diagnostic) { cd_case_reason(context, row, cd_join(context, "diagnostic-count:", (*diagnostic).key)); }
        diagnostic = (*diagnostic).next;
    }
    bool allow_acceptance = cd_get(declared, "SH28-CHECK") != null || cd_get(declared, "SH28-SYNTAX") != null; usize offset = 0;
    while offset < text.byte_length(stderr) {
        text rule = cd_header_rule(context, cd_line(context, stderr, offset), false); offset = cd_line_end(stderr, offset);
        if starts_with_ascii(rule, 0, "SH28-") && cd_get(declared, rule) == null && !(allow_acceptance && rule == "SH28-ACCEPTANCE") {
            cd_case_reason(context, row, "unexpected-repl-diagnostic");
        }
    }
    if cd_len(declared) == 0 && stderr != "" { cd_case_reason(context, row, "unexpected-repl-stderr"); }
    if cd_s(fixture, "rule") != "" && !native_contains(stderr, cd_s(fixture, "rule")) { cd_case_reason(context, row, cd_join(context, "missing-repl-rule:", cd_s(fixture, "rule"))); }
    cd_set(context, row, "effects", cd_effects(context, directory));
    text status_value = "pass"; if cd_len(cd_get(row, "reasons")) != 0 { status_value = "fail"; } cd_puts(context, row, "status", status_value);
    d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &captured)); return row;
}
