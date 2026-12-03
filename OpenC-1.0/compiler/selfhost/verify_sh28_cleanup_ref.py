"""Focused shared-checker evidence for OPENC-CLEANUP-REF-001.

Native frontend cases require the actual rule on rejection. REPL cases verify
that rejecting a later cell preserves the registered referent through reset.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import sys
import time

from verify_sh28_core_differential import ROOT, artifact, broken, child, unraw

DECLARATIONS = """void show(ref i32 x){}
void read(ref const i32 x){}
void write(ref i32 x){x=7;}
void second(i32 tag,ref i32 x){x=7;}
struct Pair{i32 left;i32 right;}
void read_pair(ref const Pair p){}
resource R{i32 value;}
void observe(ref const R r){}
void dispose(own R r){}
"""
CASES = [
    ("direct-write", False, "i32 main(){i32 x=2;scope show(x);x=7;return 0;}"),
    ("const-cleanup-write", False, "i32 main(){i32 x=2;scope read(x);x=7;return 0;}"),
    ("compound-write", False, "i32 main(){i32 x=2;scope read(x);x+=7;return 0;}"),
    ("alias-write", False, "i32 main(){i32 x=2;ref i32 q=x;scope show(x);q=7;return 0;}"),
    ("borrow-via-alias", False, "i32 main(){i32 x=2;ref i32 q=x;scope show(q);x=7;return 0;}"),
    ("alias-chain", False, "i32 main(){i32 x=2;ref i32 q=x;ref i32 r=q;scope show(r);x=7;return 0;}"),
    ("mutating-call", False, "i32 main(){i32 x=2;scope read(x);write(x);return 0;}"),
    ("second-mutating-argument", False, "i32 main(){i32 x=2;scope read(x);second(1,x);return 0;}"),
    ("field-write", False, "i32 main(){Pair p=Pair{left=2,right=3};scope read(p.left);p.left=7;return 0;}"),
    ("parent-write", False, "i32 main(){Pair p=Pair{left=2,right=3};scope read(p.left);p=Pair{left=7,right=8};return 0;}"),
    ("child-write", False, "i32 main(){Pair p=Pair{left=2,right=3};scope read_pair(p);p.left=7;return 0;}"),
    ("field-alias-write", False, "i32 main(){Pair p=Pair{left=2,right=3};ref i32 q=p.left;scope read(q);p.left=7;return 0;}"),
    ("nested-block-write", False, "i32 main(){i32 x=2;scope read(x);{x=7;}return 0;}"),
    ("branch-write", False, "i32 main(){i32 x=2;scope read(x);if x==2{x=7;}return 0;}"),
    ("destruction", False, "i32 main(){i32 x=2;ref i32 q=x;scope read(x);destroy(q);return 0;}"),
    ("reconstruction", False, "i32 main(){i32 x=2;ref i32 q=x;scope read(x);construct(q,7);return 0;}"),
    ("resource-consume", False, "i32 main(){R r=R{value=2};scope observe(r);dispose(r);return 0;}"),
    ("resource-move-initializer", False, "i32 main(){R r=R{value=2};scope observe(r);R s=r;dispose(s);return 0;}"),
    ("write-before-registration", True, "i32 main(){i32 x=2;x=7;scope show(x);return 0;}"),
    ("write-after-inner-cleanup", True, "i32 main(){i32 x=2;{scope show(x);}x=7;return 0;}"),
    ("sibling-field-write", True, "i32 main(){Pair p=Pair{left=2,right=3};scope read(p.left);p.right=7;return 0;}"),
    ("different-object-field", True, "i32 main(){Pair p=Pair{left=2,right=3};Pair q=Pair{left=4,right=5};scope read(p.left);q.left=7;return 0;}"),
    ("const-observation", True, "i32 main(){i32 x=2;scope read(x);read(x);return x;}"),
    ("by-value-cleanup", True, "void value(i32 x){}i32 main(){i32 x=2;scope value(x);x=7;return 0;}"),
    ("unrelated-nested-binding", True, "i32 main(){i32 x=2;scope read(x);{i32 y=4;y=7;}return 0;}"),
    ("multiple-const-cleanup-borrows", True, "i32 main(){i32 x=2;scope read(x);scope read(x);return 0;}"),
]
SESSIONS = [
    ("reject-write-retain-two", "void show(ref i32 x){i32 y=x;io.print(y);}\ni32 x=2;\nscope show(x);\nx=7;\n:reset\n:quit\n", b"2", 1),
    ("const-reject-write-retain-two", "void show(ref const i32 x){i32 y=x;io.print(y);}\ni32 x=2;\nscope show(x);\nx=7;\n:reset\n:quit\n", b"2", 1),
    ("by-value-capture-remains-legal", "void show(i32 x){io.print(x);}\ni32 x=2;\nscope show(x);\nx=7;\n:reset\n:quit\n", b"2", 0),
]

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--compiler", type=Path, required=True)
    p.add_argument("--output", type=Path, default=ROOT / "build-output/z28/cleanup-ref/probes")
    p.add_argument("--timeout", type=float, default=20)
    args = p.parse_args()
    compiler = args.compiler.resolve()
    work = args.output.resolve() / (time.strftime("%Y%m%d-%H%M%S") + "-" + str(os.getpid()))
    work.mkdir(parents=True)
    report = {"schema":"openc.sh28.cleanup_ref.v1", "compiler":artifact(compiler), "rows":[]}
    for name, accept, body in CASES:
        folder = work / name; folder.mkdir()
        source = folder / "main.p"; source.write_text(DECLARATIONS + body, encoding="utf-8")
        project = folder / "openc.project.json"
        project.write_text(json.dumps({"name":name, "edition":"OpenC 1.0", "profile":"standard", "target":"windows-x86_64", "modules":{"probe":[source.as_posix()]}}))
        result = child([compiler, "--native-check", project], folder, args.timeout)
        diagnostic = unraw(result,"stdout") + unraw(result,"stderr")
        passed = not broken(result) and (result["code"] == 0 if accept else result["code"] != 0 and b"OPENC-CLEANUP-REF-001" in diagnostic)
        report["rows"].append({"case":name,"expected_accept":accept,"passed":passed,"check":result})
        print("PASS" if passed else "FAIL", name, flush=True)
    for name, source, expected, errors in SESSIONS:
        result = child([compiler,"repl"], work, args.timeout, source.encode())
        diagnostic = unraw(result,"stderr")
        passed = not broken(result) and result["code"] == 0 and unraw(result,"stdout") == expected and diagnostic.count(b"error[SH28-CHECK]") == errors and (b"OPENC-CLEANUP-REF-001" in diagnostic if errors else not diagnostic)
        report["rows"].append({"case":name,"passed":passed,"repl":result})
        print("PASS" if passed else "FAIL", name, flush=True)
    report["passed"] = all(r["passed"] for r in report["rows"]) and report["compiler"] == artifact(compiler)
    (work / "report.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
    print("REPORT",work / "report.json")
    return 0 if report["passed"] else 1

if __name__ == "__main__":
    sys.exit(main())
