"""Register SH-29 authoring inputs and generated reference resources for source releases.

--check is read-only. This structural check does not qualify the executable.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def content_project(root: Path, check: bool) -> list[str]:
    """Keep generated resource units in the same canonical project as the build.

    The bundle manifest is the authority; unrelated source ordering is retained.
    """
    bundle=json.loads((root/'compiler/selfhost/sh28_content_manifest.json').read_text(encoding='utf-8'))
    expected=[f"source/sh28_content_data_{row['id']:02d}.p" for row in bundle['resources']]
    project_path=root/'compiler/selfhost/openc.project.json'
    project=json.loads(project_path.read_text(encoding='utf-8'))
    members=project['modules']['openc.selfhost.main']
    observed=[p for p in members if p.startswith('source/sh28_content_data_')]
    if observed==expected:return []
    if check:return ['compiler/selfhost/openc.project.json: generated content membership/order']
    first=next((i for i,p in enumerate(members) if p.startswith('source/sh28_content_data_')),len(members))
    retained=[p for p in members if not p.startswith('source/sh28_content_data_')]
    project['modules']['openc.selfhost.main']=retained[:first]+expected+retained[first:]
    project_path.write_text(json.dumps(project,indent=2)+'\n',encoding='utf-8',newline='\n')
    return []


def required_paths(root: Path) -> dict[str, set[str]]:
    groups: dict[str, set[str]] = {"compiler_selfhost": set(), "tools_python": set(),
                                   "demos": set(), "required_non_source": set()}
    patterns = (
        ("compiler_selfhost", "compiler/selfhost/source/sh29*.p"),
        ("compiler_selfhost", "compiler/selfhost/source/sh31*.p"),
        ("compiler_selfhost", "compiler/selfhost/source/sh32*.p"),
        ("compiler_selfhost", "compiler/selfhost/source/sh33*.p"),
        ("compiler_selfhost", "compiler/selfhost/source/sh34*.p"),
        ("compiler_selfhost", "compiler/selfhost/source/sh36*.p"),
        ("compiler_selfhost", "compiler/selfhost/source/sh38*.p"),
        ("tools_python", "compiler/selfhost/*sh31*.py"),
        ("tools_python", "compiler/selfhost/*sh32*.py"),
        ("tools_python", "compiler/selfhost/*sh33*.py"),
        ("tools_python", "compiler/selfhost/*sh34*.py"),
        ("tools_python", "compiler/selfhost/*sh35*.py"),
        ("tools_python", "compiler/selfhost/*sh36*.py"),
        ("tools_python", "compiler/selfhost/*sh37*.py"),
        ("tools_python", "scripts/*sh37*.py"),
        ("tools_python", "compiler/selfhost/*sh38*.py"),
        ("tools_python", "scripts/*sh38*.py"),
        ("tools_python", "compiler/selfhost/gui_test_desktop.py"),
        ("tools_python", "scripts/generate_workbench_icons.py"),
        ("tools_python", "scripts/generate_gui_foundations.py"),
        ("tools_python", "compiler/selfhost/*gui_foundations*.py"),
        ("tools_python", "compiler/selfhost/*sh29*.py"),
        ("tools_python", "scripts/*sh29*.py"),
        ("tools_python", "scripts/*reference*.py"),
        ("tools_python", "scripts/*sh30*.py"),
        ("tools_python", "compiler/selfhost/*sh30*.py"),
    )
    for group, pattern in patterns:
        groups[group].update(p.relative_to(root).as_posix() for p in root.glob(pattern) if p.is_file())
    folders = ["docs/reference", "docs/sh29_examples", "docs/sh30", "docs/sh37", "docs/sh38",
               "programs/SH37_TEXT_FILTER", "programs/SH37_FOLDER_SEARCH", "programs/SH37_TASK_RUNNER", "icons",
               "proposals/0002-friendly-scripting", "changes/0002-friendly-scripting"]
    folders.extend(path.relative_to(root).as_posix() for path in (root / "programs").glob("SH38_*") if path.is_dir())
    for folder in folders:
        for path in (root / folder).rglob("*"):
            if path.is_file() and "__pycache__" not in path.parts:
                group = "demos" if path.suffix == ".p" else "required_non_source"
                groups[group].add(path.relative_to(root).as_posix())
    groups["required_non_source"].update(p.relative_to(root).as_posix() for p in root.glob("docs/*.md"))
    groups["required_non_source"].update(p.relative_to(root).as_posix() for p in root.glob("standard_library/*REFERENCE*.md"))
    groups["required_non_source"].update(p.relative_to(root).as_posix() for p in root.glob("release/SH29*.json"))
    groups["required_non_source"].add("scripts/requirements-workbench.txt")
    groups["required_non_source"].add("compiler/selfhost/openc.windows.manifest")
    groups['tools_python'].add('compiler/selfhost/sh37_abi_cases.py')
    groups['tools_python'].add('tests/test_sh37_reference.py')
    groups['tools_python'].add('tests/test_sh38_contract.py')
    groups['demos'].update(path.relative_to(root).as_posix() for path in root.glob('tests/sh28_core_differential/sh37_*.p'))
    return groups


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    project_stale=content_project(root,args.check)
    groups = required_paths(root)
    contract_path = root / "SOURCE_COMPLETENESS_CONTRACT.json"
    contract = json.loads(contract_path.read_text(encoding="utf-8"))
    plan_path = root / "release/SH21_NATIVE_RELEASE_PLAN.tsv"
    plan = plan_path.read_text(encoding="utf-8").splitlines()
    entries = plan[1:]
    required = set().union(*groups.values())
    registered_source = {p for members in contract["groups"].values() for p in members}
    registered_metadata = set(contract["required_non_source"])
    missing = (required - set(entries)) | (groups["required_non_source"] - registered_metadata)
    for group, members in groups.items():
        if group != "required_non_source":
            missing.update(members - registered_source)
    empty = sorted(p for p in required if not (root / p).is_file() or not (root / p).stat().st_size)
    if args.check:
        report = {"status": "FAIL" if missing or empty or project_stale else "PASS", "required_paths": len(required),
                  "missing_registration": sorted(missing), "missing_or_empty": empty,
                  "stale_project_registration":project_stale,
                  "runtime_qualification": False}
        print(json.dumps(report, indent=2))
        return int(bool(missing or empty))
    if empty:
        raise ValueError(f"missing or empty SH-29 authoring inputs: {empty}")
    for group, members in groups.items():
        if group == "required_non_source":
            contract[group] = sorted(registered_metadata | members)
        else:
            contract["groups"][group] = sorted(set(contract["groups"][group]) | (members - registered_source))
            registered_source.update(members)
    contract_path.write_text(json.dumps(contract, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    entries.extend(sorted(required - set(entries)))
    plan_path.write_text(f"openc.native_release_plan.v1\t1\t{len(entries)}\n" + "\n".join(entries) + "\n", encoding="utf-8", newline="\n")
    result = subprocess.run([sys.executable, str(root / "compiler/selfhost/register_sh28_sources.py"), "--root", str(root)], check=False)
    return result.returncode


if __name__ == "__main__":
    raise SystemExit(main())
