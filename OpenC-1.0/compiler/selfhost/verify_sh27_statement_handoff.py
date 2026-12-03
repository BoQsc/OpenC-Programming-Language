#!/usr/bin/env python3
"""Execute internal adjacency/body contracts on the current implementation."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re

from benchmark_sh27_production import ROOT, MIB, require_disk_headroom, sha256
from verify_sh27_array_initializers import guarded
from windows_process_measure import run_measured


def current_contract_probe(source: str) -> tuple[str, dict]:
    """Keep live adjacency/COFF oracles; replace the retired allocator fact."""
    begin = '    context.source = "memory.alloc(1) memory.alloc(2)";'
    end = '    // Direct-parent construction must retain self exclusion'
    if source.count(begin) != 1 or source.count(end) != 1:
        raise ValueError("retired allocation probe anchors changed")
    first, rest = source.split(begin)
    _, last = rest.split(end)
    replacement = '''    // Check independent real allocations across function boundaries. The old
    // lazy single-byte allocation fact helper has been retired in SH28.
    ptr byte one = handoff_one_byte();
    ptr byte two = handoff_two_bytes();
    ptr byte one_cleanup = one; scope memory.free(one_cleanup);
    ptr byte two_cleanup = two; scope memory.free(two_cleanup);
    if one == null || two == null || one == two { return 15; }
    *one = cast(byte, 17); *two = cast(byte, 29); *(two + 1) = cast(byte, 31);
    if *one != cast(byte, 17) || *two != cast(byte, 29) ||
        *(two + 1) != cast(byte, 31) { return 16; }
'''
    source = first + replacement + end + last
    source, raw_count = re.subn(r"scope memory\.free\((\w+)\);",
        lambda m: (m.group(0) if m.group(1).endswith('_cleanup') else
                   f"ptr byte {m.group(1)}_cleanup = {m.group(1)}; scope memory.free({m.group(1)}_cleanup);"), source)
    source, owner_count = re.subn(r"scope d_buffer_destroy\((\w+)\);",
        lambda m: f"ptr byte {m.group(1)}_cleanup_owner = reinterpret(ptr byte, &{m.group(1)}); scope d_buffer_destroy_owner({m.group(1)}_cleanup_owner);", source)
    if raw_count != 14 or owner_count != 3:
        raise ValueError(f"cleanup migration anchors changed: raw={raw_count}, buffers={owner_count}")
    source += "\nunsafe ptr byte handoff_one_byte() { return memory.alloc(1); }\nunsafe ptr byte handoff_two_bytes() { return memory.alloc(2); }\n"
    return source, {"retired_internal_helper": "ir_function_has_single_byte_allocation",
                    "replacement": "independent one/two-byte allocations across functions, checked contents and cleanup",
                    "raw_cleanup_registrations": raw_count, "stable_buffer_owners": owner_count}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--source-project", type=Path, help="exact candidate source snapshot for internal probes")
    parser.add_argument("--current-contract", action="store_true", help="SH28 cleanup and retired allocation-helper migration")
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    output = args.output.resolve()
    if output.exists():
        parser.error("refusing to replace an existing report")
    require_disk_headroom(output.parent)
    runs = output.parent / (output.stem + "-runs")
    runs.mkdir(parents=True, exist_ok=False)
    project_input = (args.source_project or ROOT / "compiler/selfhost/openc.project.json").resolve(strict=True)
    canonical = project_input.parent
    manifest = json.loads(project_input.read_text(encoding="utf-8"))
    source_inputs = {Path(name).name: canonical / name for name in manifest["modules"]["openc.selfhost.main"]}
    driver_name = next(name for name in manifest["modules"]["openc.selfhost.main"] if Path(name).name == "main_driver.p")
    driver = (canonical / driver_name).read_text(encoding="utf-8")
    needle = "unsafe i32 main() {"
    if driver.count(needle) != 1:
        raise RuntimeError("canonical entry signature changed")
    test_driver = runs / "driver.p"
    test_driver.write_text(driver.replace(needle, "unsafe i32 regression_legacy_main() {"), encoding="utf-8")
    files = []
    for name in manifest["modules"]["openc.selfhost.main"]:
        selected = test_driver if name == driver_name else canonical / name
        files.append(os.path.relpath(selected, runs).replace(os.sep, "/"))
    probe = ROOT / "tests/sh27_statement_handoff/probe.p"
    migration = None
    selected_probe = probe
    if args.current_contract:
        source, migration = current_contract_probe(probe.read_text(encoding="utf-8"))
        selected_probe = runs / "probe-sh28.p"
        selected_probe.write_text(source, encoding="utf-8")
    files.append(os.path.relpath(selected_probe, runs).replace(os.sep, "/"))
    manifest["modules"]["openc.selfhost.main"] = files
    for name in ("standard_library_directory", "runtime_directory"):
        manifest[name] = os.path.relpath((canonical / manifest[name]).resolve(), runs).replace(os.sep, "/")
    manifest["output_directory"] = "build"
    project = runs / "openc.project.json"
    project.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    results = {}
    hashes = set()
    for mode in ("1", "auto"):
        binary = runs / (mode + ".exe")
        build = run_measured([str(compiler), "artifact", f"--project={project}",
            "--kind=exe", f"--source-chunks={mode}", f"--output={binary}"],
            cwd=ROOT, sample_interval=.01, max_private_bytes=512 * MIB,
            max_working_set_bytes=256 * MIB, max_captured_output_bytes=2 * MIB,
            timeout_seconds=180)
        execution = None
        if build["exit_code"] == 0 and binary.is_file():
            execution = run_measured([str(binary)], cwd=runs,
                max_private_bytes=64 * MIB, max_working_set_bytes=32 * MIB,
                max_captured_output_bytes=4096, timeout_seconds=10, sample_interval=.01)
        digest = sha256(binary) if binary.is_file() else None
        hashes.add(digest)
        results[mode] = {"build": build, "execution": execution, "sha256": digest,
            "passed": guarded(build) and build["exit_code"] == 0 and execution is not None and
                guarded(execution) and execution["exit_code"] == 0 and
                execution["stdout"] == "statement-handoff-ok\n" and execution["stderr"] == ""}
    checks = {"all_builds_and_internal_oracles_pass": all(r["passed"] for r in results.values()),
        "serial_adaptive_bytes_exact": None not in hashes and len(hashes) == 1}
    report = {"schema": "openc.sh27.statement_handoff.v1", "status": "PASS" if all(checks.values()) else "FAIL",
        "compiler_sha256": sha256(compiler), "probe_sha256": sha256(probe),
        "executed_probe_sha256": sha256(selected_probe), "contract_migration": migration,
        "source_project": str(project_input), "source_project_sha256": sha256(project_input),
        "implementation_files": {name: sha256(source_inputs[name]) for name in
            ("ir_adjacency.p", "ir_index_initialize.p", "ir_part1c.p",
             "ir_lower_binary.p", "ir_project.p", "ir.p", "cli_release.p",
             "backend_coff_modules.p", "backend_module_cache.p",
             "backend_native_scalar_intrinsic.p", "backend_native_image.p")},
        "checks": checks, "results": results}
    output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"SH-27 statement handoff: {report['status']}; report={output}")
    return 0 if all(checks.values()) else 1


if __name__ == "__main__":
    raise SystemExit(main())
