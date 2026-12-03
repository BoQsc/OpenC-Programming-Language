"""Require both clean hosted SH-28 matrices to name the same frozen candidate."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from verify_sh28_final import ROOT, gates, write


def verify(first: dict, second: dict, revision: str) -> dict:
    errors = []
    required = {g.name for g in gates(ROOT, Path("openc.exe"), Path("proof"))}
    for label, value in (("A", first), ("B", second)):
        if value.get("schema") != "openc.sh28.final_matrix.v1" or value.get("status") != "PASS":
            errors.append(label + ": complete matrix did not pass")
        if value.get("partial") is not False or value.get("preflight_errors") or value.get("failed_gates"):
            errors.append(label + ": incomplete or failed evidence")
        if value.get("revision") != revision:
            errors.append(label + ": revision mismatch")
        rows = value.get("gates", [])
        if len(rows) != len(required) or {r.get("name") for r in rows} != required:
            errors.append(label + ": required matrix membership differs")
        compiler_sha = value.get("compiler", {}).get("sha256")
        source = value.get("source_fingerprint")
        if not compiler_sha or not source or len(compiler_sha) != 64 or len(source) != 64:
            errors.append(label + ": missing source/compiler fingerprints")
        if any(r.get("status") != "PASS" or r.get("compiler_sha256") != compiler_sha or r.get("source_fingerprint") != source for r in rows):
            errors.append(label + ": gate identity or result differs")
    for name, a, b in (("compiler", first.get("compiler", {}).get("sha256"), second.get("compiler", {}).get("sha256")),
                       ("source", first.get("source_fingerprint"), second.get("source_fingerprint")),
                       ("asset bundle", first.get("asset_bundle", {}).get("sha256"), second.get("asset_bundle", {}).get("sha256"))):
        if not a or a != b:
            errors.append("independent " + name + " fingerprints differ or are absent")
    return {"schema": "openc.sh28.independent_pair.v1", "status": "FAIL" if errors else "PASS",
            "revision": revision, "compiler_sha256": first.get("compiler", {}).get("sha256"),
            "source_fingerprint": first.get("source_fingerprint"), "errors": errors,
            "milestone_complete": not errors, "code_qualification_complete": not errors,
            "publication_verified": False,
            "remaining_code_qualification_gates": [] if not errors else ["two passing independent complete matrices on the same final source/compiler"],
            "remaining_release_gates": ["owner-authorized publication and exact download-back hashes"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--first", type=Path, required=True)
    parser.add_argument("--second", type=Path, required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        report = verify(json.loads(args.first.read_text(encoding="utf-8-sig")), json.loads(args.second.read_text(encoding="utf-8-sig")), args.revision)
    except (OSError, ValueError, TypeError) as error:
        report = {"status": "FAIL", "errors": [str(error)],
                  "milestone_complete": False, "code_qualification_complete": False,
                  "publication_verified": False}
    write(args.output, report)
    print(json.dumps(report, indent=2))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
