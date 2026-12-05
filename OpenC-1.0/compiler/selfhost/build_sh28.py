"""Bootstrap SH-28 using OpenC, with per-stage resource and complete-file size gates."""
from __future__ import annotations

import argparse
import json
import os
import shutil
from pathlib import Path
import sys

from sh28_size_budget import inspect
from windows_process_measure import run_measured

ROOT = Path(__file__).resolve().parents[2]
MIB = 1024*1024
LEGACY_SEED = "eadbef1f065261385c2c36d524624347f7e5cd3c021a4a1db9ccfcaf7c191087"


def write(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2)+"\n", encoding="utf-8")


def make_project(root: Path, output: Path, extra_modules: Path | None = None) -> Path:
    canonical = root/"compiler/selfhost"
    project = json.loads((canonical/"openc.project.json").read_text(encoding="utf-8"))
    output.mkdir(parents=True, exist_ok=True)
    registered = {name for group in project["modules"].values() for name in group}
    added = sorted("source/"+path.name for path in (canonical/"source").glob("sh28*.p")
                   if "source/"+path.name not in registered)
    project["modules"]["openc.selfhost.main"].extend(added)
    def snapshot(source: Path) -> str:
        source = source.resolve(strict=True)
        relative = source.relative_to(root)
        target = output/"snapshot"/relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        return target.relative_to(output).as_posix()

    for name, sources in project["modules"].items():
        project["modules"][name] = [snapshot(canonical/source) for source in sources]
    if project.get("windows_manifest"):
        project["windows_manifest"] = snapshot(canonical / project["windows_manifest"])
    if extra_modules:
        external = json.loads(extra_modules.read_text(encoding="utf-8"))
        for name, sources in external.items():
            if name in project["modules"]:
                raise ValueError("duplicate integration module: "+name)
            project["modules"][name] = [snapshot(root/source) for source in sources]
    for name in ("runtime_directory", "standard_library_directory"):
        project[name] = str((canonical/project[name]).resolve(strict=True))
    project["output_directory"] = str((output/"objects").resolve())
    path = output/"openc.project.json"
    write(path, project)
    return path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--bootstrap", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--generations", type=int, choices=range(1, 21), default=3)
    parser.add_argument("--extra-modules", type=Path)
    parser.add_argument("--project-only", action="store_true")
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    output = args.output.resolve()
    project = make_project(root, output/"input", args.extra_modules)
    if args.project_only:
        print(project)
        return 0
    compiler = args.bootstrap.resolve(strict=True)
    report = {"schema": "openc.sh28.native_bootstrap.v1", "status": "FAIL",
              "stages": [], "project": str(project)}
    try:
        for generation in range(1, args.generations+1):
            executable = output/f"stage{generation}/openc.exe"
            executable.parent.mkdir(parents=True, exist_ok=True)
            if executable.exists():
                raise ValueError("stage output already exists; choose a fresh evidence directory")
            from hashlib import sha256
            legacy = generation == 1 and sha256(compiler.read_bytes()).hexdigest() == LEGACY_SEED
            command = [str(compiler), "build", f"--project={project}", f"--output={executable}",
                       f"--timings={output/f'stage{generation}-timings.json'}"]
            if not legacy:
                command.append("--no-cache")
            print(f"SH-28 native stage {generation}/{args.generations}", flush=True)
            measurement = run_measured(command, cwd=root, sample_interval=.01,
                max_private_bytes=(512 if legacy else 256)*MIB,
                max_working_set_bytes=(256 if legacy else 64)*MIB,
                max_captured_output_bytes=4*MIB, timeout_seconds=900)
            stage = {"generation": generation, "measurement": measurement}
            report["stages"].append(stage)
            write(output/f"stage{generation}-guard.json", measurement)
            if (measurement["exit_code"] or measurement["memory_limit_exceeded"] or
                    measurement["timed_out"] or measurement["stdout_truncated"] or measurement["stderr_truncated"]):
                raise ValueError(f"stage {generation} failed: "+measurement["stderr"][-2500:]+measurement["stdout"][-2500:])
            stage["size"] = inspect(executable)
            write(output/f"stage{generation}-size.json", stage["size"])
            if stage["size"]["status"] != "PASS":
                raise ValueError(f"stage {generation} violates the executable gate")
            compiler = executable
        if args.generations >= 3:
            if report["stages"][-1]["size"]["sha256"] != report["stages"][-2]["size"]["sha256"]:
                raise ValueError("last two native stages are not byte-identical")
            report["byte_exact_fixed_point"] = True
        report["status"] = "PASS"
    except (OSError, ValueError) as error:
        report["error"] = str(error)
        print(str(error), file=sys.stderr)
    write(output/"bootstrap-result.json", report)
    print("SH-28 bootstrap:", report["status"], flush=True)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
