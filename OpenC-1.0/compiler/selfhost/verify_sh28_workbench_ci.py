"""Repeatable SH28 UI gates: headless Windows by default, owned GUI with --gui.

The candidate is copied alone before exercising it. Component executables are
external test machinery. This report is UI evidence, never a release verdict.
"""
from __future__ import annotations

import argparse
from contextlib import nullcontext
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time

from sh28_size_budget import inspect
from sh28_offline import offline_copied_executable
from verify_sh28_workbench_copyalone import require_offline_pass
from verify_sh28_workbench_qualification import complete
from verify_sh28_workbench_metrics import configure_utf8_output

HERE = Path(__file__).resolve().parent


def main() -> int:
    configure_utf8_output()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--gui", action="store_true", help="include native controls, clipboard, mouse and owned-window capture")
    parser.add_argument("--offline", action="store_true", help="require exact-copy outbound isolation and verified cleanup")
    args = parser.parse_args()
    candidate = args.executable.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "openc.sh28.ui_ci.v1", "status": "FAIL",
              "candidate": str(candidate), "sha256": hashlib.sha256(candidate.read_bytes()).hexdigest(),
              "gui_required": args.gui, "offline_required":args.offline,"network_isolation_asserted":False,"release_verdict": False, "checks": []}
    report["verifier_sha256"] = {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
                                  for p in sorted(HERE.glob("verify_sh28_workbench*.py"))}
    owned = [HERE / "source/sh28_platform.p", HERE / "source/sh28_editor.p"]
    for pattern in ("sh28_workbench*.p", "sh28_terminal*.p", "sh28_gui*.p"):
        owned.extend(sorted((HERE / "source").glob(pattern)))
    report["component_source_sha256"] = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in owned}

    def check(name: str, script: str, *arguments: object, timeout: int = 120):
        command = [sys.executable, str(HERE / script), *map(str, arguments)]
        started = time.monotonic()
        result = subprocess.run(command, cwd=output, capture_output=True,
                                text=True, encoding="utf-8", errors="strict", timeout=timeout)
        (output / (name + ".stdout")).write_text(result.stdout, encoding="utf-8")
        (output / (name + ".stderr")).write_text(result.stderr, encoding="utf-8")
        report["checks"].append({"name": name, "command": command, "exit_code": result.returncode,
                                 "elapsed_seconds": round(time.monotonic() - started, 6)})
        print(result.stdout.strip(), flush=True)
        if result.returncode:
            raise RuntimeError(name + ": " + result.stderr[-4000:])

    try:
        report["size"] = inspect(candidate)
        if report["size"]["status"] != "PASS":
            raise RuntimeError("candidate failed complete-file PE size gate")
        check("first-use-launch", "verify_sh28_launch.py", "--compiler", candidate,
              "--source-project", HERE / "openc.project.json", "--output", output / "first-use-launch")
        check("model", "verify_sh28_workbench.py", "--compiler", candidate, "--output", output / "model")
        check("hosts", "verify_sh28_workbench_hosts.py", "--compiler", candidate,
              "--require-async", "--output", output / "hosts")
        check("diagnostics", "verify_sh28_workbench_diagnostics.py", "--compiler",candidate,"--output",output/"diagnostics")
        probe = output / "hosts/workbench.exe"
        if args.gui:
            check("copy-alone-ui", "verify_sh28_workbench_copyalone.py", "--executable", candidate,
                  "--probe-executable", probe, "--output", output / "copy-alone", *(["--offline"] if args.offline else []),timeout=180)
            copied_report=json.loads((output/"copy-alone/copy-alone-ui.json").read_text(encoding="utf-8"))
            if copied_report.get("status") != "PASS" or copied_report.get("sha256") != report["sha256"]:
                raise ValueError("copy-alone report failed or compiler identity differs")
            report["product_qualification"] = complete(
                copied_report["product_qualification"], output/"model/model-evidence.json", report["sha256"])
            if args.offline:
                if copied_report.get("status")!="PASS" or copied_report.get("offline_required") is not True or copied_report.get("network_isolation_asserted") is not True:raise RuntimeError("copy-alone UI did not pass required network isolation")
                require_offline_pass(copied_report.get("offline"),output/"copy-alone/openc.exe",report["sha256"])
                report["offline"]=copied_report["offline"];report["network_isolation_asserted"]=True
        else:
            copied = output / "copy-alone"
            copied.mkdir()
            executable = copied / "openc.exe"
            shutil.copyfile(candidate, executable)
            report["initial_product_files"] = sorted(p.name for p in copied.iterdir())
            assert report["initial_product_files"] == ["openc.exe"]
            with (offline_copied_executable(executable,output/"copy-alone-offline") if args.offline else nullcontext(None)) as isolation:
                check("tui", "verify_sh28_workbench_tui.py", "--executable", executable,
                      "--integration", "--source-argument", "--projects", "--output", copied / "tui")
                check("plain-repl", "verify_sh28_workbench_tui.py", "--executable", executable,
                      "--plain-repl", "--probe-executable", probe, "--output", copied / "repl")
            if args.offline:
                require_offline_pass(isolation,executable,report["sha256"])
                report["offline"]=isolation;report["network_isolation_asserted"]=True
        report["status"] = "PASS"
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.TimeoutExpired) as error:
        report["error"] = str(error)
        print(str(error), file=sys.stderr)
    finally:
        if args.offline and (output/"copy-alone-offline/report.json").exists():
            report["offline"]=json.loads((output/"copy-alone-offline/report.json").read_text(encoding="utf-8"))
        (output / "ui-ci.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], "report": str(output / "ui-ci.json")}), flush=True)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
