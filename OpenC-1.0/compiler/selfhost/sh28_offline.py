"""Bounded network isolation for an exact, owned copy of the shipping EXE.

Windows Firewall policy is external qualification machinery, never a product
requirement. Every rule has a fresh name and exact executable path; this module
never changes profile settings, adapters, unrelated applications or rules.
"""
from __future__ import annotations
import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import subprocess
import shutil
import uuid

HELPER = Path(__file__).with_name("sh28_offline_rule.ps1")


def _operation(operation: str, request: Path, evidence: Path) -> dict:
    response = evidence / (operation + ".json")
    # pwsh -> Python -> powershell.exe inherits pwsh's module search path.
    # Resolve only the Windows inbox host/modules for this private child; never
    # alter the caller's environment or load incompatible PS7 Utility modules.
    windows_powershell = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0"
    environment = os.environ.copy()
    environment["PSModulePath"] = str(windows_powershell / "Modules")
    command = [str(windows_powershell / "powershell.exe"), "-NoLogo", "-NoProfile", "-NonInteractive",
               "-ExecutionPolicy", "Bypass", "-File", str(HELPER.resolve(strict=True)),
               "-Operation", operation, "-RequestPath", str(request),
               "-ResponsePath", str(response)]
    result = subprocess.run(command, capture_output=True, timeout=60, env=environment)
    record = {"operation": operation, "exit_code": result.returncode,
              "powershell_executable": command[0], "module_path": environment["PSModulePath"],
              "stdout": result.stdout.decode("utf-8", "replace"),
              "stderr": result.stderr.decode("utf-8", "replace")}
    if response.is_file():
        record["response"] = json.loads(response.read_text(encoding="utf-8-sig"))
    (evidence / (operation + "-process.json")).write_text(json.dumps(record, indent=2)+"\n", encoding="utf-8")
    if result.returncode or record.get("response", {}).get("status") != "PASS":
        raise RuntimeError("Offline rule " + operation + " failed: " +
                           str(record.get("response", {}).get("error", record["stderr"])))
    return record


@contextmanager
def offline_copied_executable(copied: Path, evidence: Path):
    """Yield mutable evidence; PASS is set only after active verification/cleanup.

    Callers must inspect the yielded record after this context exits. Setup,
    workload or cleanup failure propagates and must fail the containing gate.
    The evidence directory is a sibling of the copy-only product directory.
    """
    copied = copied.resolve(strict=True)
    if copied.name.lower() != "openc.exe":
        raise ValueError("Offline test requires the exact copied openc.exe")
    evidence = evidence.resolve()
    if evidence == copied.parent or copied.parent in evidence.parents:
        raise ValueError("Offline evidence must be outside the copy-only directory")
    evidence.mkdir(parents=True, exist_ok=False)
    identity = hashlib.sha256(copied.read_bytes()).hexdigest()
    request = {"rule_name": "OpenC-SH28-Offline-"+uuid.uuid4().hex,
               "program": str(copied), "owned_directory": str(copied.parent),
               "sha256": identity}
    request_path = evidence / "request.json"
    request_path.write_text(json.dumps(request, indent=2)+"\n", encoding="utf-8")
    record = {"schema":"openc.sh28.offline.v1", "status":"FAIL",
              "isolation":"Windows Firewall exact-program outbound block",
              "program":str(copied), "sha256":identity,
              "network_isolation_asserted":False, "cleanup_verified":False,
              "helper_sha256":hashlib.sha256(HELPER.read_bytes()).hexdigest()}
    created = False
    try:
        record["create"] = _operation("create", request_path, evidence)
        created = True
        record["network_isolation_asserted"] = True
        yield record
        record["verify"] = _operation("verify", request_path, evidence)
        if hashlib.sha256(copied.read_bytes()).hexdigest() != identity:
            raise RuntimeError("Copied executable changed during offline qualification")
    except BaseException as error:
        record["error"] = str(error)
        raise
    finally:
        try:
            # Cleanup also runs after setup fails: the helper checks exact
            # identity/path before removing only our unique rule, if present.
            record["remove"] = _operation("remove", request_path, evidence)
            record["cleanup_verified"] = True
            if created and "verify" in record and "error" not in record:
                record["status"] = "PASS"
        except BaseException as error:
            record["cleanup_error"] = str(error)
            raise
        finally:
            (evidence/"report.json").write_text(json.dumps(record,indent=2)+"\n",encoding="utf-8")


def helper_probe(source: Path, output: Path) -> dict:
    """Early host preflight only: rule lifecycle on a seed copy, never execute it."""
    source = source.resolve(strict=True)
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    copied_directory = output / "copy"
    copied_directory.mkdir()
    copied = copied_directory / "openc.exe"
    shutil.copyfile(source, copied)
    identity = hashlib.sha256(source.read_bytes()).hexdigest()
    report = {
        "schema": "openc.sh28.offline_helper_probe.v1", "status": "FAIL",
        "scope": "HELPER_PROBE_ONLY_NOT_SHIPPING_QUALIFICATION",
        "source_executable": str(source), "copied_executable": str(copied),
        "sha256": identity, "initial_product_files": sorted(p.name for p in copied_directory.iterdir()),
        "seed_executed": False, "shipping_qualification": False, "release_verdict": False,
    }
    evidence = output / "offline"
    try:
        if report["initial_product_files"] != ["openc.exe"] or hashlib.sha256(copied.read_bytes()).hexdigest() != identity:
            raise RuntimeError("Helper probe copy identity differs")
        # Enter verifies the actual active rule, exit re-verifies it and checks
        # exact-rule removal in both stores. There is intentionally no workload.
        with offline_copied_executable(copied, evidence) as isolation:
            report["offline"] = isolation
        if (isolation.get("status") != "PASS" or isolation.get("network_isolation_asserted") is not True
                or isolation.get("cleanup_verified") is not True):
            raise RuntimeError("Helper probe rule lifecycle did not pass")
        if hashlib.sha256(source.read_bytes()).hexdigest() != identity:
            raise RuntimeError("Helper probe source changed")
        report["status"] = "PASS"
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as error:
        report["error"] = str(error)
    finally:
        if (evidence / "report.json").is_file():
            report["offline"] = json.loads((evidence / "report.json").read_text(encoding="utf-8"))
        (output / "helper-probe.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description="Early offline helper rule-lifecycle probe; never shipping qualification.")
    parser.add_argument("--probe-executable", type=Path, required=True, help="retained seed; copied alone and never executed")
    parser.add_argument("--output", type=Path, required=True, help="fresh probe evidence directory")
    args = parser.parse_args()
    report = helper_probe(args.probe_executable, args.output)
    print(json.dumps({"status": report["status"], "scope": report["scope"],
                      "report": str(args.output.resolve() / "helper-probe.json")}), flush=True)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
