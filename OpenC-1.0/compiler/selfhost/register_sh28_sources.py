"""Refresh SH-28 structural inventories and source-package membership before freeze.

Preserves all existing contract/plan members. Does not edit openc.project.json:
the compiler integration owner must register modules there deliberately.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import subprocess
import sys

from verify_sh28_source_inventory import required_paths, additions_text

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    source, non_source = required_paths(root)
    path = root / "SOURCE_COMPLETENESS_CONTRACT.json"
    contract = json.loads(path.read_text(encoding="utf-8"))
    existing = {p for values in contract["groups"].values() for p in values}
    contract["groups"]["compiler_selfhost"] = sorted(set(contract["groups"]["compiler_selfhost"]) | (source - existing))
    contract["required_non_source"] = sorted(set(contract["required_non_source"]) | non_source)
    contract["version"] = (root / "VERSION").read_text(encoding="utf-8").strip()
    path.write_text(json.dumps(contract, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    (root / "compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv").write_text(additions_text(source | non_source), encoding="utf-8", newline="\n")
    plan_path = root / "release/SH21_NATIVE_RELEASE_PLAN.tsv"
    lines = plan_path.read_text(encoding="utf-8").splitlines()
    entries = list(lines[1:])
    # Keep historical ordering and append new canonical entries deterministically.
    entries.extend(sorted((source | non_source) - set(entries)))
    plan_path.write_text(f"openc.native_release_plan.v1\t1\t{len(entries)}\n" + "\n".join(entries) + "\n", encoding="utf-8", newline="\n")
    for script, destination in (("source_inventory.py", "SOURCE_IMPLEMENTATION_INVENTORY.json"),
                                ("source_completeness.py", "SOURCE_COMPLETENESS_REPORT.json")):
        result = subprocess.run([sys.executable, str(root / "scripts" / script), "--root", str(root), "--output", str(root / destination)], capture_output=True)
        if result.returncode:
            sys.stdout.buffer.write(result.stdout)
            sys.stderr.buffer.write(result.stderr)
            return result.returncode
    print(f"Registered {len(source)} SH-28 authored sources and {len(non_source)} metadata/fixture inputs; source release plan has {len(entries)} entries.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
