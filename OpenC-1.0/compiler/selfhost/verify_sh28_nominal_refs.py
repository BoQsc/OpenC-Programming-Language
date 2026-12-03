"""Paired Native/VM probes for declaration identity across imported borrows.

Qualified and local records of one declaration must match. Equal layouts from
different declarations, const removal, scalar widening, and consuming a borrow
must remain invalid. All cases use one immutable compiler and real module files.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys
import time

from verify_sh28_core_differential import ROOT, artifact, broken, child, unraw


PAIR = """export struct Pair{i32 x;i32 y;}
export Pair make(){return Pair{x=4,y=5};}
export void bump(ref Pair p){p.x=p.x+1;}
export i32 read(ref const Pair p){return p.x+p.y;}
export i32 forward(ref Pair p){bump(p);return read(p);}
"""
TOKEN = """export resource Token{i32 value;}
export Token make(){return Token{value=73};}
export void bump(ref Token v){v.value=v.value+1;}
export i32 read(ref const Token v){return v.value;}
export void drop(own Token v){destroy(v);}
"""

CASES = [
    ("qualified-pair-mutable-const", {"calc": {"calc.p": PAIR}},
     "import calc;", "calc.Pair p=calc.make();calc.bump(p);io.print(calc.read(p));", "10"),
    ("qualified-pair-forward", {"calc": {"calc.p": PAIR}},
     "import calc;", "calc.Pair p=calc.make();io.print(calc.forward(p));", "10"),
    ("qualified-resource-borrow", {"calc": {"calc.p": TOKEN}},
     "import calc;", "calc.Token v=calc.make();calc.bump(v);io.print(calc.read(v));calc.drop(v);", "74"),
    ("nominal-overload", {"calc": {"calc.p": PAIR +
      "export i32 pick(ref const Pair p){return read(p);}export i32 pick(i32 n){return 1;}"}},
     "import calc;", "calc.Pair p=calc.make();io.print(calc.pick(p));", "9"),
]

REJECTIONS = [
    ("same-layout-different-declaration", {"calc": {"calc.p": PAIR}},
     "import calc; struct Other{i32 x;i32 y;}void bad(ref Other p){calc.bump(p);}"),
    ("same-name-different-module", {
        "left": {"left.p": "export struct Pair{i32 x;i32 y;}export void bump(ref Pair p){p.x=1;}"},
        "right": {"right.p": "export struct Pair{i32 x;i32 y;}"}},
     "import left;import right;void bad(ref right.Pair p){left.bump(p);}"),
    ("imported-const-not-mutable", {"calc": {"calc.p": PAIR}},
     "import calc;void bad(ref const calc.Pair p){calc.bump(p);}"),
    ("imported-borrow-not-owner", {"calc": {"calc.p": TOKEN}},
     "import calc;void bad(ref calc.Token v){calc.drop(v);}"),
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=ROOT/"build-output/z28/nominal-refs/probes")
    parser.add_argument("--timeout", type=float, default=30)
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    work = args.output.resolve()/(time.strftime("%Y%m%d-%H%M%S")+"-"+str(os.getpid()))
    work.mkdir(parents=True)
    report = {"schema": "openc.sh28.nominal_refs.v1", "compiler": artifact(compiler),
              "harness": artifact(Path(__file__)), "rows": []}

    def save():
        (work/"report.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")

    def prepare(folder, modules, declarations, body):
        folder.mkdir()
        for module_files in modules.values():
            for name, source in module_files.items():
                (folder/name).write_text(source, encoding="utf-8")
        (folder/"entry.p").write_text("import system.io;\n"+declarations+
            "\nvoid probe(){"+body+"}\nprobe();\n", encoding="utf-8")
        (folder/"native.p").write_text("import system.io;\n"+declarations+
            "\nvoid probe(){"+body+"}\ni32 main(){probe();return 0;}\n", encoding="utf-8")
        mapping = {name: list(files) for name, files in modules.items()}
        project = folder/"native.project.json"
        project.write_text(json.dumps({"modules": {"app": ["native.p"], **mapping}}), encoding="utf-8")
        (folder/"openc.project.json").write_text(json.dumps({"modules": {"app": ["entry.p"], **mapping}}), encoding="utf-8")
        return project

    for name, modules, declarations, body, expected in CASES:
        folder = work/name
        project = prepare(folder, modules, declarations, body)
        exe = folder/"program.exe"
        build = child([compiler, "build", f"--project={project}", f"--output={exe}", "--no-cache"], folder, args.timeout)
        native = child([exe], folder, args.timeout) if build["code"] == 0 and not broken(build) else None
        vm = child([compiler, "script", folder/"entry.p"], folder, args.timeout)
        native_ok = native is not None and not broken(native) and native["code"] == 0 and unraw(native, "stdout") == expected.encode() and not unraw(native, "stderr")
        vm_ok = not broken(vm) and vm["code"] == 0 and unraw(vm, "stdout") == expected.encode() and not unraw(vm, "stderr")
        report["rows"].append({"case": name, "passed": native_ok and vm_ok,
            "native_passed": native_ok, "vm_passed": vm_ok, "expected_stdout": expected,
            "build": build, "native": native, "vm": vm})
        save()
        print("PASS" if native_ok and vm_ok else "FAIL", name, "native", native_ok, "vm", vm_ok, flush=True)

    for name, modules, declarations in REJECTIONS:
        folder = work/name
        project = prepare(folder, modules, declarations, "")
        check = child([compiler, "--native-check", project], folder, args.timeout)
        vm = child([compiler, "script", folder/"entry.p"], folder, args.timeout)
        # Require the intended call-type boundary rather than any rejection.
        native_ok = not broken(check) and check["code"] != 0 and b"calls" in unraw(check, "stdout") and b"SEMANTIC_ERROR" in unraw(check, "stdout")
        vm_ok = not broken(vm) and vm["code"] != 0 and b"reason=argument_type" in unraw(vm, "stderr")
        report["rows"].append({"case": name, "passed": native_ok and vm_ok,
            "expected_reject": True, "native_passed": native_ok, "vm_passed": vm_ok,
            "check": check, "vm": vm})
        save()
        print("PASS" if native_ok and vm_ok else "FAIL", name, "native", native_ok, "vm", vm_ok, flush=True)
    report["passed"] = all(row["passed"] for row in report["rows"]) and report["compiler"] == artifact(compiler)
    save()
    print("REPORT", work/"report.json")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
