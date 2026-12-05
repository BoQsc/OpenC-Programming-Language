"""Qualify all SH-29 gates on one built executable and frozen source snapshot.

No subset/skip switches: a partial run cannot pass this final qualification.
Publication and hosted execution are separate actions.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time

from sh28_size_budget import inspect
from verify_sh28_final import source_inventory

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
MIB = 1024 * 1024


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def validate_build(report_path: Path, candidate: Path, digest: str) -> dict:
    report = json.loads(report_path.read_text(encoding="utf-8"))
    full = report.get("full_build", report)
    if report.get("status") != "PASS" or full.get("status") != "PASS":
        raise ValueError("native bootstrap did not pass")
    stages = full.get("stages", [])
    if len(stages) < 3 or full.get("byte_exact_fixed_point") is not True:
        raise ValueError("at least three generations and a byte-exact fixed point are required")
    for stage in stages:
        measured = stage["measurement"]
        if measured.get("exit_code") != 0 or any(measured.get(k, True) for k in (
                "memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated")):
            raise ValueError("a native build stage lacks passing bounded measurements")
        if measured.get("job_assigned_before_child_execution") is not True:
            raise ValueError("native stage was not guarded before execution")
        if measured.get("peak_private_bytes", 257 * MIB) > 256 * MIB or measured.get("peak_working_set_bytes", 65 * MIB) > 64 * MIB:
            raise ValueError("native compiler build exceeded the 256/64 MiB budgets")
        if stage["size"].get("status") != "PASS":
            raise ValueError("a build stage violated the full executable size limit")
    if any(stage["size"]["sha256"] != digest for stage in stages[-2:]):
        raise ValueError("final fixed-point stages do not match the supplied candidate")
    project_path = Path(full["project"])
    project = json.loads(project_path.read_text(encoding="utf-8"))
    snapshot = project_path.parent / "snapshot"
    actual = set()
    for members in project["modules"].values():
        for member in members:
            path = (project_path.parent / member).resolve(strict=True)
            relative = path.relative_to(snapshot.resolve(strict=True))
            if sha(path) != sha(ROOT / relative):
                raise ValueError("built source differs from frozen checkout: " + str(relative))
            actual.add(relative.as_posix())
    canonical_path = HERE / "openc.project.json"
    canonical = json.loads(canonical_path.read_text(encoding="utf-8"))
    expected = {(HERE / member).resolve().relative_to(ROOT).as_posix()
                for members in canonical["modules"].values() for member in members}
    if actual != expected:
        raise ValueError("build snapshot membership differs from canonical compiler project")
    return {"status": "PASS", "generations": len(stages), "fixed_point": True,
            "bootstrap_report_sha256": sha(report_path), "source_snapshot_files": len(actual),
            "candidate": str(candidate), "sha256": digest}


def validate_standard_authority() -> dict:
    result = {}
    for relative, start, end in (
            ("standard/core/OpenC_Core_Current.md", "# Terms", None),
            ("standard/native/OpenC_Native_Current.md", "## 1.", "## 8.")):
        published = subprocess.check_output(
            ["git", "show", "v1.1.0:OpenC-1.0/" + relative], cwd=ROOT.parent).decode("utf-8-sig").replace("\r\n", "\n")
        current = (ROOT / relative).read_text(encoding="utf-8-sig")
        def body(value):
            begin = value.index(start)
            return value[begin:] if end is None else value[begin:value.index(end, begin)]
        if body(published) != body(current):
            raise ValueError("SH-29 modified normative language/ABI authority: " + relative)
        result[relative] = {"status": "PASS", "baseline": "v1.1.0",
                            "normative_sha256": hashlib.sha256(body(current).encode()).hexdigest()}
    return result


def main(milestone="SH-29") -> int:
    if milestone not in ("SH-29", "SH-30"):
        raise ValueError("unsupported qualification milestone")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--freeze-source", action="store_true")
    parser.add_argument("--compiler", type=Path)
    parser.add_argument("--bootstrap-report", type=Path)
    parser.add_argument("--source-freeze", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    if args.freeze_source:
        write(output / "source-freeze.json", source_inventory(ROOT))
        print(milestone+" authored and generated inputs frozen")
        return 0
    if not all((args.compiler, args.bootstrap_report, args.source_freeze)):
        parser.error("qualification requires --compiler, --bootstrap-report and --source-freeze")
    compiler = args.compiler.resolve(strict=True)
    digest = sha(compiler)
    report = {"schema": "openc."+milestone.lower().replace("-", "")+".final_qualification.v1", "milestone":milestone,"status": "FAIL",
              "candidate": str(compiler), "sha256": digest, "checks": [],
              "publication_performed": False, "hosted_execution_claimed": False}
    report_path = output / "final-matrix.json"

    def gate(name: str, script: Path, *arguments, timeout=600):
        command = [sys.executable, str(script), *map(str, arguments)]
        started = time.monotonic()
        result = subprocess.run(command, cwd=ROOT, capture_output=True, timeout=timeout)
        (output / (name + ".stdout")).write_bytes(result.stdout)
        (output / (name + ".stderr")).write_bytes(result.stderr)
        record = {"name": name, "command": command, "exit_code": result.returncode,
                  "elapsed_seconds": round(time.monotonic() - started, 6), "candidate_sha256": digest}
        report["checks"].append(record)
        write(report_path, report)
        print(f"{name}: {'PASS' if result.returncode == 0 else 'FAIL'}", flush=True)
        if result.returncode:
            raise ValueError(name + ": " + (result.stderr + result.stdout)[-5000:].decode("utf-8", "replace"))
        if sha(compiler) != digest:
            raise ValueError("candidate changed during qualification")

    try:
        frozen = json.loads(args.source_freeze.read_text(encoding="utf-8"))
        report["source_fingerprint"] = frozen["fingerprint"]
        if source_inventory(ROOT)["fingerprint"] != frozen["fingerprint"]:
            raise ValueError("checkout changed after freeze")
        report["size"] = inspect(compiler)
        if report["size"]["status"] != "PASS":
            raise ValueError("candidate exceeds the complete-file size budget")
        report["build"] = validate_build(args.bootstrap_report.resolve(strict=True), compiler, digest)
        report["standard_authority"] = validate_standard_authority()
        gate("generated-reference", ROOT / "scripts/refresh_reference.py", "--check")
        gate("reference-links", ROOT / "scripts/check_reference_docs.py")
        gate("generation-negative-probes", ROOT / "scripts/test_sh29_reference_generation.py")
        if milestone == "SH-30":
            gate("learning-generation-negative-probes", ROOT / "scripts/test_sh30_reference_generation.py")
            gate("gui-harness-regressions", HERE / "test_sh30_gui_harness.py")
        gate("source-registration", HERE / "register_sh29_sources.py", "--check")
        gate("gui-foundation-contracts", HERE / "verify_gui_foundations.py", "--executable", compiler,
             "--embedded", "--output", output / "gui-foundations", timeout=180)
        gate("source-inventory", HERE / "verify_sh28_source_inventory.py", "--require-plan")
        gate("offline-reference-examples", HERE / "verify_sh29_reference.py", "--executable", compiler,
             "--output", output / "reference", "--offline", timeout=900)
        if milestone == "SH-30":
            gate("shared-example-execution", HERE / "verify_sh30_examples.py", "--executable", compiler,
                 "--example-report", output / "reference/reference.json", "--output", output / "shared-examples")
        gate("reference-gui", HERE / "verify_sh29_gui.py", "--executable", compiler,
             "--output", output / "gui", "--offline", timeout=300)
        if milestone == "SH-30":
            gate("learning-navigation", HERE / "verify_sh30_navigation.py", "--executable", compiler,
                 "--output", output / "navigation", "--offline", timeout=300)
        gate("workbench-regressions", HERE / "verify_sh28_workbench_ci.py", "--executable", compiler,
             "--output", output / "workbench", timeout=600)
        gate("first-run-gui", HERE / "verify_sh28_gui_ux.py", "--executable", compiler,
             "--output", output / "first-run", timeout=180)
        gate("design-v1-ui", HERE / "verify_sh31_ui.py", "--executable", compiler,
             "--output", output / "design-v1", timeout=180)
        gate("design-v1-repaint", HERE / "verify_sh31_repaint.py", "--executable", compiler,
             "--output", output / "repaint", timeout=180)
        gate("design-v1-scroll", HERE / "verify_sh31_scroll.py", "--executable", compiler,
             "--output", output / "scroll", timeout=180)
        gate("editor-commands", HERE / "verify_sh31_commands.py", "--executable", compiler,
             "--output", output / "commands", timeout=180)
        gate("tab-files-project-drag", HERE / "verify_sh31_tab_files.py", "--executable", compiler,
             "--output", output / "tab-files", timeout=180)
        gate("button-tooltips", HERE / "verify_sh31_tooltips.py", "--executable", compiler,
             "--output", output / "tooltips", timeout=180)
        gate("night-mode", HERE / "verify_sh31_night.py", "--executable", compiler,
             "--output", output / "night-mode", timeout=180)
        gate("night-mode-chrome", HERE / "verify_sh31_night_chrome.py", "--executable", compiler,
             "--output", output / "night-chrome", timeout=180)
        gate("night-mode-lifecycle", HERE / "verify_sh31_night_lifecycle.py", "--executable", compiler,
             "--output", output / "night-lifecycle", timeout=180)
        gate("large-document-typing", HERE / "verify_sh31_typing.py", "--executable", compiler,
             "--output", output / "typing", timeout=300)
        gate("reference-design", HERE / "verify_sh32_reference.py", "--executable", compiler,
             "--output", output / "reference-design", timeout=180)
        gate("reference-single-instance", HERE / "verify_sh32_reference_instance.py", "--executable", compiler,
             "--output", output / "reference-single-instance", timeout=180)
        gate("console-interactive-session", HERE / "verify_sh33_console.py", "--executable", compiler,
             "--output", output / "console-interactive-session", timeout=180)
        gate("ui-responsiveness", HERE / "verify_sh34_ui_responsiveness.py", "--executable", compiler,
             "--output", output / "ui-responsiveness", timeout=180)
        gate("first-visible-startup", HERE / "verify_sh34_startup.py", "--executable", compiler,
             "--output", output / "first-visible-startup", timeout=180)
        gate("full-launch", HERE / "verify_sh35_launch.py", "--executable", compiler,
             "--output", output / "full-launch", timeout=300)
        gate("window-transitions", HERE / "verify_sh36_transitions.py", "--executable", compiler,
             "--output", output / "window-transitions", timeout=180)
        gate("windows-integration", HERE / "verify_sh28_windows_integration.py", "--executable", compiler,
             "--output", output / "windows", timeout=300)
        if source_inventory(ROOT)["fingerprint"] != frozen["fingerprint"]:
            raise ValueError("authored/generated input changed during final qualification")
        report["source_unchanged"] = True
        report["status"] = "PASS"
        report["code_qualification_complete"] = True
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        report["error"] = str(error)
        print(str(error), file=sys.stderr)
    write(report_path, report)
    print(json.dumps({"status": report["status"], "report": str(report_path), "sha256": digest}))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
