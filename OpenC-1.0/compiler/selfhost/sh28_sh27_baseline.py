"""Obtain the exact qualified SH-27 v1.0.1 compiler; never use the SH-25 seed.

Local mode verifies/copies the supplied known artifact. Download mode reads only
the pinned EXE member from the official release ZIP and checks exact size/SHA.
Pinned mode builds untouched 230-unit SH-27 source through three generations;
only the first original-seed build has its documented legacy 512/256 exception.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import urllib.request
import zipfile

from bootstrap_sh28 import BASE_COMMIT, LEGACY_SEED, ROOT, MIB, git, sha256, transition_project, write
from sh28_size_budget import inspect
from windows_process_measure import run_measured

EXPECTED_SHA256 = "7c6f7bbaa5b9ed737a23c5779c560e54e0954d51f8756c412aad7f5ab05d42f5"
EXPECTED_BYTES = 8189952
LOCAL_BASELINE = ROOT / "build-output/z27/early-identity-bootstrap/bootstrap-current/stage3/openc.exe"
RELEASE_URL = "https://github.com/BoQsc/OpenC-Programming-Language/releases/download/v1.0.1/OpenC-Hosted-1.0.1-windows-x86_64-standalone.zip"
MEMBER = "OpenC-1.0.1/openc.exe"


def validate(path: Path) -> dict:
    actual = inspect(path)
    if actual["status"] != "PASS" or actual["bytes"] != EXPECTED_BYTES or actual["sha256"] != EXPECTED_SHA256:
        raise ValueError(f"not the qualified SH-27 v1.0.1 baseline: bytes={actual.get('bytes')} sha256={actual.get('sha256')}")
    return actual


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--method", choices=("local", "download", "pinned"), default="local")
    parser.add_argument("--local", type=Path, default=LOCAL_BASELINE)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    target = output / "openc.exe"
    report = {"schema": "openc.sh28.qualified_sh27_baseline.v1", "status": "FAIL", "method": args.method,
              "expected_sha256": EXPECTED_SHA256, "expected_bytes": EXPECTED_BYTES, "stages": []}
    try:
        if args.method == "local":
            source = args.local.resolve(strict=True)
            report["local_input"] = validate(source)
            shutil.copyfile(source, target)
        elif args.method == "download":
            archive = output / "release.zip"
            report["release_url"] = RELEASE_URL
            report["member"] = MEMBER
            request = urllib.request.Request(RELEASE_URL, headers={"User-Agent": "OpenC-SH28-pinned-baseline-verifier"})
            total = 0
            with urllib.request.urlopen(request, timeout=120) as response, archive.open("xb") as stream:
                while chunk := response.read(MIB):
                    total += len(chunk)
                    if total > 64 * MIB: raise ValueError("baseline ZIP exceeds 64 MiB download bound")
                    stream.write(chunk)
            with zipfile.ZipFile(archive) as source:
                matches = [info for info in source.infolist() if info.filename == MEMBER]
                if len(matches) != 1 or matches[0].file_size != EXPECTED_BYTES:
                    raise ValueError("release ZIP lacks one exact-size qualified compiler member")
                with source.open(matches[0]) as stream, target.open("xb") as dest:
                    shutil.copyfileobj(stream, dest, length=MIB)
            report["archive_sha256"] = sha256(archive.read_bytes())
        else:
            repo = ROOT.parent.resolve(strict=True)
            seed = repo / ".github/bootstrap/openc-stage0.exe"
            if sha256(seed.read_bytes()) != LEGACY_SEED or sha256(git(repo, "show", "HEAD:.github/bootstrap/openc-stage0.exe")) != LEGACY_SEED:
                raise ValueError("original legacy seed identity differs")
            project, provenance = transition_project(ROOT, repo, output / "input", patched=False)
            report["source"] = provenance
            if provenance["transforms"] or provenance["checkout_overrides"] or provenance["source_count"] != 230:
                raise ValueError("SH-27 baseline must use untouched pinned 230-unit source")
            compiler = seed
            for generation in range(1, 4):
                executable = output / f"stage{generation}/openc.exe"
                executable.parent.mkdir()
                legacy = generation == 1
                command = [str(compiler), "build", f"--project={project}", f"--output={executable}"]
                if not legacy: command.append("--no-cache")
                observed = run_measured(command, cwd=ROOT, sample_interval=.01,
                    max_private_bytes=(512 if legacy else 256)*MIB,
                    max_working_set_bytes=(256 if legacy else 64)*MIB,
                    max_captured_output_bytes=4*MIB, timeout_seconds=900)
                row = {"generation": generation, "legacy_seed_exception": legacy, "measurement": observed,
                       "limits": {"private_bytes": (512 if legacy else 256)*MIB, "working_set_bytes": (256 if legacy else 64)*MIB}}
                report["stages"].append(row)
                write(output / f"stage{generation}-guard.json", row)
                if any(observed[key] for key in ("exit_code", "memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated")):
                    raise ValueError(f"pinned SH-27 stage {generation} failed")
                row["size"] = inspect(executable)
                write(output / f"stage{generation}-size.json", row["size"])
                write(output / "report.json", report)
                if row["size"]["status"] != "PASS":
                    raise ValueError(f"pinned SH-27 stage {generation} violates the 12 MiB PE gate")
                compiler = executable
            if report["stages"][1]["size"]["sha256"] != report["stages"][2]["size"]["sha256"]:
                raise ValueError("untouched SH-27 stages 2/3 are not byte-identical")
            shutil.copyfile(compiler, target)
        report["compiler"] = validate(target)
        report["status"] = "PASS"
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile) as error:
        report["error"] = str(error)
    write(output / "report.json", report)
    print(json.dumps({key: report[key] for key in ("status", "method", "expected_sha256", "error") if key in report}, indent=2))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
