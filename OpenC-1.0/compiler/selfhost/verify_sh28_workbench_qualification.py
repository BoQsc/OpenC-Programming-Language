"""Produce product observations from retained owned-UI measurements.

The generated-program contract was missing at the prototype checkpoint. These
explicit limits are established before the final source freeze and before the
compat34 diagnostic measurement, not reconstructed from a passing output size.
No observed size can change a limit.
"""
from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path
import struct

MIB = 1024**2
GENERATED_LIMITS = {"console": 262144, "script_export": 262144, "graphical": 262144}
CONTRACT = {
    "schema": "openc.sh28.ui_budget_contract.v1",
    "freeze_basis": "Explicit pre-final-source-freeze contract; prototype numeric generated-program budgets were absent.",
    "generated_program_limits": GENERATED_LIMITS,
    "idle_parent_private_bytes": 64*MIB,
    "worker_peak_private_bytes": 128*MIB,
    "process_tree_peak_private_bytes": 512*MIB,
    "input_response_p95_ms": 50,
    "cancellation_ack_p95_ms": 250,
    "warm_evaluation_max_ms": 100,
    "minimum_samples": {"keypress": 100, "warm_evaluation": 64, "cancellation_per_interface": 20},
}
VT_FEATURES = {
    "incremental_unicode_and_width", "cursor_movement_and_save_restore",
    "erase_insert_delete", "scroll_regions_and_scrollback", "sgr_color_and_styles",
    "alternate_screen_and_resize", "cursor_visibility_and_wrap",
    "terminal_replies_and_line_drawing", "ignored_control_strings_and_malformed_input",
    "bounded_10000_cycle_stress",
}


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def latency(metrics, name, count, percentile):
    item = metrics["latency"][name]
    samples = item["samples_seconds"]
    require(len(samples) >= count and len(samples) == item["sample_count"], name+" samples missing")
    require(all(type(x) in (float, int) and math.isfinite(x) and x >= 0 for x in samples), name+" invalid timing")
    require(item["percentile"] == percentile and item["pass"] is True, name+" gate failed")
    observed = sorted(samples)[math.ceil(len(samples)*percentile/100)-1]
    require(math.isclose(observed, item["observed_seconds"], abs_tol=1e-9), name+" summary differs from raw samples")
    return observed*1000


def generated_programs(executable, directory):
    """Build/execute three fixed fixtures with the exact copied compiler."""
    from verify_sh28_workbench import run
    from verify_sh28_eval_windows import isolated_message_box
    folder = directory/"generated-budgets"
    folder.mkdir()
    report = {"status": "FAIL", "compiler_sha256": digest(executable),
              "contract": CONTRACT, "programs": {}, "commands": []}
    path = folder/"report.json"

    def save():
        path.write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")

    def command(arguments):
        argv = [str(x) for x in arguments]
        row={"command": argv, "status": "RUNNING"}
        report["commands"].append(row)
        save()
        try:
            result = run(argv, cwd=folder)
            row.update(status="PASS",exit_code=result.returncode,stdout=result.stdout,stderr=result.stderr)
        except Exception as error:
            row.update(status="FAIL",error=str(error))
            raise
        finally:
            save()
        return result

    save()
    try:
        for shape, template in (("console", "console"), ("graphical", "window")):
            target = folder/shape
            command([executable, "new", target, "--template="+template])
            if shape == "graphical":
                # The existing private-desktop observer accepts this fixed title.
                source = target/"main.p"
                report["graphical_template_sha256"] = digest(source)
                source.write_text(source.read_text(encoding="utf-8").replace('"OpenC",', '"SH28 isolated parity",'), encoding="utf-8")
        # This is the actual session exported by the native GUI after 64 unique
        # result checks. Its fixed cells contain local declarations/statements.
        exported = directory/"gui-evidence/exported-session.p"
        script = folder/"script_export"
        script.mkdir()
        source = script/"main.p"
        source.write_text("import system.io;\ni32 main() {\n"+
                          exported.read_text(encoding="utf-8")+
                          '\nio.print(workbench_counter); io.println(""); return 0;\n}\n', encoding="utf-8")
        report["session_export"] = {"path": str(exported), "sha256": digest(exported),
                                   "native_transform": "wrap exported local cells in main; append counter print"}
        for shape in GENERATED_LIMITS:
            source = folder/shape/"main.p"
            program = folder/(shape+".exe")
            command([executable, "build", source, "--output="+str(program), "--no-cache"])
            raw = program.read_bytes()
            pe = struct.unpack_from("<I", raw, 60)[0]
            require(raw[:2] == b"MZ" and raw[pe:pe+4] == b"PE\0\0", "generated fixture is not PE")
            row = {"path": str(program), "source_sha256": digest(source),
                   "sha256": digest(program), "bytes": len(raw), "limit_bytes": GENERATED_LIMITS[shape],
                   "status": "FAIL"}
            report["programs"][shape] = row
            save()
            require(0 < len(raw) <= GENERATED_LIMITS[shape], shape+" generated-program budget exceeded")
            if shape == "graphical":
                observed = isolated_message_box([program], folder)
                row["execution"] = observed
                require(observed["exit"] == 0 and observed["dialog_completed"] is True and
                        observed["private_desktop"] is True and not observed["stderr"], "graphical program did not complete owned dialog")
            else:
                result = command([program])
                expected = "Hello from OpenC!\n" if shape == "console" else "40\n"
                row["execution"] = {"exit": result.returncode, "stdout": result.stdout, "stderr": result.stderr}
                require(result.stdout.replace("\r\n", "\n") == expected and not result.stderr,
                        shape+" generated-program result differs")
            row["status"] = "PASS"
            save()
        require(digest(executable) == report["compiler_sha256"], "copied compiler changed")
        report["status"] = "PASS"
    except Exception as error:
        report["error"] = str(error)
        raise
    finally:
        save()
    return report


def summarize(copy_report, directory, generated):
    require(copy_report["sha256"] == digest(directory/"openc.exe"), "copy report/compiler identity differs")
    require(generated["status"] == "PASS" and generated["compiler_sha256"] == copy_report["sha256"],
            "generated program evidence incomplete or from a different compiler")
    require(set(generated["programs"]) == set(GENERATED_LIMITS), "generated program shape missing")
    for shape, row in generated["programs"].items():
        require(row["status"] == "PASS" and type(row["bytes"]) is int and
                0 < row["bytes"] <= GENERATED_LIMITS[shape] and
                row["bytes"] == Path(row["path"]).stat().st_size and row["sha256"] == digest(row["path"]),
                shape+" generated evidence differs from artifact")
    interfaces = {row["interface"]: row for row in copy_report["checks"]}
    require(set(interfaces) == {"gui", "tui", "plain-repl"} and
            all(row["exit_code"] == 0 for row in interfaces.values()) and
            copy_report["plain_repl_codepage_checked"] is True, "full copied UI suite incomplete")
    metrics = {name: interfaces[name]["owned_process_metrics"] for name in ("gui", "tui")}
    for name, item in metrics.items():
        require(item["status"] == "PASS" and not item["errors"] and
                all(item["gates"].get(key) is True for key in item["required_gates"]), name+" measured gates failed")
        runs = item["cancellation_runs"]
        require(item["cancellation_workload_verified"] is True and len(runs) >= 20 and
                len(runs) == len(item["latency"]["cancellation"]["samples_seconds"]) and
                len({(r["pid"], r["creation_filetime"]) for r in runs}) == len(runs) and
                all(r["status"] == "PASS" and r["verified_running"] and r["verified_terminated"] and
                    r["user_cpu_before_cancel_100ns"] > 0 and r["exit_code"] == 130 for r in runs),
                name+" cancellation workload incomplete")
    gui = metrics["gui"]
    controls_path = directory/"gui-evidence/native-controls.json"
    controls = json.loads(controls_path.read_text(encoding="utf-8"))
    require(controls["status"] == "PASS", "native controls incomplete")
    long = controls["checks"]["long_session"]
    require(long["unique_results_checked"] >= 64 and long["persistent_worker_cells"] >= 66,
            "long-session unique result evidence missing")
    vt = controls["checks"]["generated_vt"]
    require(vt["scrollback_lines"] >= 600 and vt["alternate_screen_restored"] is True and
            vt["red_marker_COLORREF"] == 0xCD, "actual generated-program VT rendering not verified")
    idle = [c["root"]["private_bytes"] for c in gui["checkpoints"]
            if c["name"].startswith("idle") and c["root"]]
    require(len(idle) >= 3, "idle GUI checkpoints missing")
    observations = {
        "idle_parent_private_bytes": max(idle),
        "process_tree_peak_private_bytes": max(m["tree_peak_private_bytes"] for m in metrics.values()),
        "worker_peak_private_bytes": max(m["worker_peak_private_bytes"] for m in metrics.values()),
        "input_response_p95_ms": latency(gui, "keypress", 100, 95),
        "warm_evaluation_max_ms": latency(gui, "warm_evaluation", 64, 100),
        # Worst interface p95 is more conservative than pooling both lanes.
        "cancellation_ack_p95_ms": max(latency(m, "cancellation", 20, 95) for m in metrics.values()),
    }
    for field, number in observations.items():
        require(type(number) in (int, float) and math.isfinite(number) and 0 <= number <= CONTRACT[field],
                field+" missing or over frozen budget")
    return {
        "schema": "openc.sh28.ui_product_qualification.v1", "frozen_budgets": True,
        "budget_contract": CONTRACT,
        "budget_contract_sha256": hashlib.sha256(json.dumps(CONTRACT, sort_keys=True).encode()).hexdigest(),
        "observations": observations,
        "generated_program_bytes": {shape: r["bytes"] for shape, r in generated["programs"].items()},
        "generated_program_limits": dict(GENERATED_LIMITS),
        "generated_program_evidence": str(directory/"generated-budgets/report.json"),
        "vt_declared_features_covered": False,  # model evidence must be joined by the full wrapper
        "long_session_stability_verified": True,
        "evidence": {"native_controls": str(controls_path), "unique_result_cells": long["unique_results_checked"],
                     "metrics": {name: str(directory/(name+"-evidence/ui-metrics.json")) for name in metrics},
                     "cancellation_aggregation": "maximum of GUI and TUI nearest-rank p95; all chronological attempts retained"},
    }


def complete(qualification, model_path, compiler_sha256):
    model = json.loads(model_path.read_text(encoding="utf-8"))
    require(model["status"] == "PASS" and model["compiler_sha256"] == compiler_sha256 and
            set(model["vt_features"]) == VT_FEATURES and all(model["vt_features"].values()) and
            model["stress_cycles"] >= 10000, "declared VT model coverage missing or from different compiler")
    qualification["vt_declared_features_covered"] = True
    qualification["evidence"]["shared_model"] = str(model_path)
    return qualification
