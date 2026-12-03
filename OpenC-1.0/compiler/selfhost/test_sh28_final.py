"""Failure-injection tests for final qualification identity and evidence rules."""
from __future__ import annotations

import copy
import ast
from contextlib import contextmanager
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from types import SimpleNamespace
from unittest.mock import patch

import verify_sh28_final as final
import verify_sh28_packages as packages
import verify_sh28_native_performance as performance
import verify_sh28_final_pair as pair
import bootstrap_sh28 as bootstrap
import sh28_sh27_baseline as baseline
import verify_sh19_native_scalars as scalars
import verify_sh28_script_cli as script_cli
import verify_sh28_content_standalone as standalone
import verify_sh28_console_layout as console_layout
import verify_sh27_statement_handoff as handoff
import verify_sh28_workbench_ci as ui_ci
import verify_sh28_core_differential as core_differential
import verify_sh28_workbench_qualification as ui_qualification
import test_coff_hash_fallback as hash_fallback
import test_frontend_publication as publication


def offline_evidence(identity="d" * 64):
    program = "C:/owned-copy/openc.exe"
    rule = "OpenC-SH28-Offline-" + "a" * 32
    result = dict(status="PASS", sha256=identity, program=program,
                  network_isolation_asserted=True, cleanup_verified=True)
    for name in ("create", "verify", "remove"):
        response = dict(status="PASS", operation=name, rule_name=rule, program=program)
        if name == "remove":
            response["rule_absent_from_active_and_persistent_stores"] = True
        else:
            response["evidence"] = dict(sha256=identity, rule_name=rule, program=program)
        result[name] = dict(exit_code=0, response=response)
    return result


class EvidenceTests(unittest.TestCase):
    def test_publication_fixture_validates_selected_medium_without_unrelated_version_edit(self):
        original = json.loads(publication.DEFAULT_SUITE.read_text(encoding="utf-8"))
        medium = next(row for row in original["workloads"] if row["id"] == "medium_audit")
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            suite = root / "suite.json"
            document = {**original, "workloads": [medium,
                {"id": "compiler_self_build", "project": "unused-missing-project/openc.project.json"}]}
            suite.write_text(json.dumps(document), encoding="utf-8")
            selected, proof = publication.load_medium_fixture(root / "selected", suite)
            self.assertEqual(selected, medium)
            self.assertEqual(proof["suite_sha256"], final.sha(suite))
            self.assertEqual(proof["selected_id"], "medium_audit")
            bad = copy.deepcopy(document)
            bad["workloads"][0]["edit"]["old"] = "missing-publication-edit-marker"
            suite.write_text(json.dumps(bad), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "edit marker"):
                publication.load_medium_fixture(root / "bad-marker", suite)
            suite.write_text(json.dumps({**original, "workloads": [medium, medium]}), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "exactly one"):
                publication.load_medium_fixture(root / "duplicate", suite)

    def test_cache_cold_contract_rejects_null_waivers_and_incomplete_pairs(self):
        value = {"status": "PASS", "null_floor_seconds": 1000000,
                 "pairs": {"cold": [{} for _ in range(11)]},
                 "summary": {"cold": {"direct_seconds": 100,
                     "candidate_seconds": 105, "paired_delta_seconds": 5}}}
        self.assertTrue(performance.strict_cache_cold_checks(value)["passed"])
        self.assertFalse(performance.strict_cache_cold_checks(value, 31)["passed"])
        extended = copy.deepcopy(value)
        extended["pairs"]["cold"] = [{} for _ in range(31)]
        self.assertTrue(performance.strict_cache_cold_checks(extended, 31)["passed"])
        for field in ("candidate_seconds", "paired_delta_seconds"):
            bad = copy.deepcopy(value)
            bad["summary"]["cold"][field] += .001
            self.assertFalse(performance.strict_cache_cold_checks(bad)["passed"])
        short = copy.deepcopy(value)
        short["pairs"]["cold"].pop()
        self.assertFalse(performance.strict_cache_cold_checks(short)["passed"])
        bad = copy.deepcopy(value)
        bad["summary"]["cold"]["direct_seconds"] = float("nan")
        self.assertFalse(performance.strict_cache_cold_checks(bad)["passed"])
        self.assertFalse(performance.strict_cache_cold_checks({})["passed"])
        self.assertFalse(performance.strict_cache_cold_checks({"summary": []})["passed"])

    def test_hash_fault_targets_exactly_one_active_api_and_rejects_stale_anchors(self):
        for library, api in (("crypt32.dll", "CryptHashCertificate2"), ("bcrypt.dll", "BCryptHash")):
            original = f'native_windows_dynamic_prepare(function, "{library}", "{api}");'
            changed, proof = hash_fallback.unavailable_runtime(original)
            self.assertEqual(proof["api"], api)
            self.assertEqual(proof["anchor_matches"], 1)
            self.assertNotIn(f'"{api}"', changed)
            self.assertIn(f'"{library}", "OpenC_SH27_MissingHash"', changed)
            with self.assertRaises(ValueError):
                hash_fallback.unavailable_runtime(original + original)
        with self.assertRaises(ValueError):
            hash_fallback.unavailable_runtime("unrecognized optional hash")
        with self.assertRaises(ValueError):
            hash_fallback.unavailable_runtime('"crypt32.dll", "CryptHashCertificate2"; "bcrypt.dll", "BCryptHash"')

    def test_core_streaming_checkpoint_preserves_rows_raw_bytes_and_previous_checkpoint_on_error(self):
        with tempfile.TemporaryDirectory() as temporary:
            report = Path(temporary) / "report.json"
            value = {"rows": [{"id": "unicode-🙂", "stdout": core_differential.raw(b"raw\0\xff\n")} for _ in range(341)]}
            core_differential.write_json(report, value)
            self.assertEqual(json.loads(report.read_text(encoding="utf-8")), value)
            self.assertEqual(report.read_text(encoding="utf-8"), json.dumps(value, indent=2))
            before = report.read_bytes()
            with self.assertRaises(TypeError):
                core_differential.write_json(report, {"invalid": object()})
            self.assertEqual(report.read_bytes(), before)
            self.assertFalse(report.with_name("report.json.tmp").exists())

    def test_ui_wrapper_rows_match_final_consumer_without_implying_resource_evidence(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            compiler = root / "openc.exe"; compiler.write_bytes(b"owned fixture")
            output = root / "ui"
            def child(command, **kwargs):
                if Path(command[1]).name == "verify_sh28_workbench_copyalone.py":
                    destination = Path(command[command.index("--output") + 1]); destination.mkdir(parents=True)
                    final.write(destination / "copy-alone-ui.json", {"status": "PASS"})
                return SimpleNamespace(returncode=0, stdout="", stderr="")
            with patch.object(ui_ci, "inspect", return_value={"status": "PASS"}), patch.object(
                    ui_ci.subprocess, "run", side_effect=child), patch.object(final.sys, "argv",
                    ["verify", "--executable", str(compiler), "--output", str(output), "--gui"]):
                # Successful subprocess exits with deliberately incomplete
                # copied-report evidence must not imply UI qualification.
                self.assertEqual(ui_ci.main(), 1)
            report = json.loads((output / "ui-ci.json").read_text())
            self.assertEqual(report["status"], "FAIL")
            self.assertEqual({row["name"] for row in report["checks"]}, {"model", "hosts", "diagnostics", "copy-alone-ui"})
            errors = final.report_errors(report, "ui_ci")
            self.assertFalse(any("suite required" in error for error in errors))
            self.assertTrue(any("resource/latency/generated-program budgets" in error for error in errors))

    def test_evaluator_requires_complete_same_binary_session_checks(self):
        value = dict(tests=[dict(passed=True) for _ in range(144)], same_binary=True,
                     artifacts_unchanged=True, compiler_sha256="a" * 64, executable_sha256="a" * 64)
        self.assertEqual(final.report_errors(value, "evaluator"), [])
        for field, replacement in (("tests", value["tests"][:-1]), ("same_binary", False),
                                   ("artifacts_unchanged", False), ("executable_sha256", "b" * 64)):
            self.assertTrue(final.report_errors(dict(value, **{field: replacement}), "evaluator"))
        value["tests"][0]["passed"] = False
        self.assertTrue(final.report_errors(value, "evaluator"))

    def test_cache_fixture_copies_only_explicit_snapshot_inputs(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            snapshot = root / "input/snapshot/compiler/selfhost/source"
            snapshot.mkdir(parents=True)
            (snapshot / "main.p").write_bytes(b"i32 main(){return 0;}\n")
            (snapshot / "undeclared.p").write_bytes(b"must not enter fixture")
            project = root / "input/openc.project.json"
            project.write_text(json.dumps({"modules": {"compiler": ["snapshot/compiler/selfhost/source/main.p"]}}))
            with patch.object(performance.production, "ROOT", root / "unrelated-checkout"):
                data, provenance = performance.production.copy_compiler_project(project, root / "copied")
            self.assertEqual(data["modules"], {"compiler": ["source/main.p"]})
            self.assertEqual(provenance["path"], str(project.resolve()))
            self.assertEqual(provenance["sha256"], final.sha(project))
            self.assertEqual(len(provenance["inputs"]), 1)
            self.assertFalse((root / "copied/source/undeclared.p").exists())
            before = (root / "copied/source/main.p").read_bytes()
            (snapshot / "main.p").write_bytes(b"changed after copy")
            self.assertEqual((root / "copied/source/main.p").read_bytes(), before)

    def test_internal_probe_migration_rejects_changed_anchors_and_uses_snapshot(self):
        probe = final.ROOT / "tests/sh27_statement_handoff/probe.p"
        original = probe.read_text(encoding="utf-8")
        migrated, evidence = handoff.current_contract_probe(original)
        self.assertNotIn("ir_function_has_single_byte_allocation(context)", migrated)
        for oracle in ("ir_initialize_statement_adjacency", "probe_parent_reference",
                       "probe_coff_selection_ownership", "probe_native_identity_encoding", "probe_native_u32_reader"):
            self.assertIn(oracle, migrated)
        self.assertEqual(evidence["stable_buffer_owners"], 3)
        self.assertEqual(original, probe.read_text(encoding="utf-8"))
        with self.assertRaisesRegex(ValueError, "anchors changed"):
            handoff.current_contract_probe(original.replace('context.source = "memory.alloc(1) memory.alloc(2)";', ""))
        project = Path("C:/candidate/input/openc.project.json")
        rows = {g.name: g for g in final.gates(final.ROOT, Path("openc.exe"), Path("proof"), source_project=project)}
        for name in ("native-worker-pool", "integer-boundaries", "statement-handoff", "test_native_object_cache",
                     "test_native_object_cache_retry", "test_cache_file_hash", "test_coff_hash_fallback", "test_frontend_publication", "native-performance"):
            self.assertIn("--source-project", rows[name].command)
            self.assertEqual(rows[name].command[rows[name].command.index("--source-project") + 1], str(project))
        self.assertNotIn("--module-coff", rows["native-cleanup"].command)
        self.assertIn("--module-coff", rows["native-cleanup-coff"].command)

    def test_console_crash_still_writes_a_failed_report_with_raw_guard_identity(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            compiler = output / "openc.exe"; compiler.write_bytes(b"owned fixture")
            guard = output / "cold-build.guard.json"
            guard.write_text('{"exit_code":3221225477}')
            with patch.object(console_layout, "verify", side_effect=AssertionError("compiler crash")), patch.object(
                    final.sys, "argv", ["verify", "--compiler", str(compiler), "--output", str(output)]):
                self.assertEqual(console_layout.main(), 1)
            value = json.loads((output / "console-layout-result.json").read_text())
            self.assertEqual(value["status"], "FAIL")
            self.assertEqual(value["error_type"], "AssertionError")
            self.assertEqual(value["guard_reports"][0]["sha256"], final.sha(guard))

    def test_production_corpora_preserve_declared_budgets_and_bootstrap_stays_strict(self):
        with tempfile.TemporaryDirectory() as temporary:
            for name in ("CORPUS.json", "FUNCTION_SCALE.json", "FILE_SCALE.json"):
                source = final.ROOT / "benchmarks/sh27" / name
                destination = Path(temporary) / name
                corpus = performance.snapshot_corpus(source, destination)
                self.assertEqual(source.read_bytes(), destination.read_bytes())
                self.assertEqual(corpus["measurement"]["max_private_mib_per_compiler"], 512)
                self.assertEqual(corpus["measurement"]["max_working_set_mib_per_compiler"], 512)
        rows = {g.name: g for g in final.gates(final.ROOT, Path("candidate.exe"), Path("proof"))}
        self.assertIsNone(rows["native-performance"].private_mib)
        self.assertIsNone(rows["native-performance"].working_set_mib)
        self.assertEqual(rows["native-conformance"].private_mib, 256)
        self.assertEqual(rows["native-conformance"].working_set_mib, 64)
        self.assertEqual(rows["test_native_object_cache"].private_mib,
                         256 * (1 + performance.production.CACHE_WRITER_CONCURRENCY))
        self.assertEqual(rows["test_native_object_cache"].working_set_mib, 64)
        self.assertEqual(rows["test_native_object_cache_retry"].private_mib, 256)
        observation = dict(exit_code=0, memory_limit_exceeded=False, timed_out=False,
                           stdout_truncated=False, stderr_truncated=False, stdout="", stderr="")
        with tempfile.TemporaryDirectory() as temporary, patch("windows_process_measure.run_measured", return_value=observation) as measured:
            gate = final.Gate("production-envelope", ["owned-probe.exe"], private_mib=None, working_set_mib=None)
            result = final.run_gate(gate, Path(temporary))
            self.assertEqual(result["status"], "PASS")
            self.assertIsNone(result["limits"]["private_bytes"])
            self.assertIsNone(measured.call_args.kwargs["max_private_bytes"])
            self.assertIsNone(measured.call_args.kwargs["max_working_set_bytes"])

    def test_offline_access_denied_is_retained_before_any_product_launch(self):
        @contextmanager
        def denied(copied, evidence):
            evidence.mkdir(parents=True)
            record = dict(status="FAIL", network_isolation_asserted=False, cleanup_verified=False,
                          error="AccessDenied injected", sha256=final.sha(copied))
            final.write(evidence / "report.json", record)
            raise RuntimeError("AccessDenied injected")
            yield record
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            compiler = root / "candidate.exe"; compiler.write_bytes(b"owned fixture")
            output = root / "script"
            with patch.object(script_cli, "offline_copied_executable", denied), patch.object(script_cli, "run_measured") as run, patch.object(
                    final.sys, "argv", ["verify", "--compiler", str(compiler), "--output", str(output), "--offline"]):
                self.assertEqual(script_cli.main(), 1)
                run.assert_not_called()
            value = json.loads((output / "report.json").read_text())
            self.assertEqual(value["status"], "FAIL")
            self.assertFalse(value["offline"]["cleanup_verified"])
            self.assertIn("AccessDenied", value["error"])
            output = root / "content"
            with patch.object(standalone, "offline_copied_executable", denied), patch.object(standalone, "run_measured") as run:
                with self.assertRaisesRegex(RuntimeError, "AccessDenied"):
                    standalone.verify(compiler, output, offline=True)
                run.assert_not_called()
            value = json.loads((output / "content-standalone-result.json").read_text())
            self.assertEqual(value["status"], "FAIL")
            self.assertFalse(value["network_isolation_asserted"])
            self.assertIn("AccessDenied", value["offline"]["error"])

    def test_offline_gate_requires_active_verification_cleanup_and_identity(self):
        value = dict(status="PASS", compiler_sha256="d" * 64, network_isolation_asserted=True,
                     offline=offline_evidence())
        self.assertFalse(final.report_errors(value, "offline"))
        for field in ("cleanup_verified", "network_isolation_asserted"):
            broken = copy.deepcopy(value); broken["offline"][field] = False
            self.assertTrue(final.report_errors(broken, "offline"))
        for operation in ("create", "verify", "remove"):
            broken = copy.deepcopy(value); del broken["offline"][operation]
            self.assertTrue(final.report_errors(broken, "offline"))
        broken = copy.deepcopy(value); broken["offline"]["sha256"] = "e" * 64
        self.assertTrue(final.report_errors(broken, "offline"))
        broken = copy.deepcopy(value); broken["offline"]["remove"]["response"]["rule_absent_from_active_and_persistent_stores"] = False
        self.assertTrue(final.report_errors(broken, "offline"))
        broken = copy.deepcopy(value); broken["offline"]["verify"]["response"]["rule_name"] = "OpenC-SH28-Offline-" + "b" * 32
        self.assertTrue(final.report_errors(broken, "offline"))
        rows = {g.name: g for g in final.gates(final.ROOT, Path("candidate.exe"), Path("proof"))}
        for name in ("content-copy-alone", "script-cli", "workbench-full", "workbench-headless"):
            self.assertIn("--offline", rows[name].command)

    def test_current_unwind_contract_rejects_missing_overlapping_and_invalid_records(self):
        rows = [(1000 + n * 20, 1016 + n * 20, 3000 + n * 8) for n in range(9)]
        data = bytes([1, 4, 1, 0, 4, 66, 0, 0]) * 9
        image = SimpleNamespace(directories=[(0, 0)] * 3 + [(2000, 108)],
            sections=[SimpleNamespace(name=".text", rva=1000, virtual_size=180),
                      SimpleNamespace(name=".xdata", rva=3000, virtual_size=72)],
            entry_rva=1000, data=data, runtime_functions=lambda: rows,
            rva_offset=lambda rva: rva - 3000)
        self.assertEqual(len(scalars.unwind_contract(image, 9)), 9)
        image.directories[3] = (2000, 96)
        with self.assertRaisesRegex(ValueError, "expected 9"):
            scalars.unwind_contract(image, 9)
        image.directories[3] = (2000, 108)
        rows[1] = (1008, 1036, 3008)
        with self.assertRaisesRegex(ValueError, "overlap"):
            scalars.unwind_contract(image, 9)
        rows[1] = (1020, 1036, 3008)
        image.data = bytes([0]) + data[1:]
        with self.assertRaisesRegex(ValueError, "invalid"):
            scalars.unwind_contract(image, 9)
    def test_legacy_directory_outputs_point_to_the_actual_report_files(self):
        output = Path("C:/proof")
        rows = {g.name: g for g in final.gates(final.ROOT, Path("C:/candidate.exe"), output)}
        expected = {"cli-regression": "sh9-cli-verification.json",
                    "project-regression": "sh10-project-workflow-verification.json",
                    "lsp": "sh11-lsp-verification.json",
                    "semantic-lsp": "sh12-semantic-lsp-verification.json"}
        for name, report in expected.items():
            gate = rows[name]
            self.assertEqual(gate.command[gate.command.index("--output") + 1], str(output / name))
            self.assertEqual(gate.report_glob, str(output / name / report))
        for name in ("abi-x64", "pe-runtime", "winmd", "windows-modules", "native-scalars"):
            gate = rows[name]
            self.assertEqual(gate.command[gate.command.index("--output") + 1], gate.report_glob)
            self.assertEqual(Path(gate.report_glob).suffix, ".json")

    def test_gate_rejects_stale_directory_and_nonobject_reports(self):
        observation = dict(exit_code=0, memory_limit_exceeded=False, timed_out=False,
                           stdout_truncated=False, stderr_truncated=False, stdout="", stderr="")
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            report = output / "result.json"
            gate = final.Gate("injected", ["owned-probe.exe"], str(report), "status")
            report.write_text('{"status":"PASS"}')
            with patch("windows_process_measure.run_measured") as measured:
                result = final.run_gate(gate, output)
                measured.assert_not_called()
            self.assertEqual(result["status"], "FAIL")
            self.assertIn("fresh evidence required", result["errors"][0])
            report.unlink()
            def directory(*args, **kwargs):
                report.mkdir()
                return observation
            with patch("windows_process_measure.run_measured", side_effect=directory):
                result = final.run_gate(gate, output)
            self.assertEqual(result["status"], "FAIL")
            self.assertIn("found a directory", result["errors"][0])
            report.rmdir()
            def nonobject(*args, **kwargs):
                report.write_text("[]")
                return observation
            with patch("windows_process_measure.run_measured", side_effect=nonobject) as measured:
                result = final.run_gate(gate, output)
                self.assertEqual(measured.call_args.kwargs["max_private_bytes"], 256 * final.MIB)
                self.assertEqual(measured.call_args.kwargs["max_working_set_bytes"], 64 * final.MIB)
            self.assertEqual(result["status"], "FAIL")
            self.assertIn("JSON report object", result["errors"][0])

    def test_pinned_bridge_transforms_are_asserted_and_exclude_current_context(self):
        for name in bootstrap.TRANSITION_EDITS:
            data = bootstrap.git(final.ROOT.parent, "show", f"{bootstrap.BASE_COMMIT}:OpenC-1.0/compiler/selfhost/{name}")
            patched, manifest = bootstrap.transform_pinned_source(name, data)
            self.assertEqual(manifest["input_sha256"], bootstrap.PINNED_PATCH_INPUTS[name])
            self.assertEqual(manifest["output_sha256"], bootstrap.sha256(patched))
            self.assertTrue(all(edit["actual_matches"] == edit["expected_matches"] == 1 for edit in manifest["edits"]))
            self.assertNotIn(b"acceptance_diagnostic_sink", patched)
            self.assertNotIn(b"tooling_entry_symbol", patched)
            self.assertNotIn(b"sh28_", patched)
            with self.assertRaisesRegex(ValueError, "input hash mismatch"):
                bootstrap.transform_pinned_source(name, data + b"\n")

    def test_sh25_seed_is_never_the_qualified_sh27_performance_baseline(self):
        self.assertNotEqual(baseline.EXPECTED_SHA256, bootstrap.LEGACY_SEED)
        with self.assertRaisesRegex(ValueError, "not the qualified SH-27"):
            baseline.validate(final.ROOT.parent / ".github/bootstrap/openc-stage0.exe")

    def test_native_conformance_requires_all_278_rows(self):
        self.assertTrue(final.report_errors({"results": [{"passed": True}] * 277}, "conformance"))
        self.assertTrue(final.report_errors({"results": [{"passed": False}] * 278}, "conformance"))
        self.assertFalse(final.report_errors({"results": [{"passed": True}] * 278}, "conformance"))

    def test_core_gaps_and_frontend_only_evidence_cannot_pass(self):
        complete = dict(strict_pass=True, qualification_pass=True, same_binary=True, artifacts_unchanged=True, inputs_unchanged=True,
                        partial=False, required_hosted_api_gaps=[], ir_without_passing_full_program=[],
                        rules_without_passing_fixture=[], diagnostic_gaps=[])
        self.assertFalse(final.report_errors(complete, "core"))
        for field in ("strict_pass", "qualification_pass", "same_binary", "artifacts_unchanged"):
            broken = dict(complete, **{field: False})
            self.assertTrue(final.report_errors(broken, "core"), field)
        for field in ("required_hosted_api_gaps", "ir_without_passing_full_program", "rules_without_passing_fixture", "diagnostic_gaps"):
            self.assertTrue(final.report_errors(dict(complete, **{field: ["unexecuted"]}), "core"), field)
        self.assertTrue(final.report_errors(dict(complete, partial=True), "core"))

    def test_hosted_subset_is_not_complete(self):
        self.assertTrue(final.report_errors(dict(status="PASS", coverage_gaps=[]), "hosted"))
        self.assertTrue(final.report_errors(dict(status="PASS", coverage_gaps=["file.copy"], complete_hosted_api_coverage=True), "hosted"))

    def test_missing_plain_repl_is_not_complete_ui(self):
        self.assertTrue(final.report_errors(dict(status="PASS", checks=[{"interface": "gui"}, {"interface": "tui"}]), "ui"))

    def test_ui_behavior_does_not_imply_product_resource_qualification(self):
        report = dict(status="PASS", gui_required=True,
                      checks=[{"name": name} for name in ("model", "hosts", "diagnostics", "copy-alone-ui")])
        self.assertTrue(final.report_errors(report, "ui_ci"))
        report["product_qualification"] = dict(frozen_budgets=True,
            budget_contract=copy.deepcopy(ui_qualification.CONTRACT),
            budget_contract_sha256=final.hashlib.sha256(json.dumps(ui_qualification.CONTRACT, sort_keys=True).encode()).hexdigest(),
            observations=dict(idle_parent_private_bytes=40*final.MIB, worker_peak_private_bytes=60*final.MIB,
                              process_tree_peak_private_bytes=200*final.MIB,
                              input_response_p95_ms=12, cancellation_ack_p95_ms=100, warm_evaluation_max_ms=30),
            generated_program_bytes=dict(console=20000, script_export=20000, graphical=30000),
            generated_program_limits=dict(ui_qualification.GENERATED_LIMITS),
            vt_declared_features_covered=True, long_session_stability_verified=True)
        report.update(sha256="d" * 64, offline=offline_evidence(), network_isolation_asserted=True)
        self.assertFalse(final.report_errors(report, "ui_ci"))
        changed = copy.deepcopy(report); changed["product_qualification"]["generated_program_limits"]["console"] *= 2
        self.assertTrue(final.report_errors(changed, "ui_ci"))
        changed = copy.deepcopy(report); changed["product_qualification"]["budget_contract"]["input_response_p95_ms"] = 100
        self.assertTrue(final.report_errors(changed, "ui_ci"))
        for shape, frozen_limit in ui_qualification.GENERATED_LIMITS.items():
            with self.subTest(shape=shape, failure="inflated report limit"):
                changed = copy.deepcopy(report)
                q = changed["product_qualification"]
                q["generated_program_limits"][shape] = 1024**3
                q["generated_program_bytes"][shape] = 512*1024**2
                self.assertIn("generated-program frozen budget evidence missing: "+shape,
                              final.report_errors(changed, "ui_ci"))
            with self.subTest(shape=shape, failure="self-rehashed forged contract"):
                q["budget_contract"]["generated_program_limits"][shape] = 1024**3
                q["budget_contract_sha256"] = final.hashlib.sha256(json.dumps(q["budget_contract"], sort_keys=True).encode()).hexdigest()
                self.assertIn("product budget contract differs from the frozen harness contract",
                              final.report_errors(changed, "ui_ci"))
            with self.subTest(shape=shape, boundary="exact frozen limit"):
                changed = copy.deepcopy(report)
                changed["product_qualification"]["generated_program_bytes"][shape] = frozen_limit
                self.assertFalse(final.report_errors(changed, "ui_ci"))
                changed["product_qualification"]["generated_program_bytes"][shape] += 1
                self.assertIn("generated-program frozen budget evidence missing: "+shape,
                              final.report_errors(changed, "ui_ci"))
        changed = copy.deepcopy(report)
        del changed["product_qualification"]["budget_contract"]
        self.assertIn("product budget contract differs from the frozen harness contract",
                      final.report_errors(changed, "ui_ci"))
        report["product_qualification"]["observations"]["input_response_p95_ms"] = 51
        self.assertTrue(final.report_errors(report, "ui_ci"))

    def test_independent_pair_rejects_different_source_or_binary(self):
        source = "a" * 64
        digest = "b" * 64
        report = dict(schema="openc.sh28.final_matrix.v1", status="PASS", partial=False,
                      preflight_errors=[], failed_gates=[], revision="head", source_fingerprint=source,
                      compiler=dict(sha256=digest), asset_bundle=dict(sha256="c" * 64),
                      gates=[dict(name=g.name, status="PASS", compiler_sha256=digest, source_fingerprint=source)
                             for g in final.gates(final.ROOT, Path("openc.exe"), Path("proof"))])
        qualified = pair.verify(report, copy.deepcopy(report), "head")
        self.assertEqual(qualified["status"], "PASS")
        self.assertTrue(qualified["milestone_complete"])
        self.assertTrue(qualified["code_qualification_complete"])
        self.assertFalse(qualified["publication_verified"])
        self.assertEqual(qualified["remaining_code_qualification_gates"], [])
        changed = copy.deepcopy(report); changed["compiler"]["sha256"] = "d" * 64
        self.assertEqual(pair.verify(report, changed, "head")["status"], "FAIL")
        self.assertFalse(pair.verify(report, changed, "head")["milestone_complete"])
        changed = copy.deepcopy(report); changed["source_fingerprint"] = "e" * 64
        self.assertEqual(pair.verify(report, changed, "head")["status"], "FAIL")

    def test_identity_rejects_replaced_compiler_and_source(self):
        with tempfile.TemporaryDirectory() as temporary:
            compiler = Path(temporary) / "openc.exe"
            compiler.write_bytes(b"first compiler")
            expected = final.sha(compiler)
            freeze = {"schema": "frozen", "fingerprint": "one", "inputs": [{"path": "a.p"}], "revision": "head"}
            with patch.object(final, "source_inventory", return_value=freeze):
                final.validate_identity(Path(temporary), compiler, expected, freeze, "one")
                compiler.write_bytes(b"second compiler")
                with self.assertRaisesRegex(ValueError, "compiler SHA"):
                    final.validate_identity(Path(temporary), compiler, expected, freeze, "one")
                compiler.write_bytes(b"first compiler")
                with self.assertRaisesRegex(ValueError, "frozen source"):
                    final.validate_identity(Path(temporary), compiler, expected, freeze, "different")

    def test_chain_rejects_short_chain_changed_hash_and_relaxed_memory(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            canonical = root / "compiler/selfhost"
            (canonical / "source").mkdir(parents=True)
            (canonical / "source/main.p").write_text("i32 main(){return 0;}")
            (canonical / "openc.project.json").write_text(json.dumps({"modules": {"main": ["source/main.p"]}}))
            snapshot = root / "proof/input/snapshot/compiler/selfhost/source"
            snapshot.mkdir(parents=True)
            (snapshot / "main.p").write_bytes((canonical / "source/main.p").read_bytes())
            project = root / "proof/input/openc.project.json"
            project.write_text(json.dumps({"modules": {"main": ["snapshot/compiler/selfhost/source/main.p"]}}))
            measurement = dict(exit_code=0, memory_limit_exceeded=False, timed_out=False, stdout_truncated=False,
                stderr_truncated=False, job_assigned_before_child_execution=True, peak_private_bytes=40*final.MIB,
                peak_job_private_bytes=40*final.MIB, peak_working_set_bytes=30*final.MIB)
            report = dict(status="PASS", project=str(project), stages=[dict(generation=n, measurement=dict(measurement),
                size=dict(status="PASS", bytes=8*final.MIB, sha256="candidate")) for n in range(1,21)])
            self.assertFalse(final.validate_chain(report, "candidate", root))
            short = copy.deepcopy(report); short["stages"] = short["stages"][:3]
            self.assertTrue(final.validate_chain(short, "candidate", root))
            changed = copy.deepcopy(report); changed["stages"][15]["size"]["sha256"] = "old compiler"
            self.assertTrue(final.validate_chain(changed, "candidate", root))
            relaxed = copy.deepcopy(report); relaxed["stages"][5]["measurement"]["peak_working_set_bytes"] = 65*final.MIB
            self.assertTrue(final.validate_chain(relaxed, "candidate", root))
            (snapshot / "main.p").write_text("i32 main(){return 1;}")
            self.assertTrue(final.validate_chain(report, "candidate", root))

    def test_all_shipping_roles_receive_same_explicit_candidate(self):
        candidate = Path("C:/candidate-final.exe")
        gates = final.gates(final.ROOT, candidate, Path("C:/proof"))
        self.assertEqual(len({g.name for g in gates}), len(gates))
        core = next(g for g in gates if g.name == "core-differential")
        self.assertEqual(core.command[core.command.index("--native") + 1], str(candidate))
        self.assertEqual(core.command[core.command.index("--script") + 1], str(candidate))
        self.assertIn("--no-project-fallback", core.command)
        for name in ("worker", "script-cli", "workbench-full", "hosted-differential", "native-outputs"):
            gate = next(g for g in gates if g.name == name)
            self.assertIn(str(candidate), gate.command)
            self.assertFalse(any("combined-" in arg for arg in gate.command))

    def test_packages_are_reproducible_and_corruption_is_detected(self):
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            entries = {"VERSION": b"1.1.0\n", "main.p": b"i32 main(){return 0;}"}
            first = packages.archive(folder / "a.zip", entries, "OpenC-1.1.0/")
            second = packages.archive(folder / "b.zip", entries, "OpenC-1.1.0/")
            self.assertEqual(first, second)
            packages.check(folder / "a.zip", entries, "OpenC-1.1.0/")
            with self.assertRaisesRegex(ValueError, "differs from authored"):
                packages.check(folder / "a.zip", dict(entries, VERSION=b"unexpected"), "OpenC-1.1.0/")
            with zipfile.ZipFile(folder / "a.zip") as source, zipfile.ZipFile(folder / "mode.zip", "x") as target:
                for info in source.infolist():
                    info.external_attr = 0o100755 << 16
                    target.writestr(info, source.read(info.filename))
            with self.assertRaisesRegex(ValueError, "nondeterministic metadata"):
                packages.check(folder / "mode.zip", entries, "OpenC-1.1.0/")

    def test_performance_cannot_pass_failed_samples_or_over_five_percent(self):
        rows = [{"baseline": {"elapsed_seconds": 1., "passed": True},
                 "candidate": {"elapsed_seconds": 1.04, "passed": True}} for _ in range(11)]
        self.assertTrue(performance.summary(rows)["passed"])
        rows[0]["candidate"]["passed"] = False
        self.assertFalse(performance.summary(rows)["passed"])
        self.assertIsNone(performance.summary(rows)["candidate_to_baseline_ratio"])
        for row in rows:
            row["candidate"] = {"elapsed_seconds": 1.06, "passed": True}
        self.assertFalse(performance.summary(rows)["passed"])

    def test_all_argparse_gate_interfaces_are_integrated(self):
        for gate in final.gates(final.ROOT, Path("C:/candidate-final.exe"), Path("C:/proof")):
            if gate.command[0] != final.sys.executable:
                continue
            script = Path(gate.command[1])
            self.assertTrue(script.is_file(), f"missing required gate: {script}")
            tree = ast.parse(script.read_text(encoding="utf-8-sig"))
            switches = {arg.value for node in ast.walk(tree) if isinstance(node, ast.Call)
                        and isinstance(node.func, ast.Attribute) and node.func.attr == "add_argument"
                        for arg in node.args if isinstance(arg, ast.Constant) and isinstance(arg.value, str)}
            # Old positional executable probes intentionally use sys.argv.
            if not switches:
                continue
            for value in gate.command[2:]:
                if value.startswith("--"):
                    self.assertIn(value.split("=", 1)[0], switches, f"{gate.name}: unsupported flag {value}")


if __name__ == "__main__":
    unittest.main()
