"""Focused native optional-payload and const-slice regression probes.

No compiler/evaluator is built or modified. Each source is compiled through
the shipping file CLI and executed in its own directory with bounded children.
Expected values anchor semantics independently of the interpreter. Optional
--baseline records the pre-fix compiler's observations without requiring parity.
"""
from __future__ import annotations

import argparse
from collections import Counter
import json
import os
from pathlib import Path
import sys
import time

from verify_sh28_core_differential import ROOT, artifact, broken, child, unraw


def case(name, source, result=0, stdout="", mode="accept"):
    return dict(id=name, source=source, result=result, stdout=stdout, mode=mode)


CASES = [
    case("optional-literal-42", "i32 main(){optional i32 n=42;if n.present{return n.value;}return 0;}", 42),
    case("optional-parameter-5", "i32 read(optional i32 n){if !n.present{return 0;}return n.value;} i32 main(){optional i32 n=5;return read(n);}", 5),
    case("optional-zero-is-present", "i32 main(){optional i32 n=0;if n.present{return n.value+9;}return 1;}", 9),
    case("optional-false-is-present", "i32 main(){optional bool n=false;if n.present{if n.value{return 1;}return 7;}return 2;}", 7),
    case("optional-bool-variable", "i32 main(){bool b=false;optional bool n=b;if n.present{if n.value{return 1;}return 8;}return 2;}", 8),
    case("optional-signed-negative", "i32 main(){optional i32 n=-7;if n.present{return n.value;}return 0;}", -7),
    case("optional-narrow-255", "i32 main(){optional u8 n=cast(u8,255);if n.present{return cast(i32,n.value);}return 0;}", 255),
    case("optional-narrow-signed", "i32 main(){optional i8 n=cast(i8,-128);if n.present{return cast(i32,n.value);}return 0;}", -128),
    case("optional-copy-and-reassign", "i32 main(){optional i32 a=42;optional i32 b=a;a=none;if b.present{return b.value;}return 0;}", 42),
    case("optional-none-to-value", "i32 main(){optional i32 n=none;n=42;if n.present{return n.value;}return 0;}", 42),
    case("optional-direct-return", "optional i32 make(){return 42;} i32 main(){optional i32 n=make();if n.present{return n.value;}return 0;}", 42),
    case("optional-wide-call-return", "optional i64 make(){return 4294967301;} i32 read(optional i64 n){if n.present{return cast(i32,n.value-4294967296);}return 0;} i32 main(){return read(make());}", 5),
    case("optional-text-two-words", 'import system.io; import system.text; i32 main(){optional text n="payload";if n.present{text s=n.value;io.println(s);return cast(i32,text.byte_length(s));}return 0;}', 7, "payload\n"),
    case("optional-float-payload", "i32 main(){optional f64 n=1.5;if n.present{if n.value==1.5{return 42;}}return 0;}", 42),
    case("optional-aggregate", "struct P{i32 x;i32 y;} i32 main(){optional P n=P{x=40,y=2};if n.present{return n.value.x+n.value.y;}return 0;}", 42),
    case("none-is-absent", "i32 main(){optional i32 n=none;if n.present{return 1;}return 6;}", 6),
    case("none-value-traps", "i32 main(){optional i32 n=none;return n.value;}", mode="checked-failure"),
    case("readonly-i32-length-index", 'import system.io; i32 main(){i32[2] a={1,2};i32[] m=a;const i32[] r=m;io.print(r.length);io.print(":");io.print(r[1]);io.println("");return r[0]+r[1];}', 3, "2:2\n"),
    case("readonly-direct-array", "i32 main(){i32[3] a={3,5,7};const i32[] r=a;return r[2];}", 7),
    case("readonly-byte-stride", "i32 main(){u8[3] a={11,22,33};const u8[] r=a;return cast(i32,r[2]);}", 33),
    case("readonly-i16-sign-stride", "i32 main(){i16[3] a={11,-22,33};const i16[] r=a;return cast(i32,r[1]);}", -22),
    case("readonly-i64-stride", "i32 main(){i64[2] a={4294967296,4294967301};const i64[] r=a;return cast(i32,r[1]-4294967296);}", 5),
    case("readonly-f32-stride", "i32 main(){f32[2] a={cast(f32,1.5),cast(f32,2.5)};const f32[] r=a;if r[1]==cast(f32,2.5){return 9;}return 0;}", 9),
    case("readonly-parameter-conversion", "i32 read(const i32[] r){return r[1];} i32 main(){i32[2] a={3,42};return read(a);}", 42),
    case("readonly-parameter-copy", "i32 read(const i32[] r){return cast(i32,r.length)+r[1];} i32 main(){i32[2] a={3,40};i32[] m=a;const i32[] r=m;return read(r);}", 42),
    case("readonly-observes-backing-mutation", "i32 main(){i32[2] a={1,2};i32[] m=a;const i32[] r=m;m[1]=42;return r[1];}", 42),
    case("readonly-empty-view", "i32 main(){i32[2] a={1,2};const i32[] r=a[1..1];return cast(i32,r.length);}"),
    case("readonly-bounds-trap", "i32 read(const i32[] r,usize index){return r[index];} i32 main(){i32[2] a={1,2};return read(a,2);}", mode="checked-failure"),
    case("readonly-cannot-be-writable", "void bad(const i32[] r){i32[] m=r;m[0]=1;} i32 main(){return 0;}", mode="reject"),
    case("readonly-cannot-write-element", "void bad(const i32[] r){r[0]=1;} i32 main(){return 0;}", mode="reject"),
    case("optional-implicit-narrowing-rejected", "i32 main(){optional i8 n=128;if n.present{return cast(i32,n.value);}return 0;}", mode="reject"),
    case("optional-checked-narrowing-traps", "i8 narrow(i32 v){return cast(i8,v);} i32 main(){optional i8 n=narrow(128);if n.present{return cast(i32,n.value);}return 0;}", mode="checked-failure"),
    case("ref-aggregate-to-fields", "struct B{usize length;usize capacity;} struct C{B tokens;B syntax;} void copy(ref B tokens,ref B syntax,ref C c){c.tokens=tokens;c.syntax=syntax;} i32 main(){B t=B{length=20,capacity=90};B s=B{length=22,capacity=100};C c=C{tokens=B{length=0,capacity=0},syntax=B{length=0,capacity=0}};copy(t,s,c);t.length=9;if c.tokens.capacity!=90 || c.syntax.capacity!=100{return 1;}return cast(i32,c.tokens.length+c.syntax.length);}", 42),
    case("ref-aggregate-local-value", "struct B{usize length;usize capacity;} i32 read(ref B src){B value=src;value.length=42;if src.length!=3{return 1;}return cast(i32,value.length);} i32 main(){B b=B{length=3,capacity=99};return read(b);}", 42),
    case("ref-aggregate-constructor", "struct B{usize length;usize capacity;} struct C{B value;} C make(ref B b){return C{value=b};} i32 main(){B b=B{length=42,capacity=99};C c=make(b);b.length=3;if c.value.capacity!=99{return 1;}return cast(i32,c.value.length);}", 42),
    case("ref-aggregate-hidden-return", "struct B{usize length;usize capacity;} B copy(ref const B b){return b;} i32 main(){B b=B{length=42,capacity=99};B value=copy(b);b.length=3;if value.capacity!=99{return 1;}return cast(i32,value.length);}", 42),
    case("ref-aggregate-small-return", "struct P{i32 x;i32 y;} P copy(ref P p){return p;} i32 main(){P p=P{x=20,y=22};P value=copy(p);p.x=3;return value.x+value.y;}", 42),
    case("ref-aggregate-byte-return", "struct P{u8 x;} P copy(ref P p){return p;} i32 main(){P p=P{x=42};P value=copy(p);p.x=3;return cast(i32,value.x);}", 42),
    case("ref-aggregate-return-before-cleanup", "struct P{i32 x;} void mutate(ref P p){p.x=9;} P copy(ref P p){scope mutate(p);return p;} i32 main(){P p=P{x=42};P value=copy(p);if p.x!=9{return 1;}return value.x;}", 42),
    case("ref-aggregate-assignment-through-ref", "struct B{usize length;usize capacity;} void copy(ref B a,ref B b){b=a;} i32 main(){B a=B{length=42,capacity=99};B b=B{length=0,capacity=0};copy(a,b);a.length=3;if b.capacity!=99{return 1;}return cast(i32,b.length);}", 42),
    case("ref-aggregate-binding-keeps-alias", "struct B{usize length;usize capacity;} i32 main(){B b=B{length=3,capacity=99};ref B alias=b;alias.length=42;return cast(i32,b.length);}", 42),
    case("ref-aggregate-small-value-argument", "struct P{i32 x;i32 y;} i32 sum(P p){return p.x+p.y;} i32 caller(ref P p){return sum(p);} i32 main(){P p=P{x=20,y=22};return caller(p);}", 42),
    case("ref-aggregate-byte-value-argument", "struct P{u8 x;} i32 value(P p){return cast(i32,p.x);} i32 caller(ref P p){return value(p);} i32 main(){P p=P{x=42};return caller(p);}", 42),
    case("ref-aggregate-large-value-argument", "struct P{usize x;usize y;} i32 sum(P p){return cast(i32,p.x+p.y);} i32 caller(ref P p){return sum(p);} i32 main(){P p=P{x=20,y=22};return caller(p);}", 42),
    case("optional-field-from-bool-keeps-neighbor", "struct O{optional bool n;i32 neighbor;} i32 main(){O o=O{n=none,neighbor=99};o.n=false;if o.n.present{if o.n.value{return 1;}return o.neighbor;}return 0;}", 99),
]


def observe(compiler, spec, folder, args):
    folder.mkdir()
    source = folder / "main.p"
    source.write_text(spec["source"] + "\n", encoding="utf-8")
    executable = folder / "probe.exe"
    build = child([compiler, "build", source, "--output=" + str(executable), "--no-cache"], folder, args.build_timeout)
    row = {"build": build, "source": artifact(source), "passed": False}
    if broken(build):
        row["failure"] = "build timeout/launch failure"
        return row
    if spec["mode"] == "reject":
        diagnostic = unraw(build, "stdout") + unraw(build, "stderr")
        row["passed"] = build["code"] != 0 and any(marker in diagnostic for marker in
            (b"ACCEPTANCE_ERROR", b"SEMANTIC_ERROR", b"ERROR ", b"OPENC-BACKEND-SYNTAX"))
        return row
    if build["code"] != 0 or not executable.exists():
        row["failure"] = "native compilation failed"
        return row
    row["executable"] = artifact(executable)
    execution = child([executable], folder, args.run_timeout)
    row["execution"] = execution
    if broken(execution):
        row["failure"] = "program timeout/launch failure"
        return row
    stdout = unraw(execution, "stdout"); stderr = unraw(execution, "stderr")
    if spec["mode"] == "checked-failure":
        row["passed"] = execution["code"] == 70 and stdout == b"" and stderr in {
            b"OpenC checked failure\n", b"OpenC checked failure\r\n"}
    else:
        row["passed"] = (execution["code"] & 0xFFFFFFFF) == (spec["result"] & 0xFFFFFFFF) and stdout == spec["stdout"].encode() and stderr == b""
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--build-timeout", type=float, default=20)
    parser.add_argument("--run-timeout", type=float, default=10)
    parser.add_argument("--output", type=Path, default=ROOT / "build-output/z28/native-semantics/probes")
    args = parser.parse_args()
    if min(args.build_timeout, args.run_timeout) <= 0:
        parser.error("timeouts must be positive")
    args.compiler = args.compiler.resolve()
    if args.baseline:
        args.baseline = args.baseline.resolve()
    folder = args.output.resolve() / (time.strftime("%Y%m%d-%H%M%S") + "-" + str(os.getpid()))
    folder.mkdir(parents=True)
    report = {"schema": "sh28-native-semantics-v1", "compiler": artifact(args.compiler),
              "baseline": artifact(args.baseline) if args.baseline else None,
              "harness": artifact(Path(__file__)), "cases": []}
    path = folder / "report.json"
    for spec in CASES:
        case_folder = folder / spec["id"]; case_folder.mkdir()
        row = {"id": spec["id"], "expected": spec,
               "candidate": observe(args.compiler, spec, case_folder / "candidate", args)}
        if args.baseline:
            row["baseline"] = observe(args.baseline, spec, case_folder / "baseline", args)
        report["cases"].append(row)
        path.write_text(json.dumps(report, indent=2), encoding="utf-8")
        print("PASS" if row["candidate"]["passed"] else "FAIL", spec["id"], flush=True)
    report["summary"] = dict(Counter("pass" if c["candidate"]["passed"] else "fail" for c in report["cases"]))
    report["compiler_unchanged"] = report["compiler"] == artifact(args.compiler)
    report["passed"] = report["compiler_unchanged"] and all(c["candidate"]["passed"] for c in report["cases"])
    path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report["summary"])); print("REPORT", path)
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
