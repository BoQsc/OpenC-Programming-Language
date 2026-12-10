"""Build two deterministic source/copy-only-EXE package pairs and verify bytes.

This is qualification packaging. It never signs, tags, commits or publishes.
Source membership is the canonical native source-release plan, including all
SH-28 additions. Both archives are read back and checked against authored bytes.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from verify_native_release_plan import verify as verify_plan
from verify_sh28_source_inventory import verify as verify_inventory
from sh28_size_budget import inspect

EPOCH = (1980, 1, 1, 0, 0, 0)
MIB = 1024 * 1024


def sha(path):
    value = hashlib.sha256()
    with path.open("rb") as source:
        while chunk := source.read(MIB):
            value.update(chunk)
    return value.hexdigest()


def archive(path, entries, prefix):
    with zipfile.ZipFile(path, "x", compression=zipfile.ZIP_STORED) as target:
        for name, authored in sorted(entries.items()):
            info = zipfile.ZipInfo(prefix + name, EPOCH)
            info.create_system = 3
            info.compress_type = zipfile.ZIP_STORED
            info.external_attr = 0o100644 << 16
            if isinstance(authored, bytes):
                target.writestr(info, authored)
            else:
                with authored.open("rb") as source, target.open(info, "w") as dest:
                    while chunk := source.read(MIB):
                        dest.write(chunk)
    return {"bytes": path.stat().st_size, "sha256": sha(path)}


def check(path, entries, prefix):
    with zipfile.ZipFile(path) as source:
        members = source.infolist()
        expected = {prefix + name for name in entries}
        if len(members) != len(expected) or {i.filename for i in members} != expected:
            raise ValueError(f"archive membership differs: {path.name}")
        for item in members:
            if (item.date_time != EPOCH or item.compress_type != zipfile.ZIP_STORED
                    or item.create_system != 3 or item.external_attr != 0o100644 << 16):
                raise ValueError(f"nondeterministic metadata: {item.filename}")
            relative = item.filename.removeprefix(prefix)
            authored = entries[relative]
            expected_hash = hashlib.sha256(authored).hexdigest() if isinstance(authored, bytes) else sha(authored)
            digest = hashlib.sha256()
            with source.open(item) as stream:
                while chunk := stream.read(MIB): digest.update(chunk)
            if digest.hexdigest() != expected_hash:
                raise ValueError(f"archive differs from authored bytes: {item.filename}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    compiler = args.compiler.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "openc.sh28.reproducible_packages.v1", "status": "FAIL", "published": False,
              "release_state": "QUALIFICATION_CANDIDATE_ONLY", "archives": {}}
    try:
        report["source_plan"] = verify_plan(root, root / "release/SH21_NATIVE_RELEASE_PLAN.tsv")
        report["source_inventory"] = verify_inventory(root, True)
        if report["source_inventory"]["status"] != "PASS":
            raise ValueError("SH-28 source inventory/release-plan integration is incomplete")
        report["compiler"] = inspect(compiler)
        if report["compiler"]["status"] != "PASS": raise ValueError("shipping PE does not pass size gate")
        version = (root / "VERSION").read_text(encoding="utf-8").strip()
        if not version or any(c not in "0123456789.-abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ" for c in version):
            raise ValueError("unsafe candidate version")
        report["version"] = version
        prefix = f"OpenC-{version}/"
        paths = (root / "release/SH21_NATIVE_RELEASE_PLAN.tsv").read_text(encoding="utf-8").splitlines()[1:]
        entries = {name: root / name for name in paths if name != "MANIFEST.sha256"}
        manifest = "".join(f"{sha(path)}  {name}\n" for name, path in sorted(entries.items())).encode()
        entries["MANIFEST.sha256"] = manifest
        report["source_entries"] = len(entries)
        for kind, members, folder in (("source", entries, prefix), ("shipping", {"openc.exe": compiler}, "")):
            for side in ("a", "b"):
                name = f"{kind}-{side}.zip"
                report["archives"][name] = archive(output / name, members, folder)
                check(output / name, members, folder)
            if report["archives"][f"{kind}-a.zip"] != report["archives"][f"{kind}-b.zip"]:
                raise ValueError(f"independent {kind} packages differ")
        report["compiler_unchanged"] = report["compiler"]["sha256"] == sha(compiler)
        report["status"] = "PASS" if report["compiler_unchanged"] else "FAIL"
    except (OSError, ValueError, KeyError, zipfile.BadZipFile) as error:
        report["error"] = str(error)
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
