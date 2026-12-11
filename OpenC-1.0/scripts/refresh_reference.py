#!/usr/bin/env python3
"""Refresh/check API inventory, SH-29 reference, then the embedded bundle.

--check passes read-only mode to every stage and stops on the first failure.
Command descriptor registration is deliberately separate and never automatic.
"""
import argparse
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
STAGES = (
    "scripts/generate_workbench_icons.py",
    "scripts/generate_gui_foundations.py",
    "scripts/generate_sh30_guides.py",
    "scripts/generate_sh37_contracts.py",
    "scripts/generate_sh37_cases.py",
    "scripts/generate_api_reference.py",
    "scripts/generate_sh38_contracts.py",
    "scripts/generate_sh29_reference.py",
    "compiler/selfhost/sh28_generate_content.py",
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="compare every generated output without writing")
    args = parser.parse_args()
    for relative in STAGES:
        command = [sys.executable, "-B", str(ROOT / relative)]
        if args.check: command.append("--check")
        result = subprocess.run(command, cwd=ROOT, check=False)
        if result.returncode:
            print("Reference pipeline stopped: " + relative, file=sys.stderr)
            return result.returncode
    # A new packed resource adds a compiler source unit. Register that unit,
    # then refresh reference identities that include the canonical project.
    # The second registration records final generated-source hashes. Check
    # mode stays read-only and rejects missing membership rather than fixing it.
    registration = "compiler/selfhost/register_sh29_sources.py"
    followup = (registration,) if args.check else (
        registration, "scripts/generate_sh29_reference.py",
        "compiler/selfhost/sh28_generate_content.py", registration)
    for relative in followup:
        command = [sys.executable, "-B", str(ROOT / relative)]
        if args.check: command.append("--check")
        result = subprocess.run(command, cwd=ROOT, check=False)
        if result.returncode:
            print("Reference registration stopped: " + relative, file=sys.stderr)
            return result.returncode
    result = subprocess.run([sys.executable, "-B", str(ROOT / "compiler/selfhost/verify_sh28_source_inventory.py"),
        "--root", str(ROOT), "--require-plan"], cwd=ROOT, check=False)
    if result.returncode:
        print("Reference source inventory is stale", file=sys.stderr)
        return result.returncode
    print("Reference pipeline: " + ("CHECK PASS" if args.check else "REFRESHED"))
    return 0


if __name__ == "__main__": sys.exit(main())
