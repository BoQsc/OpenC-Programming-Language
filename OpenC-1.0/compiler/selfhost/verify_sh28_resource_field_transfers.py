"""Check legal consuming-resource field paths and ownership rejection guards.

Uses the native shared frontend (--native-check), without linking intentionally
external consuming operations. Checks the real system.memory module separately.
No standard-library source or compiler source is modified by this verifier.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys
import time

from verify_sh28_core_differential import ROOT, artifact, broken, child, unraw

BASE = """resource Part { usize id; }
resource Pair { Part first; Part second; usize label; }
resource Bytes { own ptr byte data; usize length; }
resource Nested { Bytes left; Bytes right; }
void release(own ptr byte data);
void take(own Part value);
void take_bytes(own Bytes value);
void take_pair(own Pair value);
void take_second(i32 tag, own Part value);
void take_two(own Part first, own Part second);
void observe(ref const Pair value);
void peek(ptr byte value);
Pair make_pair();
"""

CASES = [
    ("std-memory-destructor-shape", True, "void dispose_fields(own Bytes bytes){release(bytes.data);}"),
    ("sibling-resource-slots", True, "void dispose_fields(own Pair p){take(p.first);take(p.second);}"),
    ("nested-distinct-paths", True, "void dispose_fields(own Nested n){release(n.left.data);release(n.right.data);}"),
    ("second-own-argument", True, "void dispose_fields(own Pair p){take_second(1,p.first);take_second(2,p.second);}"),
    ("two-own-arguments", True, "void dispose_fields(own Pair p){take_two(p.first,p.second);}"),
    ("whole-forward", True, "void dispose_fields(own Pair p){take_pair(p);}"),
    ("plain-field-after-dismantle", True, "usize dispose_fields(own Pair p){take(p.first);usize label=p.label;take(p.second);return label;}"),
    ("if-else-exactly-once", True, "void dispose_fields(own Bytes b,bool flag){if flag{release(b.data);}else{release(b.data);}}"),
    ("branch-returns-exactly-once", True, "void dispose_fields(own Bytes b,bool flag){if flag{release(b.data);return;}release(b.data);}"),
    ("nested-block-transfers", True, "void dispose_fields(own Pair p){{take(p.first);}unsafe{take(p.second);}}"),
    ("own-token-with-comments", True, "void dispose_fields(own /* marker */ Bytes b){release(b.data);}"),
    ("two-independent-owners", True, "void dispose_fields(own Bytes a,own Bytes b){release(a.data);release(b.data);}"),
    ("irrelevant-calls-around-transfer", True, "void scalar(i32 value);void dispose_fields(own Bytes b){scalar(1);release(b.data);scalar(2);}"),
    ("overload-retains-own-mode", True, "void choose(i32 value);void choose(own Part value);void dispose_fields(own Pair p){choose(p.first);choose(p.second);}"),
    ("own-pointer-direct-transfer", True, "void dispose_fields(own ptr byte data){release(data);}"),
    ("ordinary-local-no-disassembly", False, "void bad(){Pair p=make_pair();take(p.first);take_pair(p);}"),
    ("borrowed-parameter-no-disassembly", False, "void bad(ref Pair p){take(p.first);}"),
    ("unmarked-parameter-no-disassembly", False, "void bad(Pair p){take(p.first);take(p.second);}"),
    ("cleanup-reserved-no-disassembly", False, "void bad(own Pair p){scope take_pair(p);take(p.first);}"),
    ("nonown-pointer-is-view", False, "resource View{ptr byte data;}void bad(own View v){release(v.data);}"),
    ("duplicate-sibling-slot", False, "void bad(own Pair p){take(p.first);take(p.first);take(p.second);}"),
    ("duplicate-own-arguments", False, "void bad(own Pair p){take_two(p.first,p.first);take(p.second);}"),
    ("duplicate-nested-slot", False, "void bad(own Nested n){release(n.left.data);release(n.left.data);release(n.right.data);}"),
    ("parent-then-child", False, "void bad(own Nested n){take_bytes(n.left);release(n.left.data);take_bytes(n.right);}"),
    ("child-then-parent", False, "void bad(own Nested n){release(n.left.data);take_bytes(n.left);take_bytes(n.right);}"),
    ("whole-borrow-after-dismantle", False, "void bad(own Pair p){take(p.first);observe(p);take(p.second);}"),
    ("whole-transfer-after-dismantle", False, "void bad(own Pair p){take(p.first);take_pair(p);}"),
    ("whole-return-after-dismantle", False, "Pair bad(own Pair p){take(p.first);return p;}"),
    ("live-sibling-at-return", False, "void bad(own Pair p){take(p.first);return;}"),
    ("live-nested-at-return", False, "void bad(own Nested n){release(n.left.data);}"),
    ("conditional-missing-transfer", False, "void bad(own Bytes b,bool flag){if flag{release(b.data);}}"),
    ("early-return-live-slot", False, "void bad(own Bytes b,bool flag){if flag{return;}release(b.data);}"),
    ("read-transferred-pointer", False, "void bad(own Bytes b){release(b.data);peek(b.data);}"),
    ("field-replacement", False, "void bad(own Bytes b){b.data=null;release(b.data);}"),
    ("own-in-comment-is-not-authority", False, "void bad(/* own */ Pair p){take(p.first);take(p.second);}"),
    ("own-in-type-name-is-not-authority", False, "resource ownable{Part first;Part second;}void bad(ownable p){take(p.first);take(p.second);}"),
    ("own-in-field-comment-is-not-slot", False, "resource View{ptr byte /* own */ data;}void bad(own View v){release(v.data);}"),
    ("own-pointer-direct-double-transfer", False, "void bad(own ptr byte data){release(data);release(data);}"),
    ("borrowed-second-owner", False, "void bad(own Bytes a,ref Bytes b){release(a.data);release(b.data);}"),
    ("ordinary-struct-field-stays-checked", False, "struct View{ptr byte data;}void bad(own Bytes b,ref View v){release(b.data);release(v.data);}"),
    ("overload-double-transfer", False, "void choose(i32 value);void choose(own Part value);void bad(own Pair p){choose(p.first);choose(p.first);choose(p.second);}"),
]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--compiler", type=Path, required=True)
    p.add_argument("--timeout", type=float, default=20)
    p.add_argument("--output", type=Path, default=ROOT / "build-output/z28/resource-fields/probes")
    args = p.parse_args()
    args.compiler = args.compiler.resolve()
    work = args.output.resolve() / (time.strftime("%Y%m%d-%H%M%S") + "-" + str(os.getpid()))
    work.mkdir(parents=True)
    report = {"schema": "sh28-resource-field-transfers-v1", "compiler": artifact(args.compiler), "rows": []}
    path = work / "report.json"
    specs = list(CASES) + [("actual-system-memory-module", True, "")]
    for name, accept, body in specs:
        folder = work / name; folder.mkdir()
        source = folder / "main.p"
        source.write_text((BASE + body if body else "") + "\ni32 main(){return 0;}\n", encoding="utf-8")
        modules = {"probe": [source.as_posix()]}
        if not body:
            modules["system.memory"] = [(ROOT / "standard_library/system.memory/source/memory.p").as_posix()]
        project = folder / "openc.project.json"
        project.write_text(json.dumps({"name": name, "edition": "OpenC 1.0", "profile": "standard", "target": "windows-x86_64", "modules": modules}, indent=2))
        result = child([args.compiler, "--native-check", project], folder, args.timeout)
        diagnostic = unraw(result, "stdout") + unraw(result, "stderr")
        genuine_rejection = any(x in diagnostic for x in (b"ERROR ", b"ACCEPTANCE_ERROR", b"SEMANTIC_ERROR", b"OPENC-BACKEND-SYNTAX"))
        passed = not broken(result) and (result["code"] == 0 if accept else result["code"] != 0 and genuine_rejection)
        report["rows"].append({"case": name, "expected_accept": accept, "passed": passed, "check": result})
        path.write_text(json.dumps(report, indent=2), encoding="utf-8")
        print("PASS" if passed else "FAIL", name, flush=True)
    report["passed"] = all(r["passed"] for r in report["rows"]) and report["compiler"] == artifact(args.compiler)
    path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("REPORT", path)
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
