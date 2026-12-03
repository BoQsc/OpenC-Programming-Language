"""Protect SH-27 native throughput and run its complete pinned comparator gates.

Eleven alternated baseline/candidate pairs cover every fixed SH-27 native corpus
workload and the real file/allocation program. Each process builds and executes
a fresh program. Candidate median compile time must be <=1.05x baseline, with
no noise-floor waiver. Complete comparator/caching gates are separate recorded
commands; absent tools or incomplete runs fail rather than silently skip.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys

import benchmark_sh27_production as production
from windows_process_measure import run_measured
from sh28_sh27_baseline import LOCAL_BASELINE, EXPECTED_SHA256, EXPECTED_BYTES, validate as validate_baseline
from sh28_size_budget import inspect

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
MIB = 1024 * 1024
BASELINE = LOCAL_BASELINE


def snapshot_corpus(source: Path, destination: Path) -> dict:
    """Preserve the declared production contract byte for byte."""
    corpus = json.loads(source.read_text(encoding="utf-8"))
    production.validate_corpus(corpus)
    shutil.copyfile(source, destination)
    if production.sha256(source) != production.sha256(destination):
        raise ValueError("production corpus changed while copying")
    return corpus


def summary(rows):
    baseline = statistics.median(row["baseline"]["elapsed_seconds"] for row in rows)
    candidate = statistics.median(row["candidate"]["elapsed_seconds"] for row in rows)
    valid = all(row[side]["passed"] for row in rows for side in ("baseline", "candidate"))
    # A guard-killed compile duration is not a throughput sample. Do not expose
    # a plausible speedup from earlier termination, or filter failed pairs out.
    ratio = candidate / baseline if valid and baseline > 0 else None
    return {"baseline_median_seconds": baseline, "candidate_median_seconds": candidate,
            "candidate_to_baseline_ratio": ratio, "maximum_ratio": 1.05,
            "all_samples_correct_and_guarded": valid,
            "passed": ratio is not None and ratio <= 1.05}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--baseline", type=Path, default=BASELINE)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--pairs", type=int, default=11)
    parser.add_argument("--source-project", type=Path, help="exact candidate source snapshot for the compiler cache fixture")
    parser.add_argument("--diagnostic-no-comparators", action="store_true", help="development only: report remains PARTIAL")
    args = parser.parse_args()
    if not 1 <= args.pairs <= 31: parser.error("--pairs must be 1..31")
    compiler = args.compiler.resolve(strict=True)
    baseline = args.baseline.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    partial = args.pairs < 11 or args.diagnostic_no_comparators
    report = {"schema": "openc.sh28.native_performance.v1", "status": "FAIL", "partial": partial,
              "compiler": {"path": str(compiler), "sha256": production.sha256(compiler)},
              "baseline": {"path": str(baseline), "sha256": production.sha256(baseline),
                           "role": "qualified SH-27 v1.0.1 compiler",
                           "expected_sha256": EXPECTED_SHA256, "expected_bytes": EXPECTED_BYTES},
              "limits": {"native_workflow_private_bytes": 256 * MIB, "native_workflow_working_set_bytes": 64 * MIB,
                         "maximum_compile_median_ratio": 1.05, "minimum_pairs": 11},
              "order_policy": "baseline/candidate for even pair, candidate/baseline for odd pair",
              "protected_workloads": {}, "commands": [], "errors": []}

    def save():
        (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    def external(name, command, report_path, timeout=10800):
        row = {"name": name, "command": list(map(str, command)), "status": "FAIL"}
        try:
            # Parallel production lanes enforce corpus ceilings per compiler.
            # An aggregate tree cap would change that declared contract. Cache
            # workflows retain their nested strict 256/64 ceilings.
            result = run_measured(row["command"], cwd=ROOT, sample_interval=.01,
                max_private_bytes=None if name.endswith("comparators") else 512*MIB, max_working_set_bytes=None,
                max_captured_output_bytes=8*MIB, timeout_seconds=timeout)
            row["measurement"] = result
            (output / (name + ".stdout")).write_text(result["stdout"], encoding="utf-8")
            (output / (name + ".stderr")).write_text(result["stderr"], encoding="utf-8")
            value = json.loads(report_path.read_text(encoding="utf-8")) if report_path.is_file() else {}
            row["report"] = str(report_path)
            row["report_sha256"] = production.sha256(report_path) if report_path.is_file() else None
            passed = result["exit_code"] == 0 and not any(result[k] for k in
                ("memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated")) and bool(value)
            if name.endswith("comparators"):
                passed = passed and value.get("checks", {}).get("all_requested_compilers_present") is True
                passed = passed and value.get("claims", {}).get("broad_production_parity") is True
            else:
                passed = passed and value.get("status") == "PASS"
            row["status"] = "PASS" if passed else "FAIL"
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
            row["error"] = str(error)
        report["commands"].append(row)
        if row["status"] != "PASS":
            report["errors"].append("required command failed: " + name)
        save()
        print(row["status"], name, flush=True)

    try:
        validate_baseline(baseline)
        report["compiler_size"] = inspect(compiler)
        if report["compiler_size"]["status"] != "PASS":
            raise ValueError("candidate violates the complete 12 MiB PE gate")
        if report["compiler"]["sha256"] == report["baseline"]["sha256"]:
            raise ValueError("candidate and baseline are identical; regression comparison would be vacuous")
        corpus_path = ROOT / "benchmarks/sh27/CORPUS.json"
        strict_path = output / "production-corpus.json"
        corpus = snapshot_corpus(corpus_path, strict_path)
        report["corpus_sha256"] = production.sha256(corpus_path)
        report["historical_corpus_measurement"] = corpus["measurement"]
        production_private = corpus["measurement"]["max_private_mib_per_compiler"] * MIB
        production_ws = corpus["measurement"]["max_working_set_mib_per_compiler"] * MIB
        report["limits"].update(production_private_bytes=production_private, production_working_set_bytes=production_ws)
        report["guard_policy_note"] = "Production/compiler-comparator samples use the unchanged frozen CORPUS measurement contract (512/512 MiB). Bootstrap/native workflow and cache gates retain 256/64 MiB. Earlier production runs using self-bootstrap 64 MiB WS limits are invalid harness diagnostics, not regression evidence."
        report["budget_contract_correction"] = {
            "scope": "production corpus and comparator lanes only",
            "production_contract": str(corpus_path),
            "production_corpus_snapshot_sha256": production.sha256(strict_path),
            "native_workflow_limits_unchanged": True,
            "aggregate_comparator_guard": "none; corpus limits apply per compiler, including parallel lanes",
            "prior_observations_policy": "Retain original reports unchanged; guard-killed samples remain invalid and have no valid ratio."}
        workloads = [(spec["id"], production.generate_language(output / "input" / spec["id"], "openc", spec)) for spec in corpus["workloads"]]
        workloads.append((corpus["runtime_workload"]["id"], production.runtime_input("openc", corpus["runtime_workload"])))
        for name, inputs in workloads:
            record = {"source_tree": inputs["tree"], "pairs": []}
            report["protected_workloads"][name] = record
            for pair in range(args.pairs):
                row = {"pair": pair + 1, "order": ["baseline", "candidate"] if pair % 2 == 0 else ["candidate", "baseline"]}
                for side in row["order"]:
                    observed = production.run_sample(tool="openc", executable=baseline if side == "baseline" else compiler,
                        environment=os.environ.copy(), input_record=inputs, sample_root=output / "samples" / name / f"pair-{pair + 1:02d}" / side,
                        sample_interval=.01, max_private_bytes=production_private, max_working_set_bytes=production_ws,
                        max_output_bytes=2*MIB, execution_timeout=30, compiler_timeout=180)
                    if "expected_output_file" not in inputs:
                        observed["passed"] = observed["passed"] and observed.get("program_stdout_bytes") == 0 and observed.get("program_stderr_bytes") == 0
                    row[side] = observed
                record["pairs"].append(row)
                for side in ("baseline", "candidate"):
                    sample = row[side]
                    if sample.get("memory_limit_exceeded"):
                        observed = sample.get("memory_observed_bytes", 0)
                        limit = sample.get("memory_limit_bytes", 0)
                        record.setdefault("guard_failures", []).append({
                            "pair": pair + 1, "side": side,
                            "compiler_sha256": report[side if side == "baseline" else "compiler"]["sha256"],
                            "limit_name": sample.get("memory_limit_name"),
                            "limit_bytes": limit, "observed_at_termination_bytes": observed,
                            "overage_at_termination_bytes": max(0, observed - limit),
                            "peak_working_set_bytes": sample.get("peak_working_set_bytes"),
                            "peak_private_bytes": sample.get("peak_private_bytes"),
                            "command": sample.get("command")})
                save()
                print(name, f"{pair + 1}/{args.pairs}", "PASS" if all(row[s]["passed"] for s in ("baseline", "candidate")) else "FAIL", flush=True)
            record["summary"] = summary(record["pairs"])
            save()
        # Snapshot the frozen corpus unchanged. Production and self-bootstrap
        # are different contracts; never overwrite production/comparator limits.
        if not args.diagnostic_no_comparators:
            path = output / "production-comparators.json"
            external("production-comparators", [sys.executable, HERE / "benchmark_sh27_production.py",
                "--openc", compiler, "--corpus", strict_path, "--runs", "20", "--self-build-runs", "3",
                "--parallel-projects", "4", "--require-all", "--enforce-parity",
                "--expected-msvc-version", "19.44", "--expected-clang-version", "20.1.8",
                "--expected-dmd-version", "2.112.0", "--expected-ldc-version", "1.43.0", "--output", path], path)
            for label, filename in (("function-scale", "FUNCTION_SCALE.json"), ("file-scale", "FILE_SCALE.json")):
                scale_path = output / (label + "-corpus.json")
                snapshot_corpus(ROOT / "benchmarks/sh27" / filename, scale_path)
                path = output / (label + "-comparators.json")
                external(label + "-comparators", [sys.executable, HERE / "benchmark_sh27_production.py",
                    "--openc", compiler, "--corpus", scale_path, "--runs", "5", "--self-build-runs", "1",
                    "--require-all", "--enforce-parity", "--expected-msvc-version", "19.44",
                    "--expected-clang-version", "20.1.8", "--expected-dmd-version", "2.112.0",
                    "--expected-ldc-version", "1.43.0", "--output", path], path)
            for fixture in ("compiler", "medium"):
                path = output / (fixture + "-cache-performance.json")
                command = [sys.executable, HERE / "benchmark_native_object_cache.py", compiler,
                    "--fixture", fixture, "--pairs", "11", "--ordinary-build", "--enforce", "--report", path]
                if fixture == "compiler" and args.source_project:
                    command += ["--source-project", args.source_project.resolve(strict=True)]
                external(fixture + "-cache-performance", command, path)
        report["artifacts_unchanged"] = report["compiler"]["sha256"] == production.sha256(compiler) and report["baseline"]["sha256"] == production.sha256(baseline)
        protected = all(row["summary"]["passed"] for row in report["protected_workloads"].values())
        report["errors"] += ["protected workload failed correctness, guards or 1.05 ratio: " + name
                             for name, row in report["protected_workloads"].items() if not row["summary"]["passed"]]
        complete = len(report["commands"]) == 5 and all(row["status"] == "PASS" for row in report["commands"])
        report["status"] = "PASS" if protected and complete and report["artifacts_unchanged"] and not partial else "FAIL"
        if partial: report["errors"].append("diagnostic subset does not qualify performance")
    except (OSError, ValueError, RuntimeError, KeyError, subprocess.SubprocessError) as error:
        report["errors"].append(str(error))
    save()
    print(json.dumps({key: report[key] for key in ("status", "partial", "errors")}, indent=2))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
