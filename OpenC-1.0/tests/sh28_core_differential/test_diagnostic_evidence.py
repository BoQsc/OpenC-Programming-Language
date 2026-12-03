"""Regression checks for false passes and lost shared-checker diagnostics."""
import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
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
