import system.text;
import system.io;

unsafe void cd_retained_case(ref Sh39ReferenceGate gate, text name, bool passed) {
    io.print("diagnostic evidence: "); io.println(name);
    sh39_gate_case(gate, text.concat("diagnostic-evidence:", name), passed);
}

unsafe void cd_retained_stream_tests(ref Sh39ReferenceGate gate) {
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    context.catalog = cd_parse(context, cd_read(context, sh39_reference_path(gate.root, "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json")));
    text warning = "warning[OPENC-STMT-UNREACHABLE-001] source=1 byte=17 length=8 line=1 column=18 path=original.p\n";
    text wire = "user-before\nerror[SH28-CHECK]: rejected\nerror[SH28-ACCEPTANCE]: functions count=1\nerror[OPENC-SAFE-INIT-001] source=0 byte=1 length=1\nuser-after\n";
    cd_retained_case(gate, "test_diagnostic_lines_are_removed_but_program_stderr_survives", cd_program_stderr(context, wire) == "user-before\nuser-after\n");
    cd_retained_case(gate, "test_compiler_warning_stream_is_separate_from_user_stderr_and_errors",
        cd_program_stderr(context, cd_join(context, cd_join(context, "user-before\n", warning), "user-after\n")) == "user-before\nuser-after\n" &&
        cd_program_stderr(context, cd_join(context, "\n", warning)) == "" && cd_program_stderr(context, "user-before\n\nuser-after\n") == "user-before\n\nuser-after\n" &&
        cd_script_phase(context, warning, 0, false) == "completed" && cd_len(cd_script_diagnostics(context, warning)) == 0);
    wire = "user-before\nerror[OPENC-SAFE-INIT-001] source=1 byte=3 length=5 line=1 column=4 path=original.p\n  | return value;\n  |    ^~~~~ phase=3\nuser-after\n";
    ptr Sh39CDNode item = cd_at(cd_script_diagnostics(context, wire), 0);
    cd_retained_case(gate, "test_source_excerpts_are_diagnostics_not_program_stderr", cd_program_stderr(context, wire) == "user-before\nuser-after\n" &&
        cd_s(item, "phase") == "flow" && cd_uint(cd_get(item, "byte")) == 3 && cd_s(item, "path") == "original.p");
    wire = "error[SH28-RUNTIME]: operation failed: bounds.check source=1 byte=4 length=1 line=1 column=5 path=original.p\n  | fail();\n  |     ^\ncalled from source=1 byte=8 length=3 line=2 column=1 path=original.p\n  | main();\n  | ^~~\ncalled from\nC:/folder with spaces/script.p:3:7: source=0 cell=true byte=9 length=2 line=3 column=7\n  | main();\n  |       ^~\nuser-error\n";
    cd_retained_case(gate, "test_runtime_source_and_cell_call_frames_are_diagnostics", cd_program_stderr(context, wire) == "user-error\n");
    wire = "error[SH28-RUNTIME]: operation failed\r\nC:/script.p:1:1: source=0 cell=true byte=0 length=1 line=1 column=1\r\n  | fail();\r\n  | ^\r\n";
    warning = "\nwarning[OPENC-STMT-UNREACHABLE-001] source=1 byte=2 length=1 line=1 column=3 path=a.p\n  | i32 main() { return 0; }\n  |   ^\n";
    cd_retained_case(gate, "test_mapped_cell_location_and_warning_excerpt_are_diagnostics", cd_program_stderr(context, wire) == "" && cd_program_stderr(context, warning) == "");
    text user = "  | user text\n  | ^~~\ncalled from\nuser stack\ncalled from source=1 byte=invalid length=2 line=1 column=1 path=a.p\n";
    cd_retained_case(gate, "test_orphan_or_malformed_diagnostic_like_user_lines_survive", cd_program_stderr(context, user) == user &&
        cd_program_stderr(context, "error[SH28-RUNTIME]: failure\n  | user text\nuser-error\n") == "  | user text\nuser-error\n");
    wire = "error[OPENC-SAFE-INIT-001] source=1 byte=3 length=5 line=1 column=4 path=a.p\n  | io.error(\"phase=6 source=9 byte=800 path=forged.p\");\n  |    ^~~~~ phase=3\n";
    item = cd_at(cd_script_diagnostics(context, wire), 0);
    cd_retained_case(gate, "test_excerpt_text_cannot_override_diagnostic_metadata", cd_uint(cd_get(item, "source")) == 1 && cd_uint(cd_get(item, "byte")) == 3 && cd_s(item, "phase") == "flow" && cd_s(item, "path") == "a.p");
    wire = "error[SH28-ACCEPTANCE]: category=calls reason=argument_type\nhelp: use a compatible overload source=1 byte=134 length=23 line=6 column=11 path=original.p\n  | close(open(out handle));\n  |           ^~~~~~~~~~~~~~~~~~~~~~~\nuser-error\n";
    item = cd_at(cd_script_diagnostics(context, wire), 0);
    cd_retained_case(gate, "test_acceptance_help_carries_the_same_source_span", cd_program_stderr(context, wire) == "user-error\n" && cd_s(item, "category") == "calls" &&
        cd_s(item, "reason") == "argument_type" && cd_uint(cd_get(item, "byte")) == 134 && cd_uint(cd_get(item, "length")) == 23 && cd_s(item, "path") == "original.p");
    user = "help: user instructions\n  | user text\n";
    cd_retained_case(gate, "test_unstructured_user_help_survives_a_diagnostic", cd_program_stderr(context, user) == user && cd_program_stderr(context, cd_join(context, "error[SH28-CHECK]: rejected\n", user)) == user);
    user = "  | user text\n  | ^~~\n";
    cd_retained_case(gate, "test_excerpt_pair_requires_a_source_bound_diagnostic", cd_program_stderr(context, cd_join(context, "error[SH28-CHECK]: rejected\n", user)) == user &&
        cd_program_stderr(context, cd_join(context, "error[OPENC-SAFE-INIT-001] source=1 byte=3 length=5\n", user)) == user);
    ptr Sh39CDNode allowed = cd_arr(context); cd_push(context, allowed, "OPENC-STMT-UNREACHABLE-001");
    warning = "warning[OPENC-STMT-UNREACHABLE-001] source=1 byte=2 length=1 line=1 column=3 path=a.p\n  | return 0;\n  |   ^\n";
    cd_retained_case(gate, "test_allowed_warning_filter_preserves_errors_and_user_output", cd_expected_warnings_only(context, warning, allowed) && cd_expected_warnings_only(context, "", allowed) &&
        !cd_expected_warnings_only(context, cd_join(context, warning, "user-error\n"), allowed) && !cd_expected_warnings_only(context, "warning[OPENC-STMT-OTHER-001] source=1 byte=2 length=1\n", allowed) &&
        !cd_expected_warnings_only(context, "error[SH28-RUNTIME]: failure\n", allowed));
    text[3] prefixes = {"", "\n", "\r\n"}; text[3] suffixes = {"", " user message\n", "\n  | user text\n  | ^~~\n"};
    bool preserved = true; usize prefix_index = 0;
    while prefix_index < 3 {
        usize suffix_index = 0;
        while suffix_index < 3 {
            wire = cd_join(context, cd_join(context, prefixes[prefix_index], "warning[OPENC-STMT-UNREACHABLE-001]"), suffixes[suffix_index]);
            preserved = cd_program_stderr(context, wire) == wire && !cd_expected_warnings_only(context, wire, allowed) && preserved; suffix_index = suffix_index + 1;
        }
        prefix_index = prefix_index + 1;
    }
    cd_retained_case(gate, "test_unlocated_warning_shaped_user_stderr_is_never_consumed", preserved);
    text[9] locations = {"byte=2 length=1", "source=1", "source=1 byte=2", "source=1 length=1", "source=1 byte=-2 length=1", "source=1 byte=2 length=1garbage",
        "source=1 byte=2 length=1 line=0 column=3", "source=1 byte=2 length=1 line=1 column=0", "source=1 byte=18446744073709551615 length=1"};
    preserved = true; usize index = 0;
    while index < 9 {
        wire = cd_join(context, cd_join(context, "warning[OPENC-STMT-UNREACHABLE-001] ", locations[index]), "\n");
        preserved = cd_program_stderr(context, wire) == wire && !cd_expected_warnings_only(context, wire, allowed) && preserved; index = index + 1;
    }
    cd_retained_case(gate, "test_partial_or_malformed_warning_locations_are_not_diagnostics", preserved);
    wire = "warning[OPENC-STMT-UNREACHABLE-001] source=C:/folder with spaces/main.p byte=26 length=9\n";
    cd_retained_case(gate, "test_native_source_path_warning_span_is_located", cd_program_stderr(context, wire) == "" && cd_expected_warnings_only(context, wire, allowed));
    wire = "\r\nwarning[OPENC-STMT-UNREACHABLE-001]\r\nC:/script.p:2:7: source=0 cell=true byte=6 length=3 line=2 column=7\r\n  | return 0;\r\n  |       ^~~\r\n";
    text malformed = "\r\nwarning[OPENC-STMT-UNREACHABLE-001]\r\nC:/script.p:2:7: source=0 cell=true byte=invalid length=3 line=2 column=7\r\n  | return 0;\r\n  |       ^~~\r\n";
    cd_retained_case(gate, "test_warning_location_can_be_a_continuation_record", cd_program_stderr(context, wire) == "" && cd_expected_warnings_only(context, wire, allowed) &&
        cd_program_stderr(context, malformed) == malformed && !cd_expected_warnings_only(context, malformed, allowed));
    user = "warning[OPENC-STMT-UNREACHABLE-001] user message\n";
    warning = "warning[OPENC-STMT-UNREACHABLE-001] source=1 byte=2 length=1 line=1 column=3 path=a.p\n";
    cd_retained_case(gate, "test_unlocated_warning_survives_adjacent_located_warning", cd_program_stderr(context, cd_join(context, user, warning)) == user &&
        cd_program_stderr(context, cd_join(context, warning, user)) == user && !cd_expected_warnings_only(context, cd_join(context, user, warning), allowed) &&
        !cd_expected_warnings_only(context, cd_join(context, warning, user), allowed));
    ptr Sh39CDNode native = cd_parse(context, "[{\"rule\":\"OPENC-STMT-UNREACHABLE-001\",\"phase\":\"flow\",\"source_key\":\"a.p\",\"byte\":17,\"length\":8,\"line\":1,\"column\":18}]");
    bool primary_ok = cd_s(cd_warning_comparison(context, native, native, "OPENC-STMT-UNREACHABLE-001"), "status") == "pass";
    bool wrong_primary = cd_s(cd_warning_comparison(context, native, native, "OPENC-FLOW-REACHABLE-001"), "status") == "fail";
    bool empty_primary = cd_s(cd_warning_comparison(context, cd_arr(context), cd_arr(context), "OPENC-STMT-UNREACHABLE-001"), "status") == "fail";
    cd_retained_case(gate, "test_warning_parity_cannot_hide_wrong_normative_primary_id", primary_ok && wrong_primary && empty_primary);
    cd_retained_case(gate, "test_module_rules_are_compile_rejections", cd_script_phase(context, "error[OPENC-MODULE-CYCLE-001]: cyclic module imports\n", 1, false) == "semantic-rejection");
    wire = "error[SH28-MODULE-SYNTAX]: C:/test folder/original.p rule=OPENC-SYNTAX-TOP-DECL-001 byte=0 length=8 line=1 column=1\n";
    item = cd_at(cd_script_diagnostics(context, wire), 0);
    cd_retained_case(gate, "test_module_syntax_wire_preserves_rule_path_and_span", cd_script_phase(context, wire, 1, false) == "syntax-rejection" && cd_s(item, "rule") == "OPENC-SYNTAX-TOP-DECL-001" && cd_s(item, "path") == "C:/test folder/original.p" && cd_uint(cd_get(item, "length")) == 8);
    item = cd_at(cd_script_diagnostics(context, "error[OPENC-SAFE-INIT-001] source=1 byte=3 length=1 line=1 column=4 path=C:/test folder/original.p phase=3\n"), 0);
    cd_retained_case(gate, "test_imported_flow_path_does_not_absorb_later_wire_fields", cd_s(item, "path") == "C:/test folder/original.p");
    cd_retained_case(gate, "test_module_acceptance_is_a_semantic_rejection", cd_script_phase(context, "error[SH28-MODULE-CHECK]: original.p\nerror[SH28-ACCEPTANCE]: category=calls reason=arity source=1 byte=52 length=6 line=1 column=53 path=original.p\n", 1, false) == "semantic-rejection");
    sh39_gate_assert(gate, "diagnostic-stream-arena-valid", context.ok); cd_destroy(reinterpret(ptr byte, &context));
}

unsafe void cd_retained_ir_tests(ref Sh39ReferenceGate gate) {
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    ptr Sh39CDNode ir = cd_parse(context, "{\"entry_module\":\"app\",\"entry_function\":\"main\",\"modules\":[{\"functions\":[{\"name\":\"app.main\",\"blocks\":[{\"instructions\":[{\"opcode\":\"call\",\"text\":\"app.helper\"}]}]},{\"name\":\"app.helper\",\"blocks\":[{\"instructions\":[{\"opcode\":\"call\",\"text\":\"system.text.length\"},{\"opcode\":\"call\",\"text\":\"app.main\"}]}]},{\"name\":\"app.dead\",\"blocks\":[{\"instructions\":[{\"opcode\":\"target.fault\",\"text\":\"\"}]}]},{\"name\":\"system.file.read_text\",\"blocks\":[{\"instructions\":[{\"opcode\":\"call\",\"text\":\"system.file.read_all\"}]}]}]}]}");
    ptr Sh39CDNode result = cd_ir_entry_evidence(context, ir);
    cd_retained_case(gate, "test_uncalled_library_and_dead_helper_cannot_supply_entry_coverage", context.ok && cd_equal(cd_get(result, "functions"), cd_parse(context, "[\"app.helper\",\"app.main\"]")) &&
        cd_has(cd_get(result, "calls"), "system.text.length") && !cd_has(cd_get(result, "calls"), "system.file.read_all") && !cd_has(cd_get(result, "opcodes"), "target.fault") && cd_s(result, "dynamic_hits") == "unknown");
    ir = cd_parse(context, "{\"entry_module\":\"app\",\"entry_function\":\"main\",\"modules\":[{\"functions\":[{\"name\":\"app.main\",\"blocks\":[{\"instructions\":[{\"opcode\":\"scope.register\",\"text\":\"app.close\"}]}]},{\"name\":\"app.close\",\"blocks\":[{\"instructions\":[{\"opcode\":\"call\",\"text\":\"system.io.print\"}]}]},{\"name\":\"app.close\",\"blocks\":[{\"instructions\":[{\"opcode\":\"call\",\"text\":\"system.io.error\"}]}]}]}]}");
    result = cd_ir_entry_evidence(context, ir);
    cd_retained_case(gate, "test_cleanup_calls_and_overload_candidates_are_retained", context.ok && cd_equal(cd_get(result, "calls"), cd_parse(context, "[\"app.close\",\"system.io.error\",\"system.io.print\"]")));
    cd_destroy(reinterpret(ptr byte, &context));
}
