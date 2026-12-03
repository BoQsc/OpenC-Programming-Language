"""Failure retention and sample-count regressions for owned UI measurements."""
from __future__ import annotations

import threading
from contextlib import contextmanager, redirect_stdout, redirect_stderr
import io
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from verify_sh28_workbench_metrics import OwnedMetrics
import verify_sh28_workbench_copyalone as copyalone
import verify_sh28_workbench_ci as ci
import verify_sh28_workbench_qualification as qualification


class Kernel:
    def __init__(self, exit_code=130):
        self.exit_code=exit_code

    def WaitForSingleObject(self, handle, timeout):
        return 0

    def GetExitCodeProcess(self, handle, pointer):
        pointer._obj.value=self.exit_code
        return True


class CancellationEvidenceTests(unittest.TestCase):
    def metrics(self, exit_code=130):
        metrics=OwnedMetrics.__new__(OwnedMetrics)
        metrics.kernel=Kernel(exit_code)
        metrics.lock=threading.Lock()
        metrics.report={"cancellation_runs":[],"actions":[],"latency":{}}
        return metrics

    def target(self):
        return dict(pid=42,creation_filetime=123,handle=456,verified_running=True,
                    user_cpu_before_cancel_100ns=156250)

    def test_timeout_remains_in_runs_and_latency(self):
        metrics=self.metrics()
        with patch("verify_sh28_workbench_metrics.time.monotonic",side_effect=[10,15]):
            with self.assertRaisesRegex(AssertionError,"timeout"):
                with metrics.cancellation(self.target(),0):
                    raise AssertionError("timeout")
        row=metrics.report["cancellation_runs"][0]
        self.assertEqual(row["status"],"FAIL")
        self.assertEqual(row["error"],"timeout")
        self.assertEqual(metrics.report["latency"]["cancellation"]["samples_seconds"],[5])

    def test_unexpected_exit_remains_in_runs_and_latency(self):
        metrics=self.metrics(exit_code=1)
        with self.assertRaises(AssertionError):
            with metrics.cancellation(self.target(),0):
                pass
        row=metrics.report["cancellation_runs"][0]
        self.assertEqual(row["exit_code"],1)
        self.assertEqual(row["status"],"FAIL")
        self.assertEqual(metrics.report["latency"]["cancellation"]["sample_count"],1)

    def test_p95_keeps_slow_outlier_in_original_order(self):
        metrics=self.metrics()
        samples=[.01]*19+[5]
        metrics.latency("cancellation",samples,.25)
        result=metrics.report["latency"]["cancellation"]
        self.assertTrue(result["pass"])
        self.assertEqual(result["samples_seconds"],samples)
        self.assertEqual(result["maximum_seconds"],5)
        self.assertEqual(result["observed_seconds"],.01)

    def test_all_required_sample_counts_are_enforced(self):
        for name,count,limit in (("cancellation",20,.25),("keypress",100,.05),("warm_evaluation",64,.1)):
            with self.subTest(name=name):
                metrics=self.metrics()
                metrics.latency(name,[.001]*(count-1),limit)
                self.assertFalse(metrics.report["latency"][name]["pass"])
                metrics.latency(name,[.001],limit)
                self.assertTrue(metrics.report["latency"][name]["pass"])


class OfflineFailureTests(unittest.TestCase):
    def test_copy_alone_denial_prevents_any_product_launch(self):
        @contextmanager
        def denied(*args):
            raise RuntimeError("AccessDenied injected")
            yield
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);exe=root/"candidate.exe";exe.write_bytes(b"MZ")
            output=root/"copy"
            with patch.object(copyalone.sys,"argv",["verify","--executable",str(exe),"--output",str(output),"--offline"]), patch.object(copyalone,"offline_copied_executable",denied), patch.object(copyalone.subprocess,"run") as launch, redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
                self.assertEqual(copyalone.main(),1)
            launch.assert_not_called()
            report=json.loads((output/"copy-alone-ui.json").read_text())
            self.assertEqual(report["status"],"FAIL")
            self.assertFalse(report["network_isolation_asserted"])
            self.assertEqual(report["checks"],[])


class ProductQualificationTests(unittest.TestCase):
    def evidence(self, directory):
        executable=directory/"openc.exe";executable.write_bytes(b"synthetic compiler for unit tests")
        identity=qualification.digest(executable)
        generated={"status":"PASS","compiler_sha256":identity,"programs":{}}
        for shape in qualification.GENERATED_LIMITS:
            path=directory/(shape+".exe");path.write_bytes(b"synthetic PE artifact for unit tests")
            generated["programs"][shape]={"status":"PASS","path":str(path),
                "bytes":path.stat().st_size,"sha256":qualification.digest(path)}
        checks=[]
        for name,cancel_time in (("gui",.02),("tui",.03)):
            metrics={"status":"PASS","errors":[],"required_gates":["cancellation"],
                "gates":{"cancellation":True},"cancellation_workload_verified":True,
                "tree_peak_private_bytes":80*1024**2,"worker_peak_private_bytes":20*1024**2,
                "checkpoints":[{"name":"idle test","root":{"private_bytes":40*1024**2}} for _ in range(3)],
                "latency":{},"cancellation_runs":[]}
            for kind,count,percentile,value in (("keypress",100,95,.01),("warm_evaluation",64,100,.04),("cancellation",20,95,cancel_time)):
                metrics["latency"][kind]={"samples_seconds":[value]*count,"sample_count":count,
                    "percentile":percentile,"pass":True,"observed_seconds":value}
            metrics["cancellation_runs"]=[{"pid":i+1,"creation_filetime":i+10,"status":"PASS",
                "verified_running":True,"verified_terminated":True,"user_cpu_before_cancel_100ns":1,
                "exit_code":130} for i in range(20)]
            checks.append({"interface":name,"exit_code":0,"owned_process_metrics":metrics})
        checks.append({"interface":"plain-repl","exit_code":0})
        controls=directory/"gui-evidence/native-controls.json";controls.parent.mkdir()
        controls.write_text(json.dumps({"status":"PASS","checks":{
            "long_session":{"unique_results_checked":64,"persistent_worker_cells":66},
            "generated_vt":{"scrollback_lines":600,"alternate_screen_restored":True,"red_marker_COLORREF":0xCD}}}))
        return {"sha256":identity,"checks":checks,"plain_repl_codepage_checked":True},generated

    def test_observations_are_derived_and_vt_requires_model(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory=Path(temporary);copy,generated=self.evidence(directory)
            result=qualification.summarize(copy,directory,generated)
            self.assertEqual(result["observations"]["cancellation_ack_p95_ms"],30)
            self.assertEqual(result["observations"]["input_response_p95_ms"],10)
            self.assertFalse(result["vt_declared_features_covered"])
            model=directory/"model.json"
            model.write_text(json.dumps({"status":"PASS","compiler_sha256":copy["sha256"],
                "vt_features":dict.fromkeys(qualification.VT_FEATURES,True),"stress_cycles":10000}))
            self.assertTrue(qualification.complete(result,model,copy["sha256"])["vt_declared_features_covered"])

    def test_missing_raw_samples_cannot_be_filled_from_summary(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory=Path(temporary);copy,generated=self.evidence(directory)
            copy["checks"][0]["owned_process_metrics"]["latency"]["keypress"]["samples_seconds"].pop()
            with self.assertRaisesRegex(ValueError,"samples missing"):
                qualification.summarize(copy,directory,generated)

    def test_changed_generated_artifact_is_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory=Path(temporary);copy,generated=self.evidence(directory)
            Path(generated["programs"]["console"]["path"]).write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError,"artifact"):
                qualification.summarize(copy,directory,generated)

    def test_failed_cancel_cannot_be_hidden_by_passing_p95(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory=Path(temporary);copy,generated=self.evidence(directory)
            copy["checks"][1]["owned_process_metrics"]["cancellation_runs"][0]["status"]="FAIL"
            with self.assertRaisesRegex(ValueError,"workload incomplete"):
                qualification.summarize(copy,directory,generated)

    def test_model_from_another_compiler_is_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            path=Path(temporary)/"model.json"
            path.write_text(json.dumps({"status":"PASS","compiler_sha256":"a"*64,
                "vt_features":dict.fromkeys(qualification.VT_FEATURES,True),"stress_cycles":10000}))
            with self.assertRaisesRegex(ValueError,"VT model coverage"):
                qualification.complete({},path,"b"*64)

    def test_integrated_offline_failure_cannot_become_pass(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);exe=root/"candidate.exe";exe.write_bytes(b"MZ")
            output=root/"ci"
            results=[SimpleNamespace(returncode=0,stdout="",stderr="") for _ in range(3)]
            results.append(SimpleNamespace(returncode=1,stdout="",stderr="AccessDenied injected"))
            with patch.object(ci.sys,"argv",["verify","--executable",str(exe),"--output",str(output),"--gui","--offline"]), patch.object(ci,"inspect",return_value={"status":"PASS"}), patch.object(ci.subprocess,"run",side_effect=results) as launch, redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
                self.assertEqual(ci.main(),1)
            self.assertIn("--offline",launch.call_args_list[-1].args[0])
            report=json.loads((output/"ui-ci.json").read_text())
            self.assertEqual(report["status"],"FAIL")
            self.assertFalse(report["network_isolation_asserted"])


if __name__=="__main__":
    unittest.main()
