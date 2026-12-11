"""Regression checks for false passes and lost shared-checker diagnostics."""
import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "compiler/selfhost"))
spec = importlib.util.spec_from_file_location("differential", ROOT / "compiler/selfhost/verify_sh28_core_differential.py")
runner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(runner)


def record(stdout=b"", stderr=b"", code=1):
    return {"stdout": runner.raw(stdout), "stderr": runner.raw(stderr), "code": code, "timed_out": False}


def locate(items):
    for item in items:
        if "byte" in item:
            item.update(source_key="fixture/main.p", line=1, column=item["byte"] + 1)
    return items


class DiagnosticEvidence(unittest.TestCase):
    def test_native_flow_and_vm_original_span_agree(self):
        native = locate(runner.native_diagnostics(record(b"ERROR 0 flow OPENC-SAFE-INIT-001 0 0 90 5\n")))
        vm = locate(runner.script_diagnostics(record(stderr=b"error[SH28-CHECK]: rejected\nerror[OPENC-SAFE-INIT-001] source=0 cell=true byte=90 length=5 line=1 column=91 phase=3\n")))
        result = runner.diagnostic_comparison(native, vm, "OPENC-SAFE-INIT-001")
        self.assertEqual(result["status"], "pass")
        self.assertEqual(result["core_rule_identity"], "direct-match")

    def test_native_acceptance_reason_and_span_without_invented_rule(self):
        native = locate(runner.native_diagnostics(record(b"ACCEPTANCE_DETAIL calls arity 0 52 6\nACCEPTANCE_ERROR calls 0 1\n")))
        vm = locate(runner.script_diagnostics(record(stderr=b"error[SH28-ACCEPTANCE]: category=calls reason=arity source=0 cell=true byte=52 length=6 line=1 column=53\n")))
        result = runner.diagnostic_comparison(native, vm, "OPENC-CALL-ARGS-001")
        self.assertEqual(result["status"], "pass")
        self.assertFalse(result["native_primary_matches_contract"])
        self.assertNotIn("rule", vm[0])

    def test_explicit_public_carrier_matches_the_shared_machine_event(self):
        native = locate(runner.native_diagnostics(record(b"ACCEPTANCE_DETAIL calls unknown_function 0 52 6\nACCEPTANCE_ERROR calls 0 1\n")))
        wire = (b"error[OPENC-NAME-UNKNOWN-001]: unknown function: 'absent' (calls/unknown_function) "
                b"source=1 byte=52 length=6 line=1 column=53 path=original.p\n")
        vm = locate(runner.script_diagnostics(record(stderr=wire)))
        result = runner.diagnostic_comparison(native, vm, "")
        self.assertEqual(result['status'], 'pass')
        self.assertEqual(vm[0]['explicit_carrier'], 'calls/unknown_function')
        self.assertEqual(vm[0]['public_rule'], 'OPENC-NAME-UNKNOWN-001')
        self.assertNotIn('rule', vm[0])

    def test_old_public_rule_without_explicit_carrier_cannot_match_machine_event(self):
        native = locate(runner.native_diagnostics(record(b"ACCEPTANCE_DETAIL calls unknown_function 0 52 6\n")))
        wire = (b"error[OPENC-NAME-UNKNOWN-001]: unknown function: 'absent' "
                b"source=1 byte=52 length=6 line=1 column=53 path=original.p\n")
        vm = locate(runner.script_diagnostics(record(stderr=wire)))
        self.assertEqual(vm[0]['rule'], 'OPENC-NAME-UNKNOWN-001')
        self.assertEqual(runner.diagnostic_comparison(native, vm, "")['status'], 'fail')

    def test_mismatched_explicit_carrier_cannot_pass(self):
        native = locate(runner.native_diagnostics(record(b"ACCEPTANCE_DETAIL calls unknown_function 0 52 6\n")))
        for carrier in (b'calls/arity', b'locals/unknown_function'):
            wire = (b"error[OPENC-NAME-UNKNOWN-001]: unknown function: 'absent' (" + carrier +
                    b") source=1 byte=52 length=6 line=1 column=53 path=original.p\n")
            vm = locate(runner.script_diagnostics(record(stderr=wire)))
            self.assertEqual(runner.diagnostic_comparison(native, vm, "")['status'], 'fail')

    def test_public_and_machine_presentations_deduplicate_only_identical_carrier_and_span(self):
        machine = locate(runner.native_diagnostics(record(b"ACCEPTANCE_DETAIL calls unknown_function 0 52 6\n")))[0]
        wire = (b"error[OPENC-NAME-UNKNOWN-001]: unknown function: 'absent' (calls/unknown_function) "
                b"source=1 byte=52 length=6 line=1 column=53 path=original.p\n")
        public = locate(runner.script_diagnostics(record(stderr=wire)))[0]
        result = runner.diagnostic_comparison([machine, public], [public], "")
        self.assertEqual(result['status'], 'pass')
        self.assertEqual(len(result['native']), 2)
        self.assertEqual(result['native_duplicate_span_count'], 1)
        for changed in (dict(public, reason='arity'), dict(public, byte=51),
                        dict(public, length=5), dict(public, source_key='other.p')):
            self.assertEqual(runner.diagnostic_comparison([machine, changed], [public], "")['status'], 'fail')

    def test_carrier_in_quoted_name_is_not_protocol_metadata(self):
        native = locate(runner.native_diagnostics(record(b"ACCEPTANCE_DETAIL calls unknown_function 0 52 6\n")))
        wire = (b"error[OPENC-NAME-UNKNOWN-001]: unknown function: '(calls/unknown_function)' "
                b"source=1 byte=52 length=6 line=1 column=53 path=original.p\n")
        vm = locate(runner.script_diagnostics(record(stderr=wire)))
        self.assertIn('rule', vm[0])
        self.assertEqual(runner.diagnostic_comparison(native, vm, "")['status'], 'fail')

    def test_count_only_rejection_cannot_prove_required_spans(self):
        native = runner.native_diagnostics(record(b"ACCEPTANCE_ERROR locals 0 1\n"))
        vm = runner.script_diagnostics(record(stderr=b"error[SH28-ACCEPTANCE]: locals count=1\n"))
        comparison = runner.diagnostic_comparison(native, vm, "")
        self.assertEqual(comparison["status"], "unproven")
        self.assertIn("native:missing-detail-spans:locals", comparison["gaps"])
        self.assertIn("script:missing-detail-spans:locals", comparison["gaps"])

    def test_unknown_wire_rule_phase_is_reported_without_catalog_invention(self):
        item = dict(rule="OPENC-NONCATALOG-PROBE-001", source_key="a.p", byte=3,
                    length=1, line=1, column=4, phase="unknown")
        result = runner.diagnostic_comparison([item], [item], "")
        self.assertEqual(result["status"], "fail")
        self.assertIn("native:unknown-phase:OPENC-NONCATALOG-PROBE-001", result["gaps"])

    def test_parser_phase_requires_matching_same_binary_source_rule_and_span(self):
        wire = record(b"OPENC-PARSE-OBSERVATION 1\r\nERROR OPENC-STATUS-FIELD-001 31 2 1 32\r\n", code=0)
        parser = runner.native_diagnostics(wire)
        parser[0]["source_key"] = "original.p"
        native = [dict(parser[0], phase="unknown")]
        native[0].pop("phase_basis")
        runner.apply_parser_phase_evidence(native, [dict(parser[0], byte=30)])
        self.assertEqual(native[0]["phase"], "unknown")
        runner.apply_parser_phase_evidence(native, [dict(parser[0], source_key="other.p")])
        self.assertEqual(native[0]["phase"], "unknown")
        runner.apply_parser_phase_evidence(native, parser)
        self.assertEqual(native[0]["phase"], "syntax")
        self.assertEqual(native[0]["phase_basis"], "same-binary-parser-observation")
        vm = runner.script_diagnostics(record(stderr=b"error[SH28-MODULE-SYNTAX]: original.p rule=OPENC-STATUS-FIELD-001 byte=31 length=2 line=1 column=32\n"))
        vm[0]["source_key"] = "original.p"
        self.assertEqual(runner.diagnostic_comparison(native, vm, "OPENC-STATUS-FIELD-001")["status"], "pass")
        self.assertNotIn("OPENC-STATUS-FIELD-001", runner.DIAGNOSTIC_PHASES)

    def test_six_field_record_is_not_a_parser_record_without_protocol_header(self):
        self.assertEqual(runner.native_diagnostics(record(b"ERROR OPENC-STATUS-FIELD-001 31 2 1 32\n")), [])
        self.assertEqual(runner.native_diagnostics(record(b"ERROR\n")), [])

    def test_missing_checker_detail_does_not_pass_due_to_other_flow_errors(self):
        native = locate(runner.native_diagnostics(record(b"ACCEPTANCE_ERROR locals 0 1\nERROR 0 ownership OPENC-OWN-EXIT-001 0 0 51 29\n")))
        vm = locate(runner.script_diagnostics(record(stderr=b"error[OPENC-OWN-EXIT-001] source=0 byte=51 length=29 phase=4\n")))
        self.assertEqual(runner.diagnostic_comparison(native, vm, "")["status"], "fail")

    def test_wrong_source_identity_cannot_pass(self):
        item = dict(rule="OPENC-SAFE-INIT-001", source_key="a.p", byte=3, length=1, line=1, column=4, phase="flow")
        other = dict(item, source_key="b.p")
        self.assertEqual(runner.diagnostic_comparison([item], [other], "")["status"], "fail")

    def test_adapter_cycle_diagnostic_requires_matching_native_evidence(self):
        item = dict(rule="OPENC-MODULE-CYCLE-001", source_key="a.p", byte=0,
                    length=40, line=1, column=1, phase="name")
        second = dict(item, source_key="b.p", length=36)
        adapter = dict(item, source_key="adapter.p", length=18)
        self.assertEqual(runner.diagnostic_comparison([item, second], [adapter, item, second], item["rule"])["status"], "fail")
        self.assertEqual(runner.diagnostic_comparison([adapter, item, second], [adapter, item, second], item["rule"])["status"], "pass")
        self.assertEqual(runner.diagnostic_comparison([adapter, item, second], [adapter, dict(item, length=39), second], item["rule"])["status"], "fail")

    def test_generated_position_cannot_stand_in_for_original_source(self):
        item = dict(rule="OPENC-SAFE-INIT-001", source_key="a.p", byte=3, length=1, line=1, column=4, phase="flow")
        self.assertEqual(runner.diagnostic_comparison([item], [dict(item, generated=True)], "")["status"], "fail")

    def test_cycle_stub_normalization_retains_raw_mismatch_and_requires_canonical_parity(self):
        with tempfile.TemporaryDirectory() as directory:
            adapter = Path(directory) / "script.p"
            content = b"import system.io;\n"
            adapter.write_bytes(content)
            original = dict(rule="OPENC-MODULE-CYCLE-001", phase="name", source_key="a.p",
                            byte=0, length=40, line=1, column=1)
            generated = dict(original, source_key=adapter.resolve().as_posix(), length=len(content))
            compare = lambda canonical, native, script: runner.module_cycle_comparison(
                canonical, native, script, adapter, content, original["rule"])
            result, evidence = compare([original], [original], [generated, original])
            self.assertEqual(result["status"], "pass")
            self.assertEqual(evidence["raw_comparison"]["status"], "fail")
            self.assertEqual(evidence["generated_records"]["script"], [generated])
            for bad in (dict(generated, byte=1), dict(generated, length=17),
                        dict(generated, rule="OPENC-NAME-LOOKUP-001"), dict(generated, phase="flow")):
                self.assertEqual(compare([original], [original], [bad, original])[0]["status"], "fail")
            self.assertEqual(compare([original], [dict(original, length=39)],
                                     [generated, dict(original, length=39)])[0]["status"], "fail")
            self.assertEqual(compare([original], [original], [generated])[0]["status"], "fail")
            self.assertEqual(compare([original], [original], [generated, dict(original, generated=True)])[0]["status"], "fail")
            self.assertEqual(runner.module_cycle_comparison([original], [original], [generated, original],
                adapter, b"import system.io;\n// changed", original["rule"])[0]["status"], "fail")

    def test_extra_generated_error_is_not_silently_discarded(self):
        item = dict(rule="OPENC-SAFE-INIT-001", source_key="a.p", byte=3, length=1, line=1, column=4, phase="flow")
        self.assertEqual(runner.diagnostic_comparison([item], [item, dict(item, generated=True)], "")["status"], "fail")

    def test_changed_reason_cannot_pass(self):
        item = dict(category="calls", reason="arity", source_key="a.p", byte=3, length=1, line=1, column=4)
        self.assertEqual(runner.diagnostic_comparison([item], [dict(item, reason="argument_type")], "")["status"], "fail")

    def test_parser_primary_contract_does_not_require_same_recovery_cascade(self):
        item = dict(rule="OPENC-SYNTAX-BRACES-001", source_key="a.p", byte=3, length=1, line=1, column=4, phase="syntax")
        result = runner.diagnostic_comparison([item, dict(item, byte=8, length=0, column=9)], [item], item["rule"])
        self.assertEqual(result["status"], "pass")
        self.assertFalse(result["all_unique_records_parity"])
        self.assertEqual(result["comparison_contract"], "primary-parser-identity-and-span")

    def test_duplicate_shared_details_remain_visible_without_changing_identity(self):
        item = dict(category="calls", reason="arity", source_key="a.p", byte=3, length=1, line=1, column=4)
        result = runner.diagnostic_comparison([item], [item, item], "")
        self.assertEqual(result["status"], "pass")
        self.assertEqual(result["script_duplicate_span_count"], 1)

    def test_hyphenated_reason_is_preserved_and_reachability_counts_under_functions(self):
        native = locate(runner.native_diagnostics(record(b"ACCEPTANCE_DETAIL flow OPENC-STMT-UNREACHABLE-001 0 31 14\nACCEPTANCE_ERROR functions 0 1\n")))
        vm = locate(runner.script_diagnostics(record(stderr=b"error[SH28-ACCEPTANCE]: functions count=1\nerror[SH28-ACCEPTANCE]: category=flow reason=OPENC-STMT-UNREACHABLE-001 source=1 byte=31 length=14 line=1 column=32\n")))
        result = runner.diagnostic_comparison(native, vm, "OPENC-STMT-UNREACHABLE-001")
        self.assertEqual(result["status"], "pass")
        self.assertEqual(vm[1]["reason"], "OPENC-STMT-UNREACHABLE-001")
        self.assertNotIn("rule", vm[1])
        self.assertFalse(result["script_primary_matches_contract"])
        vm[1]["reason"] = "OPENC-STMT-OTHER-001"
        self.assertEqual(runner.diagnostic_comparison(native, vm, "")["status"], "fail")

    def test_different_primary_parser_rule_cannot_pass(self):
        item = dict(rule="OPENC-SYNTAX-BRACES-001", source_key="a.p", byte=3, length=1, line=1, column=4, phase="syntax")
        self.assertEqual(runner.diagnostic_comparison([item], [dict(item, rule="OPENC-SYNTAX-SEMICOLON-001")], "")["status"], "fail")

    def test_diagnostic_lines_are_removed_but_program_stderr_survives(self):
        wire = b"user-before\nerror[SH28-CHECK]: rejected\nerror[SH28-ACCEPTANCE]: functions count=1\nerror[OPENC-SAFE-INIT-001] source=0 byte=1 length=1\nuser-after\n"
        self.assertEqual(runner.DIAGNOSTIC.sub(b"", wire), b"user-before\nuser-after\n")

    def test_compiler_warning_stream_is_separate_from_user_stderr_and_errors(self):
        warning = b"warning[OPENC-STMT-UNREACHABLE-001] source=1 byte=17 length=8 line=1 column=18 path=original.p\n"
        self.assertEqual(runner.program_stderr(b"user-before\n" + warning + b"user-after\n"), b"user-before\nuser-after\n")
        self.assertEqual(runner.program_stderr(b"\n" + warning), b"")
        self.assertEqual(runner.program_stderr(b"user-before\n\nuser-after\n"), b"user-before\n\nuser-after\n")
        self.assertEqual(runner.script_phase(record(stderr=warning, code=0)), "completed")
        self.assertEqual(runner.script_diagnostics(record(stderr=warning)), [])

    def test_source_excerpts_are_diagnostics_not_program_stderr(self):
        wire = (b"user-before\nerror[OPENC-SAFE-INIT-001] source=1 byte=3 length=5 line=1 column=4 path=original.p\n"
                b"  | return value;\n  |    ^~~~~ phase=3\nuser-after\n")
        self.assertEqual(runner.program_stderr(wire), b"user-before\nuser-after\n")
        item = runner.script_diagnostics(record(stderr=wire))[0]
        self.assertEqual(item['phase'], 'flow')
        self.assertEqual(item['byte'], 3)
        self.assertEqual(item['path'], 'original.p')

    def test_runtime_source_and_cell_call_frames_are_diagnostics(self):
        wire = (b"error[SH28-RUNTIME]: operation failed: bounds.check source=1 byte=4 length=1 line=1 column=5 path=original.p\n"
                b"  | fail();\n  |     ^\n"
                b"called from source=1 byte=8 length=3 line=2 column=1 path=original.p\n"
                b"  | main();\n  | ^~~\n"
                b"called from\nC:/folder with spaces/script.p:3:7: source=0 cell=true byte=9 length=2 line=3 column=7\n"
                b"  | main();\n  |       ^~\nuser-error\n")
        self.assertEqual(runner.program_stderr(wire), b"user-error\n")

    def test_mapped_cell_location_and_warning_excerpt_are_diagnostics(self):
        wire = (b"error[SH28-RUNTIME]: operation failed\r\n"
                b"C:/script.p:1:1: source=0 cell=true byte=0 length=1 line=1 column=1\r\n"
                b"  | fail();\r\n  | ^\r\n")
        self.assertEqual(runner.program_stderr(wire), b"")
        warning = (b"\nwarning[OPENC-STMT-UNREACHABLE-001] source=1 byte=2 length=1 line=1 column=3 path=a.p\n"
                   b"  | i32 main() { return 0; }\n  |   ^\n")
        self.assertEqual(runner.program_stderr(warning), b"")

    def test_orphan_or_malformed_diagnostic_like_user_lines_survive(self):
        user = (b"  | user text\n  | ^~~\ncalled from\nuser stack\n"
                b"called from source=1 byte=invalid length=2 line=1 column=1 path=a.p\n")
        self.assertEqual(runner.program_stderr(user), user)
        self.assertEqual(runner.program_stderr(b"error[SH28-RUNTIME]: failure\n  | user text\nuser-error\n"),
                         b"  | user text\nuser-error\n")

    def test_excerpt_text_cannot_override_diagnostic_metadata(self):
        wire = (b"error[OPENC-SAFE-INIT-001] source=1 byte=3 length=5 line=1 column=4 path=a.p\n"
                b"  | io.error(\"phase=6 source=9 byte=800 path=forged.p\");\n  |    ^~~~~ phase=3\n")
        item = runner.script_diagnostics(record(stderr=wire))[0]
        self.assertEqual((item['source'], item['byte'], item['phase'], item['path']), (1, 3, 'flow', 'a.p'))

    def test_acceptance_help_carries_the_same_source_span(self):
        wire = (b"error[SH28-ACCEPTANCE]: category=calls reason=argument_type\n"
                b"help: use a compatible overload source=1 byte=134 length=23 line=6 column=11 path=original.p\n"
                b"  | close(open(out handle));\n  |           ^~~~~~~~~~~~~~~~~~~~~~~\nuser-error\n")
        self.assertEqual(runner.program_stderr(wire), b"user-error\n")
        item = runner.script_diagnostics(record(stderr=wire))[0]
        self.assertEqual((item['category'], item['reason'], item['byte'], item['length'], item['path']),
                         ('calls', 'argument_type', 134, 23, 'original.p'))

    def test_unstructured_user_help_survives_a_diagnostic(self):
        user = b"help: user instructions\n  | user text\n"
        self.assertEqual(runner.program_stderr(user), user)
        self.assertEqual(runner.program_stderr(b"error[SH28-CHECK]: rejected\n" + user), user)

    def test_excerpt_pair_requires_a_source_bound_diagnostic(self):
        user = b"  | user text\n  | ^~~\n"
        self.assertEqual(runner.program_stderr(b"error[SH28-CHECK]: rejected\n" + user), user)
        self.assertEqual(runner.program_stderr(b"error[OPENC-SAFE-INIT-001] source=1 byte=3 length=5\n" + user), user)

    def test_allowed_warning_filter_preserves_errors_and_user_output(self):
        allowed = (b"OPENC-STMT-UNREACHABLE-001",)
        warning = (b"warning[OPENC-STMT-UNREACHABLE-001] source=1 byte=2 length=1 line=1 column=3 path=a.p\n"
                   b"  | return 0;\n  |   ^\n")
        self.assertTrue(runner.expected_warnings_only(warning, allowed))
        self.assertTrue(runner.expected_warnings_only(b"", allowed))
        self.assertFalse(runner.expected_warnings_only(warning + b"user-error\n", allowed))
        self.assertFalse(runner.expected_warnings_only(warning.replace(b"UNREACHABLE", b"OTHER"), allowed))
        self.assertFalse(runner.expected_warnings_only(b"error[SH28-RUNTIME]: failure\n", allowed))

    def test_unlocated_warning_shaped_user_stderr_is_never_consumed(self):
        allowed = (b"OPENC-STMT-UNREACHABLE-001",)
        for prefix in (b"", b"\n", b"\r\n"):
            for suffix in (b"", b" user message\n", b"\n  | user text\n  | ^~~\n"):
                wire = prefix + b"warning[OPENC-STMT-UNREACHABLE-001]" + suffix
                self.assertEqual(runner.program_stderr(wire), wire)
                self.assertFalse(runner.expected_warnings_only(wire, allowed))

    def test_partial_or_malformed_warning_locations_are_not_diagnostics(self):
        allowed = (b"OPENC-STMT-UNREACHABLE-001",)
        for location in (b"byte=2 length=1", b"source=1", b"source=1 byte=2", b"source=1 length=1",
                         b"source=1 byte=-2 length=1", b"source=1 byte=2 length=1garbage",
                         b"source=1 byte=2 length=1 line=0 column=3",
                         b"source=1 byte=2 length=1 line=1 column=0",
                         b"source=1 byte=18446744073709551615 length=1"):
            wire = b"warning[OPENC-STMT-UNREACHABLE-001] " + location + b"\n"
            self.assertEqual(runner.program_stderr(wire), wire)
            self.assertFalse(runner.expected_warnings_only(wire, allowed))

    def test_native_source_path_warning_span_is_located(self):
        allowed = (b"OPENC-STMT-UNREACHABLE-001",)
        wire = b"warning[OPENC-STMT-UNREACHABLE-001] source=C:/folder with spaces/main.p byte=26 length=9\n"
        self.assertEqual(runner.program_stderr(wire), b"")
        self.assertTrue(runner.expected_warnings_only(wire, allowed))

    def test_warning_location_can_be_a_continuation_record(self):
        allowed = (b"OPENC-STMT-UNREACHABLE-001",)
        wire = (b"\r\nwarning[OPENC-STMT-UNREACHABLE-001]\r\n"
                b"C:/script.p:2:7: source=0 cell=true byte=6 length=3 line=2 column=7\r\n"
                b"  | return 0;\r\n  |       ^~~\r\n")
        self.assertEqual(runner.program_stderr(wire), b"")
        self.assertTrue(runner.expected_warnings_only(wire, allowed))
        malformed = wire.replace(b"byte=6", b"byte=invalid")
        self.assertEqual(runner.program_stderr(malformed), malformed)
        self.assertFalse(runner.expected_warnings_only(malformed, allowed))

    def test_unlocated_warning_survives_adjacent_located_warning(self):
        allowed = (b"OPENC-STMT-UNREACHABLE-001",)
        user = b"warning[OPENC-STMT-UNREACHABLE-001] user message\n"
        located = b"warning[OPENC-STMT-UNREACHABLE-001] source=1 byte=2 length=1 line=1 column=3 path=a.p\n"
        for wire in (user + located, located + user):
            self.assertEqual(runner.program_stderr(wire), user)
            self.assertFalse(runner.expected_warnings_only(wire, allowed))

    def test_warning_parity_cannot_hide_wrong_normative_primary_id(self):
        item = dict(rule="OPENC-STMT-UNREACHABLE-001", phase="flow", source_key="a.p",
                    byte=17, length=8, line=1, column=18)
        self.assertEqual(runner.compare_warnings([item], [item], item["rule"])["status"], "pass")
        self.assertEqual(runner.compare_warnings([item], [item], "OPENC-FLOW-REACHABLE-001")["status"], "fail")
        self.assertEqual(runner.compare_warnings([], [], item["rule"])["status"], "fail")

    def test_warning_fixture_and_initialization_rule_have_distinct_evidence(self):
        cases, _ = runner.load_cases()
        cases = {item["id"]: item for item in cases}
        warning = cases["invalid/flow_unreachable_after_return"]
        self.assertEqual(warning["expected"], "warning")
        self.assertEqual(warning["diagnostic_rule"], "OPENC-STMT-UNREACHABLE-001")
        self.assertNotIn("OPENC-FLOW-REACHABLE-001", warning["rules"])
        self.assertIn("OPENC-FLOW-REACHABLE-001", cases["core/flow-returning-branch"]["rules"])
        self.assertEqual(cases["core/flow-returning-branch"]["return"], 18)

    def test_module_rules_are_compile_rejections(self):
        self.assertEqual(runner.script_phase(record(stderr=b"error[OPENC-MODULE-CYCLE-001]: cyclic module imports\n")), "semantic-rejection")

    def test_module_syntax_wire_preserves_rule_path_and_span(self):
        wire = record(stderr=b"error[SH28-MODULE-SYNTAX]: C:/test folder/original.p rule=OPENC-SYNTAX-TOP-DECL-001 byte=0 length=8 line=1 column=1\n")
        items = runner.script_diagnostics(wire)
        self.assertEqual(runner.script_phase(wire), "syntax-rejection")
        self.assertEqual(items[0]["rule"], "OPENC-SYNTAX-TOP-DECL-001")
        self.assertEqual(items[0]["path"], "C:/test folder/original.p")
        self.assertEqual(items[0]["length"], 8)

    def test_imported_flow_path_does_not_absorb_later_wire_fields(self):
        wire = record(stderr=b"error[OPENC-SAFE-INIT-001] source=1 byte=3 length=1 line=1 column=4 path=C:/test folder/original.p phase=3\n")
        self.assertEqual(runner.script_diagnostics(wire)[0]["path"], "C:/test folder/original.p")

    def test_module_acceptance_is_a_semantic_rejection(self):
        wire = record(stderr=b"error[SH28-MODULE-CHECK]: original.p\nerror[SH28-ACCEPTANCE]: category=calls reason=arity source=1 byte=52 length=6 line=1 column=53 path=original.p\n")
        self.assertEqual(runner.script_phase(wire), "semantic-rejection")

    def test_finite_canonical_loops_are_not_budget_exemptions(self):
        cases, _ = runner.load_cases()
        by_id = {c["id"]: c for c in cases}
        for name, result in (("valid/flow_loop_preinitialized", 4), ("valid/slice_sum", 6), ("valid/subslice", 5)):
            self.assertFalse(by_id[name]["budget_policy"])
            self.assertEqual(by_id[name]["return"], result)
        self.assertTrue(by_id["core/infinite-budget-boundary"]["budget_policy"])


class EntryEvidence(unittest.TestCase):
    def test_uncalled_library_and_dead_helper_cannot_supply_entry_coverage(self):
        def function(name, instructions):
            return dict(name=name, blocks=[dict(instructions=instructions)])
        ir = dict(entry_module="app", entry_function="main", modules=[dict(functions=[
            function("app.main", [dict(opcode="call", text="app.helper")]),
            function("app.helper", [dict(opcode="call", text="system.text.length"),
                                    dict(opcode="call", text="app.main")]),
            function("app.dead", [dict(opcode="target.fault", text="")]),
            function("system.file.read_text", [dict(opcode="call", text="system.file.read_all")]),
        ])])
        result = runner.ir_entry_evidence(ir)
        self.assertEqual(result["functions"], ["app.helper", "app.main"])
        self.assertIn("system.text.length", result["calls"])
        self.assertNotIn("system.file.read_all", result["calls"])
        self.assertNotIn("target.fault", result["opcodes"])
        self.assertEqual(result["dynamic_hits"], "unknown")

    def test_cleanup_calls_and_overload_candidates_are_retained(self):
        ir = dict(entry_module="app", entry_function="main", modules=[dict(functions=[
            dict(name="app.main", blocks=[dict(instructions=[dict(opcode="scope.register", text="app.close")])]),
            dict(name="app.close", blocks=[dict(instructions=[dict(opcode="call", text="system.io.print")])]),
            dict(name="app.close", blocks=[dict(instructions=[dict(opcode="call", text="system.io.error")])]),
        ])])
        result = runner.ir_entry_evidence(ir)
        self.assertEqual(result["calls"], ["app.close", "system.io.error", "system.io.print"])


if __name__ == "__main__":
    unittest.main()
