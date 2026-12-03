"""Bounded network isolation for an exact, owned copy of the shipping EXE.

Windows Firewall policy is external qualification machinery, never a product
requirement. Every rule has a fresh name and exact executable path; this module
never changes profile settings, adapters, unrelated applications or rules.
"""
from __future__ import annotations
from contextlib import contextmanager
import hashlib
import json
from pathlib import Path
import subprocess
import uuid

HELPER = Path(__file__).with_name("sh28_offline_rule.ps1")


def _operation(operation: str, request: Path, evidence: Path) -> dict:
    response = evidence / (operation + ".json")
    command = ["powershell.exe", "-NoLogo", "-NoProfile", "-NonInteractive",
               "-ExecutionPolicy", "Bypass", "-File", str(HELPER.resolve(strict=True)),
               "-Operation", operation, "-RequestPath", str(request),
               "-ResponsePath", str(response)]
    result = subprocess.run(command, capture_output=True, timeout=60)
    record = {"operation": operation, "exit_code": result.returncode,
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
