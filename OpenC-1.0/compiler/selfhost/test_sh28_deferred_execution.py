"""Mock-only checks for protected compile-both/execute-both observations."""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import benchmark_sh27_production as production
import verify_sh28_native_performance as performance


def measurement(**overrides):
    value = dict(exit_code=0, elapsed_seconds=.25, timed_out=False,
        memory_limit_exceeded=False, stdout_truncated=False,
        stderr_truncated=False, stdout="", stderr="",
        peak_private_bytes=100, peak_job_private_bytes=120,
        peak_working_set_bytes=80)
    value.update(overrides)
    return value


class DeferredExecutionTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.events = []
        self.calls = []
        self.compile_result = measurement()
        self.runtime_result = measurement(elapsed_seconds=.75)
        self.payload = None
        self.change_during_execution = False
        self.raise_during_execution = False
        self.timings = {"status": "PASS"}

        def command(tool, executable, inputs, output, timing, **kwargs):
            return [str(executable), str(output)]

        def run(command, **kwargs):
            self.calls.append((command, kwargs))
            directory = Path(kwargs["cwd"])
            if len(command) == 2:
                self.events.append(("compile", directory.name))
                if self.compile_result["exit_code"] == 0:
                    Path(command[1]).write_bytes(b"mock compiled output:" + directory.name.encode())
                if self.timings is not None:
                    (directory / "openc-timings.json").write_text(json.dumps(self.timings), encoding="utf-8")
                return copy.deepcopy(self.compile_result)
            self.events.append(("execute", directory.name))
            if self.raise_during_execution:
                raise RuntimeError("injected execution failure")
            if self.payload is not None:
                (directory / "payload.bin").write_bytes(self.payload)
            if self.change_during_execution:
                Path(command[0]).write_bytes(b"changed by mock program")
            return copy.deepcopy(self.runtime_result)

        self.addCleanup(patch.stopall)
        patch.object(production, "build_command", side_effect=command).start()
        patch.object(production, "run_measured", side_effect=run).start()
        patch.object(production, "require_disk_headroom", return_value=10**10).start()
        self.environment = {"PATH": "mock environment", "SAMPLE": "unchanged"}
        self.common = dict(environment=self.environment, input_record={},
            sample_root=self.root / "sample", sample_interval=.007,
            max_private_bytes=512*production.MIB,
            max_working_set_bytes=512*production.MIB,
            max_output_bytes=1234, execution_timeout=7)

    def compile(self, *, deferred=False, **kwargs):
        return production.run_sample(tool="openc", executable=self.root / "compiler.exe",
            compiler_timeout=9, defer_program_execution=deferred, **(self.common | kwargs))

    def finish(self, row, **kwargs):
        return production.finish_sample_execution(row, **(self.common | kwargs))

    def saved(self):
        return json.loads((self.common["sample_root"] / "program.exe.measurement.json").read_text(encoding="utf-8"))

    def test_default_callers_execute_immediately_with_same_guards(self):
        for tool in ("openc", "msvc", "clang", "dmd", "ldc"):
            with self.subTest(tool=tool):
                directory = self.root / tool
                row = production.run_sample(tool=tool, executable=self.root / "compiler.exe",
                    compiler_timeout=9, **(self.common | {"sample_root": directory}))
                self.assertEqual(self.events[-2:], [("compile", tool), ("execute", tool)])
                self.assertTrue(row["passed"])
                self.assertFalse(row["execution_pending"])
                self.assertEqual(row["elapsed_seconds"], .25)
                self.assertEqual(row["program_elapsed_seconds"], .75)
                compile_call, run_call = self.calls[-2:]
                for key in ("environment", "cwd", "sample_interval", "max_private_bytes",
                            "max_working_set_bytes", "max_captured_output_bytes"):
                    self.assertEqual(compile_call[1][key], run_call[1][key])
                self.assertEqual(compile_call[1]["timeout_seconds"], 9)
                self.assertEqual(run_call[1]["timeout_seconds"], 7)
                self.assertEqual(run_call[0], [str(directory / "program.exe")])

    def test_pending_row_cannot_qualify_and_finish_persists_raw_execution(self):
        row = self.compile(deferred=True)
        self.assertEqual(self.events, [("compile", "sample")])
        self.assertTrue(row["execution_pending"])
        self.assertFalse(row["passed"])
        self.assertFalse(production.sample_passed(row))
        self.assertFalse(self.saved()["passed"])
        row["passed"] = True  # A pending sample remains ineligible even with a bad summary flag.
        summary = performance.summary([{"baseline": row, "candidate": row}])
        self.assertIsNone(summary["candidate_to_baseline_ratio"])
        row = self.finish(row)
        self.assertTrue(row["passed"])
        self.assertFalse(row["execution_pending"])
        self.assertEqual(row["program_measurement"], self.runtime_result)
        self.assertEqual(row["output_sha256"], row["program_sha256_before_execution"])
        self.assertEqual(row["output_sha256"], row["program_sha256_after_execution"])
        self.assertEqual(self.saved(), row)
        with self.assertRaisesRegex(ValueError, "not pending"):
            self.finish(row)
        self.assertEqual(len(self.events), 2)

    def test_exact_output_identity_is_required_before_and_after_execution(self):
        row = self.compile(deferred=True)
        (self.common["sample_root"] / "program.exe").write_bytes(b"substituted executable")
        self.finish(row)
        self.assertEqual(self.events, [("compile", "sample")])
        self.assertFalse(row["passed"])
        self.assertIn("before execution", row["program_execution_error"])
        self.assertEqual(self.saved(), row)
        row = self.compile(deferred=True)
        self.change_during_execution = True
        self.finish(row)
        self.assertFalse(row["passed"])
        self.assertFalse(row["program_output_unchanged"])
        self.assertIn("during execution", row["program_execution_error"])
        self.assertEqual(self.saved(), row)

    def test_wrong_output_path_is_never_executed(self):
        row = self.compile(deferred=True)
        with self.assertRaisesRegex(ValueError, "compiled sample path"):
            self.finish(row, sample_root=self.root / "other")
        self.assertEqual(self.events, [("compile", "sample")])
        self.assertTrue(row["execution_pending"])

    def test_custom_output_filename_preserves_exact_execution_and_record_paths(self):
        row = self.compile(output_filename="named.exe")
        self.assertTrue(row["passed"])
        self.assertEqual(self.calls[-1][0], [str(self.common["sample_root"] / "named.exe")])
        saved = self.common["sample_root"] / "named.exe.measurement.json"
        self.assertEqual(json.loads(saved.read_text(encoding="utf-8")), row)
        row = self.compile(deferred=True, output_filename="deferred.exe")
        self.finish(row, output_filename="deferred.exe")
        self.assertTrue(row["passed"])
        self.assertEqual(self.calls[-1][0], [str(self.common["sample_root"] / "deferred.exe")])

    def test_execution_exception_keeps_failed_observation(self):
        row = self.compile(deferred=True)
        self.raise_during_execution = True
        with self.assertRaisesRegex(RuntimeError, "injected execution"):
            self.finish(row)
        self.assertFalse(row["passed"])
        self.assertFalse(row["execution_pending"])
        self.assertEqual(self.saved(), row)

    def test_compile_and_runtime_failures_remain_failed(self):
        for compile_phase in (True, False):
            for key, value in (("exit_code", 1), ("timed_out", True),
                               ("memory_limit_exceeded", True),
                               ("stdout_truncated", True), ("stderr_truncated", True)):
                with self.subTest(compile_phase=compile_phase, failure=key):
                    self.compile_result = measurement(**({key: value} if compile_phase else {}))
                    self.runtime_result = measurement(**({} if compile_phase else {key: value}))
                    row = self.compile()
                    self.assertFalse(row["passed"])
                    self.assertEqual(self.saved(), row)
        self.compile_result = measurement()
        self.runtime_result = measurement()
        self.timings = {"status": "FAIL"}
        self.assertFalse(self.compile(openc_source_chunks=4)["passed"])

    def test_payload_and_output_integrity_checks_are_preserved(self):
        expected = b"expected payload\0\xff"
        inputs = {"expected_output_file": "payload.bin", "expected_stdout_line": "OK",
                  "expected_output_bytes": len(expected),
                  "expected_output_sha256": hashlib.sha256(expected).hexdigest()}
        self.payload = expected
        self.runtime_result = measurement(stdout="OK\n")
        row = self.compile(input_record=inputs)
        self.assertTrue(row["passed"])
        self.assertEqual(row["program_payload_sha256"], inputs["expected_output_sha256"])
        self.assertEqual(row["program_stdout_sha256"], hashlib.sha256(b"OK\n").hexdigest())
        for payload, stdout, stderr in ((b"bad", "OK\n", ""),
                                       (expected, "wrong\n", ""),
                                       (expected, "OK\n", "unexpected")):
            self.payload = payload
            self.runtime_result = measurement(stdout=stdout, stderr=stderr)
            self.assertFalse(self.compile(input_record=inputs)["passed"])
        self.runtime_result = measurement(stdout="legacy nonempty stdout")
        self.assertTrue(self.compile()["passed"])
        row = self.compile(deferred=True)
        self.finish(row, require_empty_output=True)
        self.assertFalse(row["passed"])
        self.assertFalse(row["program_output_matches"])

    def test_protected_pair_compiles_both_before_either_execution_in_each_order(self):
        for index, order in enumerate((["baseline", "candidate"], ["candidate", "baseline"])):
            with self.subTest(order=order):
                self.events.clear()
                rows = performance.run_protected_pair(baseline=self.root / "baseline.exe",
                    compiler=self.root / "candidate.exe", inputs={},
                    sample_root=self.root / f"pair{index}", order=order,
                    max_private_bytes=512*production.MIB,
                    max_working_set_bytes=512*production.MIB)
                self.assertEqual(self.events, [("compile", side) for side in order]
                    + [("execute", side) for side in order])
                self.assertTrue(all(rows[side]["passed"] for side in order))
                for side in order:
                    saved = json.loads((self.root / f"pair{index}" / side /
                        "program.exe.measurement.json").read_text(encoding="utf-8"))
                    self.assertEqual(saved, rows[side])
                    self.assertTrue(saved["program_silence_required"])


if __name__ == "__main__":
    unittest.main()
