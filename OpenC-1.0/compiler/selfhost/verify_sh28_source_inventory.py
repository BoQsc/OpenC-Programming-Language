#!/usr/bin/env python3
"""Check SH-28 authored inventory coverage without asserting release readiness.

The canonical release plan is owned by release integration. This verifier never
modifies it. SH28_SOURCE_RELEASE_ADDITIONS.tsv is a deterministic explicit list
for that integration; --require-plan makes missing plan entries a failing gate.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

import sh28_generate_content as bundle


def required_paths(root: Path) -> tuple[set[str], set[str]]:
    selfhost = root / "compiler/selfhost"
    source = {path.relative_to(root).as_posix() for path in (selfhost / "source").glob("sh28*.p")}
    # Integration can introduce new shared IR/backend units without an SH-28
    # filename. The canonical project remains the integration owner's authority.
    project = json.loads((selfhost / "openc.project.json").read_text(encoding="utf-8"))
    for members in project["modules"].values():
        source.update((selfhost / name).resolve().relative_to(root.resolve()).as_posix() for name in members)
    for pattern in ("build_sh28.py", "bootstrap_sh28.py", "register_sh28_sources.py", "sh28_*.py", "test_sh28*.py", "verify_sh28*.py"):
        source.update(path.relative_to(root).as_posix() for path in selfhost.glob(pattern))
    # These final-matrix tests retain historical filenames outside the SH-28 globs.
    source.update("compiler/selfhost/" + name for name in (
        "test_frontend_publication.py", "test_coff_hash_fallback.py",
        "verify_sh27_argument_snapshot.py",
        "verify_sh27_worker_pool.py", "test_verify_sh27_worker_pool.py",
    ))
    non_source = {"compiler/selfhost/sh28_content_manifest.json",
                  "compiler/selfhost/SH28_CONTENT_INTEGRATION.md",
                  "compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv",
                  "compiler/selfhost/SH28_SHARED_CONSOLE_LAYOUT.md",
                  "docs/WORKBENCH.md", "docs/SH28_QUALIFICATION.md",
                  "maintenance/SH28_SCRIPT_SESSION_PROPOSAL.md",
                  "release/SH28_RELEASE_DRAFT.md", "release/SH28_CANDIDATE.json"}
    non_source.add("compiler/selfhost/sh28_offline_rule.ps1")
    for folder in (root / "tests").glob("sh28*"):
        if folder.is_dir():
            for path in folder.rglob("*"):
                if path.is_file() and "__pycache__" not in path.parts:
                    relative = path.relative_to(root).as_posix()
                    (source if path.suffix in {".p", ".py"} else non_source).add(relative)
    source.update(path.relative_to(root).as_posix() for path in (root / "tests/python").glob("test_sh28*.py"))
    for relative in bundle.FILE_INPUTS:
        if relative.endswith(".p"):
            source.add(relative)
        else:
            non_source.add(relative)
    return source, non_source


def additions_text(paths: set[str]) -> str:
    return f"openc.sh28.release_source_additions.v1\t1\t{len(paths)}\n" + "\n".join(sorted(paths)) + "\n"


def verify(root: Path, require_plan: bool) -> dict:
    source, non_source = required_paths(root)
    required = source | non_source
    contract = json.loads((root / "SOURCE_COMPLETENESS_CONTRACT.json").read_text(encoding="utf-8"))
    registered_source = {p for values in contract["groups"].values() for p in values}
    registered_non_source = set(contract["required_non_source"])
    missing = sorted((source - registered_source) | (non_source - registered_non_source))
    missing_files = sorted(p for p in required if not (root / p).is_file() or not (root / p).stat().st_size)
    fragment = root / "compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv"
    fragment_current = fragment.is_file() and fragment.read_text(encoding="utf-8") == additions_text(required)
    plan = set((root / "release/SH21_NATIVE_RELEASE_PLAN.tsv").read_text(encoding="utf-8").splitlines()[1:])
    missing_plan = sorted(required - plan)
    inventory = json.loads((root / "SOURCE_IMPLEMENTATION_INVENTORY.json").read_text(encoding="utf-8"))
    listed = {entry["path"] for entry in inventory["files"]}
    missing_inventory = sorted(source - listed)
    stale_inventory = []
    line_ending_variations = []
    for entry in inventory["files"]:
        path = root / entry["path"]
        if not path.is_file():
            continue
        raw = path.read_bytes()
        if entry.get("sha256") != bundle.sha(raw):
            if entry.get("canonical_lf_sha256") == bundle.sha(raw.replace(b"\r\n", b"\n")):
                line_ending_variations.append(entry["path"])
            else:
                stale_inventory.append(entry["path"])
    project = json.loads((root / "compiler/selfhost/openc.project.json").read_text(encoding="utf-8"))
    canonical = {"compiler/selfhost/" + name for values in project["modules"].values() for name in values}
    missing_canonical = sorted(p for p in source if p.startswith("compiler/selfhost/source/") and p not in canonical)
    passed = not (missing or missing_files or missing_inventory or missing_canonical or stale_inventory) and fragment_current
    if require_plan and missing_plan:
        passed = False
    return {"schema": "openc.sh28.source_inventory.v1", "status": "PASS" if passed else "FAIL",
            "evidence_state": "STRUCTURAL_SOURCE_CHECK_ONLY", "source_files": len(source),
            "non_source_files": len(non_source), "missing_contract_paths": missing,
            "missing_inventory_paths": missing_inventory, "missing_or_empty_files": missing_files,
            "stale_inventory_paths": stale_inventory, "missing_canonical_project_paths": missing_canonical,
            "inventory_raw_line_ending_variations": line_ending_variations,
            "release_fragment_current": fragment_current,
            "release_plan_status": "PASS" if not missing_plan else "PENDING_INTEGRATION",
            "missing_release_plan_paths": missing_plan,
            "claim": "Authored source presence only; build, execution and release gates are separate."}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=bundle.ROOT)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--require-plan", action="store_true")
    args = parser.parse_args()
    result = verify(args.root.resolve(strict=True), args.require_plan)
    text = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(text, encoding="utf-8", newline="\n")
    print(text, end="")
    return 0 if result["status"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
