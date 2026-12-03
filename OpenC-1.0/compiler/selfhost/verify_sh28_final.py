"""Run the SH-28 matrix on one immutable compiler and a frozen checkout.

--freeze-source writes an inventory before the final build. Qualification
requires that inventory, its fingerprint, the compiler's SHA-256, and the
20-generation build report. It never bootstraps or selects a compiler itself.
Every command and failure is retained. A selected subset is diagnostic evidence
and cannot pass final qualification. Publication is a separate owner action.
"""
from __future__ import annotations

import argparse
from dataclasses import dataclass
import glob
import hashlib
import json
import os
import re
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
SELFHOST = ROOT / "compiler/selfhost"
MIB = 1024 * 1024
DIRECTORY_REPORTS = {
    "cli-regression": "sh9-cli-verification.json",
    "project-regression": "sh10-project-workflow-verification.json",
    "lsp": "sh11-lsp-verification.json",
    "semantic-lsp": "sh12-semantic-lsp-verification.json",
}


def sha(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        while chunk := stream.read(MIB):
            digest.update(chunk)
    return digest.hexdigest()


def write(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def source_inventory(root: Path) -> dict:
    repo = root.parent
    result = subprocess.run(["git", "-C", str(repo), "ls-files", "-cz", "--others", "--exclude-standard"],
                            capture_output=True, check=True)
    names = sorted(set(name.decode("utf-8") for name in result.stdout.split(b"\0") if name))
    inputs = []
    for name in names:
        path = repo / name
        if not path.is_file() or path.is_symlink():
            raise ValueError(f"missing or symbolic frozen input: {name}")
        inputs.append({"path": name, "bytes": path.stat().st_size, "sha256": sha(path)})
    fingerprint = hashlib.sha256(json.dumps(inputs, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
    revision = subprocess.run(["git", "-C", str(repo), "rev-parse", "HEAD"],
                              capture_output=True, check=True, text=True).stdout.strip()
    return {"schema": "openc.sh28.frozen_source.v1", "fingerprint": fingerprint,
            "revision": revision, "inputs": inputs,
            "scope": "all tracked and nonignored untracked repository files, raw bytes"}


def validate_identity(root: Path, compiler: Path, expected_sha: str, freeze: dict, expected_source: str) -> None:
    if len(expected_sha) != 64 or sha(compiler) != expected_sha.lower():
        raise ValueError("compiler SHA-256 differs from supplied final identity")
    current = source_inventory(root)
    if (freeze.get("schema") != current["schema"] or freeze.get("fingerprint") != expected_source
            or current["fingerprint"] != expected_source or freeze.get("inputs") != current["inputs"]
            or freeze.get("revision") != current["revision"]):
        raise ValueError("checkout differs from the frozen source inventory/fingerprint")


def validate_chain(report: dict, compiler_sha: str, root: Path) -> list[str]:
    root = root.resolve(strict=True)
    errors = []
    full = report.get("full_build", report)
    stages = full.get("stages", [])
    if report.get("status") != "PASS" or full.get("status") != "PASS" or len(stages) != 20:
        errors.append("strict twenty-generation PASS report required")
    if [row.get("generation") for row in stages] != list(range(1, 21)):
        errors.append("generation sequence is not exactly 1..20")
    for index, row in enumerate(stages):
        measurement = row.get("measurement", {})
        size = row.get("size", {})
        if (measurement.get("exit_code") != 0 or any(measurement.get(key, True) for key in
                ("memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated"))
                or size.get("status") != "PASS" or size.get("bytes", 13 * MIB) > 12 * MIB):
            errors.append(f"generation {index + 1} lacks passing guard/size evidence")
        if (measurement.get("job_assigned_before_child_execution") is not True
                or measurement.get("peak_private_bytes", 257 * MIB) > 256 * MIB
                or measurement.get("peak_job_private_bytes", 257 * MIB) > 256 * MIB
                or measurement.get("peak_working_set_bytes", 65 * MIB) > 64 * MIB):
            errors.append(f"generation {index + 1} exceeds or lacks native 256/64 MiB measurements")
        if index >= 1 and size.get("sha256") != compiler_sha:
            errors.append(f"generation {index + 1} differs from the supplied shipping binary")
    # Bind the built snapshot to current frozen authored inputs, not merely HEAD.
    project_path = Path(full.get("project", ""))
    try:
        project = json.loads(project_path.read_text(encoding="utf-8"))
        snapshot = project_path.parent / "snapshot"
        actual = set()
        for values in project["modules"].values():
            for name in values:
                path = (project_path.parent / name).resolve(strict=True)
                relative = path.relative_to(snapshot.resolve(strict=True))
                if sha(path) != sha(root / relative):
                    errors.append(f"built snapshot differs from frozen source: {relative.as_posix()}")
                actual.add(relative.as_posix())
        canonical = root / "compiler/selfhost/openc.project.json"
        declared = json.loads(canonical.read_text(encoding="utf-8"))
        required = {(canonical.parent / name).resolve().relative_to(root).as_posix()
                    for values in declared["modules"].values() for name in values}
        if actual != required:
            errors.append("built snapshot membership differs from the canonical compiler project")
    except (OSError, ValueError, KeyError, TypeError) as error:
        errors.append(f"cannot bind bootstrap snapshot: {error}")
    return errors


@dataclass
class Gate:
    name: str
    command: list[str]
    report_glob: str | None = None
    policy: str = "exit"
    timeout: int = 900
    private_mib: int | None = 256
    working_set_mib: int | None = 64
    private_scope: str = "verification Job including test machinery"


def gates(root: Path, compiler: Path, output: Path, baseline: Path | None = None, source_project: Path | None = None) -> list[Gate]:
    py = sys.executable
    s = root / "compiler/selfhost"
    def command(script, *args):
        return [py, str(s / script), *map(str, args)]
    def gate(name, script, *extra, report="report.json", policy="exit", **kwargs):
        dest = output / name
        return Gate(name, command(script, "--compiler", compiler, "--output", dest, *extra),
                    str(dest / report) if report else None, policy, **kwargs)
    result = [
        Gate("native-conformance", [str(compiler), "validate", f"--manifest={root / 'conformance/fixtures/MANIFEST.json'}",
             f"--output={output / 'native-conformance.json'}"], str(output / "native-conformance.json"), "conformance", 1200),
        Gate("worker", command("verify_sh28_worker.py", "--compiler", compiler, "--output", output / "worker.json"), str(output / "worker.json"), "status"),
        Gate("evaluator", command("verify_sh28_eval.py", "--compiler", compiler, "--work", output / "evaluator"),
             str(output / "evaluator/report.json"), "evaluator", 1200),
        gate("core-differential", "verify_sh28_core_differential.py", report="*/report.json", policy="core", timeout=7200),
        gate("hosted-differential", "verify_sh28_eval_hosted.py", report="result.json", policy="hosted", timeout=2400),
        gate("module-graph-windows", "verify_sh28_eval_modules.py", "--evaluator", compiler, "--canonical-hosted", report="result.json", policy="modules", timeout=2400),
        gate("out-forward", "verify_sh28_out_forward.py", policy="status"),
        gate("native-semantics", "verify_sh28_native_semantics.py", report="*/report.json", policy="passed"),
        gate("native-outputs", "verify_sh28_native_outputs.py", policy="status"),
        gate("native-cleanup", "verify_sh28_native_cleanup.py", policy="status"),
        gate("native-cleanup-coff", "verify_sh28_native_cleanup.py", "--module-coff", policy="status"),
        gate("slice-ranges", "verify_sh28_slice_ranges.py", policy="status"),
        gate("reachability", "verify_sh28_reachability.py", policy="status"),
        gate("switch", "verify_sh28_switch.py", policy="status"),
        gate("initialization", "verify_sh28_initialization.py", policy="status"),
        gate("compound-assignments", "verify_sh28_compound_assignments.py", policy="status"),
        gate("ref-values", "verify_sh28_ref_values.py", report="*/report.json", policy="passed"),
        gate("resource-fields", "verify_sh28_resource_field_transfers.py", report="*/report.json", policy="passed"),
        gate("worker-resources", "verify_sh28_resources.py", policy="status", private_mib=512, working_set_mib=None),
        gate("embedded-content", "verify_sh28_content.py", report="content-result.json", policy="status"),
        gate("content-cache-coff", "verify_sh28_content_cache.py", report="cache-result.json", policy="status"),
        gate("console-layout", "verify_sh28_console_layout.py", report="console-layout-result.json", policy="status"),
        gate("content-copy-alone", "verify_sh28_content_standalone.py", "--offline", report="content-standalone-result.json", policy="offline"),
        gate("windows-backend", "verify_sh28_windows_backend.py", report="result.json", policy="status"),
        Gate("workbench-full", command("verify_sh28_workbench_ci.py", "--executable", compiler,
             "--output", output / "workbench-full", "--gui", "--offline"),
             str(output / "workbench-full/ui-ci.json"), "ui_ci", 1200, 512, None),
        Gate("workbench-headless", command("verify_sh28_workbench_ci.py", "--executable", compiler,
             "--output", output / "workbench-headless", "--offline"),
             str(output / "workbench-headless/ui-ci.json"), "offline", 1200, 512, None),
        gate("script-cli", "verify_sh28_script_cli.py", "--offline", policy="offline"),
        Gate("source-inventory", command("verify_sh28_source_inventory.py", "--root", root, "--require-plan",
             "--output", output / "source-inventory.json"), str(output / "source-inventory.json"), "status"),
    ]
    for name, verb in (("pe-coff-audit", "pe-coff-audit"), ("com-winrt-audit", "com-winrt-audit")):
        result.append(Gate(name, [str(compiler), verb, f"--root={root}",
            f"--artifacts={output / (name + '-artifacts')}", f"--output={output / (name + '.json')}"],
            str(output / (name + ".json")), "status", 1800))
    # Both executable roles use exactly the supplied candidate. No project fallback.
    core = next(g for g in result if g.name == "core-differential")
    core.command = command("verify_sh28_core_differential.py", "--native", compiler, "--script", compiler,
                           "--entry-mode", "module-source", "--no-project-fallback", "--jobs", "1", "--output", output / core.name)
    for name, script in (("abi-x64", "verify_sh15_windows_x64.py"), ("pe-runtime", "verify_sh16_pe_runtime.py"),
                         ("winmd", "verify_sh17_winmd_projection.py"), ("windows-modules", "verify_sh18_windows_modules.py"),
                         ("native-scalars", "verify_sh19_native_scalars.py"), ("cli-regression", "verify_sh9_cli.py"),
                         ("project-regression", "verify_sh10_project_workflow.py"), ("lsp", "verify_sh11_lsp.py"),
                         ("semantic-lsp", "verify_sh12_semantic_lsp.py")):
        # These older verifiers take a directory, unlike the SH15+ file reports.
        destination = output / name if name in DIRECTORY_REPORTS else output / (name + ".json")
        cmd = [py, str(root / "scripts" / script), "--compiler", str(compiler), "--output", str(destination)]
        if name == "abi-x64": cmd.append("--enforce")
        if name in ("pe-runtime", "native-scalars"): cmd.append("--current-runtime")
        if name == "windows-modules": cmd.append("--native-only")
        result.append(Gate(name, cmd, str(destination / DIRECTORY_REPORTS[name]) if name in DIRECTORY_REPORTS else str(destination), "exit", 1800))
    for name, script in (("argument-snapshot", "verify_sh27_argument_snapshot.py"),
                         ("array-initializers", "verify_sh27_array_initializers.py"),
                         ("indexed-bindings", "verify_sh27_indexed_bindings.py"),
                         ("integer-boundaries", "verify_sh27_integer_boundaries.py"),
                         ("statement-handoff", "verify_sh27_statement_handoff.py"),
                         ("native-worker-pool", "verify_sh27_worker_pool.py")):
        result.append(Gate(name, command(script, "--compiler", compiler, "--output", output / (name + ".json")),
                           str(output / (name + ".json")), "exit", 1800))
    next(g for g in result if g.name == "integer-boundaries").command.append("--current-cleanup")
    next(g for g in result if g.name == "statement-handoff").command.append("--current-contract")
    for script in ("test_native_object_cache.py", "test_native_object_cache_retry.py", "test_cache_file_hash.py",
                   "verify_sh27_hash_context.py", "test_native_frontend_edges.py", "test_coff_hash_fallback.py", "test_coff_bounded_reader.py",
                   "test_frontend_publication.py"):
        name = script.removesuffix(".py")
        result.append(Gate(name, command(script, compiler, "--report", output / (name + ".json")),
                           str(output / (name + ".json")), "exit", 2400))
    from benchmark_sh27_production import CACHE_WRITER_CONCURRENCY
    cache_gate = next(g for g in result if g.name == "test_native_object_cache")
    cache_gate.private_mib = 256 * (1 + CACHE_WRITER_CONCURRENCY)
    cache_gate.private_scope = (f"aggregate: 256 MiB verifier allowance plus {CACHE_WRITER_CONCURRENCY} concurrent "
                               "compiler Jobs, each independently guarded at 256 MiB private / 64 MiB WS")
    for script in ("test_module_coff_set.py", "test_coff_relocation_targets.py"):
        result.append(Gate(script.removesuffix(".py"), command(script, compiler), timeout=600))
    # Production budgets are per compiler, including parallel comparator lanes.
    # The nested harness enforces each corpus/native-workflow contract itself.
    performance = gate("native-performance", "verify_sh28_native_performance.py", policy="status", timeout=10800, private_mib=None, working_set_mib=None)
    if baseline:
        performance.command += ["--baseline", str(baseline)]
    result.append(performance)
    result.append(gate("reproducible-packages", "verify_sh28_packages.py", policy="status", timeout=2400))
    if source_project is not None:
        next(g for g in result if g.name == "native-worker-pool").command += ["--source-project", str(source_project)]
        next(g for g in result if g.name == "integer-boundaries").command += ["--source-project", str(source_project)]
        next(g for g in result if g.name == "statement-handoff").command += ["--source-project", str(source_project)]
        for name in ("test_native_object_cache", "test_native_object_cache_retry", "test_cache_file_hash", "test_coff_hash_fallback", "test_frontend_publication", "native-performance"):
            next(g for g in result if g.name == name).command += ["--source-project", str(source_project)]
    return result


def report_errors(value: dict, policy: str) -> list[str]:
    if policy == "exit":
        # A report that explicitly says FAIL is never overridden by exit zero.
        return ["report explicitly failed"] if value.get("status") == "FAIL" or value.get("passed") is False else []
    if policy == "conformance":
        rows = value.get("results", [])
        return [] if len(rows) == 278 and all(row.get("passed") is True for row in rows) else ["expected 278 passing native fixtures"]
    if policy == "passed":
        return [] if value.get("passed") is True else ["report passed is not true"]
    if policy == "evaluator":
        errors = []
        rows = value.get("tests", [])
        if len(rows) != 144 or any(row.get("passed") is not True for row in rows):
            errors.append("expected all 144 evaluator and persistent-session checks")
        if value.get("same_binary") is not True or value.get("artifacts_unchanged") is not True:
            errors.append("evaluator did not preserve the one compiler identity")
        identity = value.get("compiler_sha256", "")
        if len(identity) != 64 or value.get("executable_sha256") != identity:
            errors.append("evaluator and native oracle hashes differ or are absent")
        return errors
    if policy == "core":
        errors = []
        for field in ("strict_pass", "qualification_pass", "same_binary", "artifacts_unchanged", "inputs_unchanged"):
            if value.get(field) is not True: errors.append(f"Core {field} is not true")
        if value.get("partial") is not False: errors.append("Core matrix was partial")
        for field in ("required_hosted_api_gaps", "ir_without_passing_full_program", "rules_without_passing_fixture", "diagnostic_gaps"):
            if value.get(field, ["missing"]): errors.append(f"Core unresolved {field}")
        return errors
    errors = [] if value.get("status") == "PASS" else ["report status is not PASS"]
    if policy == "offline":
        errors += offline_errors(value)
    if policy == "hosted":
        if value.get("complete_hosted_api_coverage") is not True:
            errors.append("Hosted API coverage is incomplete")
        if value.get("coverage_gaps", ["missing"]): errors.append("Hosted coverage gaps remain")
        if value.get("same_binary") is not True: errors.append("Hosted did not preserve the one compiler identity")
        if value.get("cross_cell_ownership_verified") is not True: errors.append("Hosted cross-cell resource ownership not verified")
    if policy == "modules":
        if value.get("same_binary") is not True: errors.append("module graph evaluator differs from shipping compiler")
        if value.get("cross_source_execution_verified") is not True: errors.append("cross-source execution not verified")
        if value.get("complete_windows_api_coverage") is not True: errors.append("public Windows modules not verified")
        if value.get("source_context_ownership_verified") is not True: errors.append("source context/resource ownership not verified")
        if value.get("coverage_gaps", ["missing"]): errors.append("module graph/Windows coverage gaps remain")
    if policy == "ui_ci":
        from verify_sh28_workbench_qualification import CONTRACT, GENERATED_LIMITS
        errors += offline_errors(value)
        if value.get("gui_required") is not True: errors.append("full GUI qualification was not requested")
        if (len(value.get("checks", [])) != 4 or
                {c.get("name") for c in value.get("checks", [])} != {"model", "hosts", "diagnostics", "copy-alone-ui"}):
            errors.append("full shared model, owned hosts, diagnostics and copied-alone GUI/TUI/plain REPL suite required")
        # Behavioral UI success is distinct from the plan's frozen resource,
        # latency and generated-program budget evidence. Missing observations
        # must remain mandatory failures rather than an implied pass.
        qualification = value.get("product_qualification", {})
        if qualification.get("frozen_budgets") is not True:
            errors.append("product resource/latency/generated-program budgets lack frozen evidence")
        expected_contract_sha = hashlib.sha256(json.dumps(CONTRACT, sort_keys=True).encode()).hexdigest()
        if (qualification.get("budget_contract") != CONTRACT or
                qualification.get("budget_contract_sha256") != expected_contract_sha):
            errors.append("product budget contract differs from the frozen harness contract")
        observations = qualification.get("observations", {})
        for field, limit in (("idle_parent_private_bytes", 64 * MIB),
                             ("worker_peak_private_bytes", 128 * MIB),
                             ("process_tree_peak_private_bytes", 512 * MIB),
                             ("input_response_p95_ms", 50), ("cancellation_ack_p95_ms", 250),
                             ("warm_evaluation_max_ms", 100)):
            number = observations.get(field)
            if not isinstance(number, (int, float)) or isinstance(number, bool) or not 0 <= number <= limit:
                errors.append("product observation missing or over budget: " + field)
        for shape, frozen_limit in GENERATED_LIMITS.items():
            actual = qualification.get("generated_program_bytes", {}).get(shape)
            limit = qualification.get("generated_program_limits", {}).get(shape)
            # The report states the contract; it cannot choose the bound used
            # to judge its own measured output, even with frozen_budgets=true.
            if type(actual) is not int or type(limit) is not int or limit != frozen_limit or not 0 < actual <= frozen_limit:
                errors.append("generated-program frozen budget evidence missing: " + shape)
        for field in ("vt_declared_features_covered", "long_session_stability_verified"):
            if qualification.get(field) is not True:
                errors.append("product coverage unverified: " + field)
    if policy == "ui":
        if value.get("plain_repl_codepage_checked") is not True: errors.append("plain REPL codepage gate missing")
        if {c.get("interface") for c in value.get("checks", [])} != {"gui", "tui", "plain-repl"}:
            errors.append("both integrated interfaces and plain REPL must execute")
    return errors


def offline_errors(value: dict) -> list[str]:
    evidence = value.get("offline", {})
    errors = []
    if value.get("network_isolation_asserted") is not True or evidence.get("network_isolation_asserted") is not True:
        errors.append("copied executable network isolation was not asserted")
    if evidence.get("status") != "PASS" or evidence.get("cleanup_verified") is not True:
        errors.append("offline active verification and exact-rule cleanup did not pass")
    if "error" in evidence or "cleanup_error" in evidence:
        errors.append("offline evidence records an operation or cleanup error")
    identity = value.get("compiler_sha256", value.get("sha256"))
    if not identity or evidence.get("sha256") != identity:
        errors.append("offline copied executable identity differs from candidate")
    rule_names=[]
    for operation in ("create", "verify", "remove"):
        row = evidence.get(operation, {})
        response=row.get("response",{})
        if type(row.get("exit_code")) is not int or row["exit_code"] != 0 or response.get("status") != "PASS":
            errors.append("offline operation lacks passing evidence: " + operation)
        rule=response.get("rule_name","");rule_names.append(rule)
        if not re.fullmatch(r"OpenC-SH28-Offline-[0-9a-f]{32}",rule) or response.get("operation")!=operation or str(response.get("program","")).casefold()!=str(evidence.get("program","")).casefold():
            errors.append("offline operation rule/executable identity differs: "+operation)
        if operation in ("create","verify"):
            active=response.get("evidence",{})
            if active.get("sha256")!=identity or active.get("rule_name")!=rule or str(active.get("program","")).casefold()!=str(evidence.get("program","")).casefold():
                errors.append("offline active verification evidence differs: "+operation)
    if len(set(rule_names))!=1:
        errors.append("offline create/verify/remove name different rules")
    if evidence.get("remove",{}).get("response",{}).get("rule_absent_from_active_and_persistent_stores") is not True:
        errors.append("offline unique rule absence was not verified in active and persistent stores")
    return errors


def run_gate(gate: Gate, output: Path) -> dict:
    from windows_process_measure import run_measured
    record = {"name": gate.name, "command": gate.command, "status": "FAIL", "errors": [],
              "limits": {"private_bytes": gate.private_mib * MIB if gate.private_mib else None,
                         "working_set_bytes": gate.working_set_mib * MIB if gate.working_set_mib else None,
                         "private_scope": gate.private_scope}}
    started = time.monotonic()
    try:
        if gate.report_glob and glob.glob(gate.report_glob):
            raise ValueError("report destination already exists; fresh evidence required")
        if len(gate.command) > 1 and gate.command[0] == sys.executable and not Path(gate.command[1]).is_file():
            raise ValueError("required verifier has not been integrated: " + gate.command[1])
        observation = run_measured(gate.command, cwd=ROOT, sample_interval=.01,
            max_private_bytes=gate.private_mib * MIB if gate.private_mib else None,
            max_working_set_bytes=gate.working_set_mib * MIB if gate.working_set_mib else None,
            max_captured_output_bytes=8 * MIB, timeout_seconds=gate.timeout)
        record["measurement"] = observation
        (output / (gate.name + ".stdout")).write_text(observation["stdout"], encoding="utf-8")
        (output / (gate.name + ".stderr")).write_text(observation["stderr"], encoding="utf-8")
        if observation["exit_code"] != 0: record["errors"].append(f"exit {observation['exit_code']}")
        for key in ("memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated"):
            if observation[key]: record["errors"].append(key)
        if gate.report_glob:
            reports = sorted(Path(p) for p in glob.glob(gate.report_glob))
            if len(reports) != 1:
                record["errors"].append(f"expected exactly one fresh report, found {len(reports)}")
            else:
                if not reports[0].is_file():
                    raise ValueError("expected a JSON report file, found a directory: " + str(reports[0]))
                value = json.loads(reports[0].read_text(encoding="utf-8-sig"))
                if not isinstance(value, dict):
                    raise ValueError("expected a JSON report object: " + str(reports[0]))
                record["report"] = {"path": str(reports[0]), "sha256": sha(reports[0])}
                record["errors"] += report_errors(value, gate.policy)
    except (OSError, ValueError, RuntimeError, KeyError, TypeError, AttributeError, subprocess.SubprocessError) as error:
        record["errors"].append(str(error))
    record["elapsed_seconds"] = round(time.monotonic() - started, 6)
    record["status"] = "FAIL" if record["errors"] else "PASS"
    write(output / (gate.name + "-gate.json"), record)
    print(record["status"], gate.name, "; ".join(record["errors"]), flush=True)
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, required=True, help="fresh evidence directory")
    parser.add_argument("--freeze-source", action="store_true")
    parser.add_argument("--diagnostic-current", action="store_true", help="run current gates on one supplied candidate without final freeze/20-generation eligibility")
    parser.add_argument("--compiler", type=Path)
    parser.add_argument("--sha256")
    parser.add_argument("--source-freeze", type=Path)
    parser.add_argument("--source-fingerprint")
    parser.add_argument("--bootstrap-report", type=Path)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--only", action="append", default=[], help="diagnostic subset; cannot pass full matrix")
    parser.add_argument("--list-gates", action="store_true")
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    output = args.output.resolve()
    if args.list_gates:
        print(json.dumps([g.name for g in gates(root, args.compiler or Path("openc.exe"), output)], indent=2))
        return 0
    output.mkdir(parents=True, exist_ok=False)
    if args.freeze_source:
        frozen = source_inventory(root)
        write(output / "source-freeze.json", frozen)
        print(frozen["fingerprint"])
        return 0
    report = {"schema": "openc.sh28.final_matrix.v1", "status": "FAIL", "milestone_complete": False,
              "code_qualification_complete": False,
              "remaining_code_qualification_gates": ["two independent clean final-source complete-matrix jobs and their passing identity comparison"],
              "target": "windows-x86_64", "gates": [], "preflight_errors": [],
              "remaining_release_gates": ["two independent clean final-source complete-matrix jobs",
                  "owner-authorized publication and exact download-back hashes"],
              "measurement_note": "Native bootstrap retains 256 MiB private/64 MiB WS. Most verifier Jobs also use those limits including test machinery; UI/process-tree uses 512 MiB. Worker resource verifier enforces its nested 128 MiB Job before resume. Production performance has per-compiler corpus guards, without an aggregate memory guard that would incorrectly combine parallel comparator lanes.",
              "partial": bool(args.only) or args.diagnostic_current}
    report["diagnostic"] = args.diagnostic_current
    report["qualification_eligible"] = not args.diagnostic_current and not args.only
    try:
        if not all((args.compiler, args.sha256, args.bootstrap_report)):
            raise ValueError("--compiler, --sha256 and --bootstrap-report are required")
        if not args.diagnostic_current and not all((args.source_freeze, args.source_fingerprint)):
            raise ValueError("final qualification also requires --source-freeze and --source-fingerprint")
        compiler = args.compiler.resolve(strict=True)
        if args.diagnostic_current:
            if sha(compiler) != args.sha256.lower(): raise ValueError("compiler SHA-256 differs")
            freeze = source_inventory(root)
            args.source_fingerprint = freeze["fingerprint"]
            report["evidence_scope"] = "DIAGNOSTIC_ONE_CANDIDATE_NOT_FROZEN_FINAL_SOURCE"
        else:
            freeze = json.loads(args.source_freeze.read_text(encoding="utf-8-sig"))
            validate_identity(root, compiler, args.sha256, freeze, args.source_fingerprint)
        from sh28_size_budget import inspect
        report["compiler"] = inspect(compiler)
        if report["compiler"]["status"] != "PASS": raise ValueError("complete shipping PE violates 12 MiB/PE gate")
        report["source_fingerprint"] = args.source_fingerprint
        report["revision"] = freeze["revision"]
        report["asset_bundle"] = {"path": "compiler/selfhost/sh28_content_manifest.json", "sha256": sha(root / "compiler/selfhost/sh28_content_manifest.json")}
        build = json.loads(args.bootstrap_report.read_text(encoding="utf-8-sig"))
        if args.diagnostic_current:
            full = build.get("full_build", build)
            if full.get("status") != "PASS" or not full.get("stages") or full["stages"][-1].get("size", {}).get("sha256") != args.sha256:
                raise ValueError("diagnostic bootstrap report does not identify this passing candidate")
            project = Path(full["project"])
            snapshot = project.parent / "snapshot"
            inputs = [{"path": p.relative_to(snapshot).as_posix(), "sha256": sha(p)} for p in sorted(snapshot.rglob("*")) if p.is_file()]
            if not inputs: raise ValueError("diagnostic candidate source snapshot is missing")
            report["candidate_source_snapshot"] = {"project": str(project), "inputs": inputs,
                "fingerprint": hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()}
        else:
            errors = validate_chain(build, args.sha256, root)
            if errors: raise ValueError("; ".join(errors))
        report["bootstrap_report"] = {"path": str(args.bootstrap_report.resolve()), "sha256": sha(args.bootstrap_report)}
        selected = gates(root, compiler, output, args.baseline.resolve(strict=True) if args.baseline else None,
                         Path(build.get("full_build", build)["project"]).resolve(strict=True))
        unknown = set(args.only) - {g.name for g in selected}
        if unknown: raise ValueError("unknown selected gates: " + ", ".join(sorted(unknown)))
        for gate in selected:
            if args.only and gate.name not in args.only: continue
            if args.diagnostic_current:
                if sha(compiler) != args.sha256.lower(): raise ValueError("diagnostic compiler changed during matrix")
            else:
                validate_identity(root, compiler, args.sha256, freeze, args.source_fingerprint)
            row = run_gate(gate, output)
            row["compiler_sha256"] = args.sha256
            row["source_fingerprint"] = args.source_fingerprint
            report["gates"].append(row)
            write(output / "final-matrix.json", report)
        if args.diagnostic_current:
            if sha(compiler) != args.sha256.lower(): raise ValueError("diagnostic compiler changed during matrix")
            report["checkout_changed_during_diagnostic_run"] = source_inventory(root)["fingerprint"] != freeze["fingerprint"]
        else:
            validate_identity(root, compiler, args.sha256, freeze, args.source_fingerprint)
        report["failed_gates"] = [r["name"] for r in report["gates"] if r["status"] != "PASS"]
        if not report["failed_gates"] and args.diagnostic_current: report["status"] = "DIAGNOSTIC_PASS"
        elif not report["failed_gates"] and not report["partial"]: report["status"] = "PASS"
        elif not report["failed_gates"]: report["status"] = "PARTIAL"
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["preflight_errors"].append(str(error))
    report["matrix_qualification_passed"] = report["status"] == "PASS"
    write(output / "final-matrix.json", report)
    print(json.dumps({key: report[key] for key in ("status", "preflight_errors", "partial")}, indent=2))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
