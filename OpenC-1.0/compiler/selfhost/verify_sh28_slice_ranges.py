"""Execute omitted slice endpoints and alias/evaluation-order contracts."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess


CASES = [
    ("struct-array-local-field-width", "struct P{i32 x;}i32 main(){P[1] a={P{x=3}};return a[0].x;}", 3, ""),
    ("struct-slice-argument-field-width", "struct P{i32 x;}i32 read(P[] a){return a[0].x;}i32 main(){P[1] a={P{x=3}};return read(a);}", 3, ""),
    ("struct-slice-copy-field-width", "struct P{i32 x;i32 y;}i32 main(){P[1] a={P{x=3,y=99}};P[] s=a;return s[0].x+s[0].y;}", 102, ""),
    ("struct-slice-fifth-argument", "struct P{i32 x;}i32 read(i32 a,i32 b,i32 c,i32 d,P[] e){return e[0].x;}i32 main(){P[1] a={P{x=3}};return read(0,0,0,0,a);}", 3, ""),
    ("disjoint-open-ranges", "i32 main(){i32[4] a={1,2,3,4};i32[] l=a[..2];i32[] r=a[2..];l[0]=5;r[0]=6;return a[0]+a[2];}", 11, ""),
    ("whole-open-range", "i32 main(){i32[3] a={1,2,3};i32[] s=a[..];s[2]=9;return a[2]+cast(i32,s.length);}", 12, ""),
    ("empty-prefix", "i32 main(){i32[3] a={1,2,3};i32[] s=a[..0];return cast(i32,s.length);}", 0, ""),
    ("empty-suffix", "i32 main(){i32[3] a={1,2,3};i32[] s=a[3..];return cast(i32,s.length);}", 0, ""),
    ("nested-open-range", "i32 main(){i32[4] a={1,2,3,4};i32[] s=a[1..];i32[] t=s[..2];t[1]=9;return a[2]+cast(i32,t.length);}", 11, ""),
    ("base-evaluated-once", 'import system.io;i32[] view(i32[] a){io.print("base;");return a;}i32 main(){i32[3] a={1,2,3};i32[] s=view(a)[1..];return s[0]+cast(i32,s.length);}', 4, "base;"),
    ("bounds-evaluated-once-in-order", 'import system.io;usize lo(){io.print("lo;");return 1;}usize hi(){io.print("hi;");return 3;}i32 main(){i32[4] a={1,2,3,4};i32[] s=a[lo()..hi()];return s[0]+s[1];}', 5, "lo;hi;"),
    ("dynamic-upper-fault", 'usize hi(){return 4;}i32 main(){i32[3] a={1,2,3};i32[] s=a[..hi()];return cast(i32,s.length);}', None, ""),
    ("dynamic-lower-fault", 'usize lo(){return 4;}i32 main(){i32[3] a={1,2,3};i32[] s=a[lo()..];return cast(i32,s.length);}', None, ""),
    ("dynamic-reversed-fault", 'usize lo(){return 2;}usize hi(){return 1;}i32 main(){i32[3] a={1,2,3};i32[] s=a[lo()..hi()];return cast(i32,s.length);}', None, ""),
]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    identity = hashlib.sha256(compiler.read_bytes()).hexdigest()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    rows = []
    for name, program, expected, printed in CASES:
        folder = output / name
        folder.mkdir()
        source = folder / "main.p"
        source.write_text(program + "\n", encoding="utf-8")
        executable = folder / "program.exe"
        build = subprocess.run([str(compiler), "build", str(source), "--output=" + str(executable), "--no-cache"], capture_output=True, timeout=30)
        row = {"case": name, "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(), "build_exit": build.returncode, "passed": False}
        if build.returncode == 0:
            native = subprocess.run([str(executable)], capture_output=True, cwd=folder, timeout=10)
            script = folder / "script.p"
            script.write_text("import system.io;\n" + program + '\ni32 value=main();io.print("RESULT=");io.print(value);\n', encoding="utf-8")
            vm = subprocess.run([str(compiler), "script", str(script)], capture_output=True, cwd=folder, timeout=10)
            row["native"] = {"exit": native.returncode, "stdout": native.stdout.decode("utf-8", "replace"), "stderr": native.stderr.decode("utf-8", "replace")}
            row["vm"] = {"exit": vm.returncode, "stdout": vm.stdout.decode("utf-8", "replace"), "stderr": vm.stderr.decode("utf-8", "replace")}
            if expected is None:
                row["passed"] = native.returncode == 70 and native.stdout == printed.encode() and b"OpenC checked failure" in native.stderr and vm.returncode == 1 and vm.stdout == printed.encode() and b"SH28-RUNTIME" in vm.stderr
            else:
                row["passed"] = native.returncode == expected and native.stdout == printed.encode() and not native.stderr and vm.returncode == 0 and vm.stdout == (printed + "RESULT=" + str(expected)).encode() and not vm.stderr
        else:
            row["build_stdout"] = build.stdout.decode("utf-8", "replace")
            row["build_stderr"] = build.stderr.decode("utf-8", "replace")
        rows.append(row)
        print("PASS" if row["passed"] else "FAIL", name, flush=True)
    unchanged = hashlib.sha256(compiler.read_bytes()).hexdigest() == identity
    passed = unchanged and all(row["passed"] for row in rows)
    report = {"schema": "openc.sh28.slice_ranges.v1", "status": "PASS" if passed else "FAIL", "compiler_sha256": identity, "compiler_unchanged": unchanged, "cases": rows}
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
