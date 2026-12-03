"""Check exact output forwarding and reject partial, aliased or initialized targets."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

LEAF = 'status leaf(out i32 x) { x = 42; return status{code = 0}; }\n'
MAIN = 'i32 main() { i32 x; status s = wrap(out x); if !s.ok { return 1; } return x; }\n'
CASES = [
    ("direct", LEAF + 'status wrap(out i32 x) { return leaf(out x); }\n' + MAIN, 42),
    ("local-proof", LEAF + 'status wrap(out i32 x) { status s=leaf(out x); return s; }\n' + MAIN, 42),
    ("nested-value-argument", 'i32 add(i32 x,i32 y){return x+y;} status leaf(i32 n,out i32 x){x=n;return status{code=0};} status wrap(out i32 x){return leaf(add(19,23),out x);}' + MAIN, 42),
    ("reordered", 'status leaf(out i32 x,out i32 y){x=1;y=2;return status{code=0};} status wrap(out i32 x,out i32 y){return leaf(out y,out x);} i32 main(){i32 x;i32 y;status s=wrap(out x,out y);if !s.ok{return 1;}return x*10+y;}', 21),
    ("conditional-return", LEAF + 'status wrap(bool flag,out i32 x){if flag{x=7;return status{code=0};}return leaf(out x);} i32 main(){i32 x;status s=wrap(false,out x);if !s.ok{return 1;}return x;}', 42),
    ("missing", LEAF + 'status wrap(out i32 x,out i32 y){return leaf(out x);} i32 main(){return 0;}', None),
    ("duplicate", 'status leaf(out i32 x,out i32 y){x=1;y=2;return status{code=0};} status wrap(out i32 x,out i32 y){return leaf(out x,out x);} i32 main(){return 0;}', None),
    ("different-local", LEAF + 'status wrap(out i32 x){i32 local;return leaf(out local);} i32 main(){return 0;}', None),
    ("wrong-type", LEAF + 'status wrap(out i64 x){return leaf(out x);} i32 main(){return 0;}', None),
    ("already-initialized", LEAF + 'status wrap(out i32 x){x=1;return leaf(out x);} i32 main(){return 0;}', None),
    ("conditionally-initialized", LEAF + 'status wrap(bool flag,out i32 x){if flag{x=1;}return leaf(out x);} i32 main(){return 0;}', None),
    ("read-output-as-input", 'status leaf(i32 n,out i32 x){x=n;return status{code=0};} status wrap(out i32 x){return leaf(x,out x);} i32 main(){return 0;}', None),
    ("nested-carrier", LEAF + 'status wrap(out i32 x){return status{code=leaf(out x).code};} i32 main(){return 0;}', None),
]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True, help="fresh evidence directory")
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    identity = hashlib.sha256(compiler.read_bytes()).hexdigest()
    rows = []
    for name, source, expected in CASES:
        directory = output / name
        directory.mkdir()
        (directory / "main.p").write_text(source, encoding="utf-8")
        project = directory / "openc.project.json"
        project.write_text(json.dumps({"name": name, "edition": "OpenC 1.0", "profile": "standard",
            "target": "windows-x86_64", "modules": {"test.main": ["main.p"]}}), encoding="utf-8")
        executable = directory / "program.exe"
        built = subprocess.run([str(compiler), "build", f"--project={project}", f"--output={executable}", "--no-cache"], capture_output=True, timeout=30)
        row = {"case": name, "expected_exit": expected, "build_exit": built.returncode,
               "stdout": built.stdout.decode("utf-8", errors="replace"),
               "stderr": built.stderr.decode("utf-8", errors="replace"),
               "source_sha256": hashlib.sha256(source.encode()).hexdigest(), "passed": False}
        if expected is None:
            row["passed"] = built.returncode == 1 and not executable.exists() and (
                "SEMANTIC_ERROR" in row["stdout"] or "ERROR " in row["stdout"])
        elif built.returncode == 0:
            ran = subprocess.run([str(executable)], capture_output=True, timeout=10)
            row["run_exit"] = ran.returncode
            row["passed"] = ran.returncode == expected and not ran.stdout and not ran.stderr
        rows.append(row)
        print("PASS" if row["passed"] else "FAIL", name, flush=True)
    unchanged = hashlib.sha256(compiler.read_bytes()).hexdigest() == identity
    report = {"schema": "openc.sh28.out_forward.v1", "compiler_sha256": identity, "compiler_unchanged": unchanged,
              "status": "PASS" if unchanged and all(row["passed"] for row in rows) else "FAIL", "cases": rows}
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
