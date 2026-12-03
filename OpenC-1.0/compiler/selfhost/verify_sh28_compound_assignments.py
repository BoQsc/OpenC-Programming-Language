"""Bounded Native/VM regressions for shared typed-IR compound assignments."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

from verify_sh28_core_differential import artifact, broken, child, unraw


# Expected results are independent of either executor. Calls print markers to
# detect duplicated destinations and reads delayed until after RHS mutation.
CASES = [
    ("minimal-add", "i32 main(){i32 value=1;value+=2;return value;}", 3, ""),
    ("loop-progress", "i32 main(){i32 i=0;i32 sum=0;while i<5{sum+=i;i+=1;}return sum+i;}", 15, ""),
    ("subtract", "i32 main(){i32 x=17;x-=5;return x;}", 12, ""),
    ("multiply", "i32 main(){i32 x=7;x*=3;return x;}", 21, ""),
    ("divide", "i32 main(){i32 x=27;x/=4;return x;}", 6, ""),
    ("remainder", "i32 main(){i32 x=27;x%=4;return x;}", 3, ""),
    ("and", "i32 main(){u32 x=29;x&=14;return cast(i32,x);}", 12, ""),
    ("or", "i32 main(){u32 x=17;x|=6;return cast(i32,x);}", 23, ""),
    ("xor", "i32 main(){u32 x=29;x^=14;return cast(i32,x);}", 19, ""),
    ("shift-left", "i32 main(){u32 x=3;x<<=3;return cast(i32,x);}", 24, ""),
    ("shift-right", "i32 main(){u32 x=40;x>>=3;return cast(i32,x);}", 5, ""),
    ("signed-divide-remainder", "i32 main(){i32 x=-27;x/=4;i32 y=-27;y%=4;return x+y+20;}", 11, ""),
    ("narrow", "i32 main(){u8 x=200;x+=40;x-=10;x/=10;x*=2;x%=13;return cast(i32,x);}", 7, ""),
    ("wide", "i32 main(){i64 x=4294967296;x+=17;x*=2;x-=8589934592;return cast(i32,x);}", 34, ""),
    ("float64", "i32 main(){f64 x=1.5;x+=2.5;x*=3.0;x-=2.0;x/=4.0;if x==2.5{return 42;}return 1;}", 42, ""),
    ("float32", "i32 main(){f32 x=cast(f32,1.5);x+=cast(f32,2.5);x*=cast(f32,3.0);x/=cast(f32,2.0);if x==cast(f32,6.0){return 42;}return 1;}", 42, ""),
    ("parameter", "i32 step(i32 x){x+=2;return x;}i32 main(){return step(1);}", 3, ""),
    ("ref-destination", "void step(ref i32 x){x+=2;}i32 main(){i32 x=1;step(x);return x;}", 3, ""),
    ("ref-rhs", "i32 step(ref i32 y){i32 x=1;x+=y;return x;}i32 main(){i32 y=2;return step(y);}", 3, ""),
    ("ref-local", "i32 main(){i32 x=1;ref i32 a=x;a+=2;return x;}", 3, ""),
    ("field", "struct S{i32 x;i32 neighbor;}i32 main(){S s=S{x=1,neighbor=40};s.x+=2;return s.x+s.neighbor;}", 43, ""),
    ("nested-field", "struct S{i32 x;}struct T{S s;}i32 main(){T t=T{s=S{x=1}};t.s.x+=2;return t.s.x;}", 3, ""),
    ("index-once", 'import system.io;usize index(){io.print("index;");return 0;}i32 rhs(){io.print("rhs;");return 2;}i32 main(){i32[1] a={1};a[index()]+=rhs();return a[0];}', 3, "index;rhs;"),
    ("snapshot-before-rhs", 'import system.io;i32 rhs(ref i32 x){io.print("rhs;");x=40;return 2;}i32 main(){i32 x=1;x+=rhs(x);return x;}', 3, "rhs;"),
    ("index-snapshot-before-rhs", "i32 rhs(i32[] a){a[0]=40;return 2;}i32 main(){i32[1] a={1};a[0]+=rhs(a);return a[0];}", 3, ""),
    ("assignment-value", "i32 main(){i32 x=1;i32 y=(x+=2);return x+y;}", 6, ""),
    ("nested-assignment", "i32 main(){i32 x=1;i32 y=2;x+=(y*=3);return x+y;}", 13, ""),
    ("deref", "unsafe i32 main(){i32 x=1;ptr i32 p=&x;*p+=2;return x;}", 3, ""),
    ("pointer-call-once", 'import system.io;unsafe ptr i32 target(ptr i32 p){io.print("target;");return p;}i32 rhs(){io.print("rhs;");return 2;}unsafe i32 main(){i32 x=1;ptr i32 p=&x;*target(p)+=rhs();return x;}', 3, "target;rhs;"),
    ("plain-assignment", "i32 main(){i32 x=1;x=2;return x;}", 2, ""),
    ("plain-compact-update", "i32 main(){i32 x=1;x=x+2;return x;}", 3, ""),
    ("add-overflow", "i32 main(){i8 x=127;x+=1;return cast(i32,x);}", None, ""),
    ("subtract-overflow", "i32 main(){i8 x=-128;x-=1;return cast(i32,x);}", None, ""),
    ("multiply-overflow", "i32 main(){u8 x=100;x*=3;return cast(i32,x);}", None, ""),
    ("divide-zero", "i32 zero(){return 0;}i32 main(){i32 x=7;x/=zero();return x;}", None, ""),
    ("remainder-zero", "i32 zero(){return 0;}i32 main(){i32 x=7;x%=zero();return x;}", None, ""),
    ("divide-overflow", "i32 main(){i32 x=-2147483647-1;x/=-1;return x;}", None, ""),
    ("shift-range", "u32 count(){return 32;}i32 main(){u32 x=1;x<<=count();return cast(i32,x);}", None, ""),
    ("bounds-before-rhs", 'import system.io;usize index(){return 2;}i32 rhs(){io.print("rhs;");return 1;}i32 main(){i32[1] a={1};a[index()]+=rhs();return a[0];}', None, ""),
    ("pointer-reassigned", "unsafe i32 main(){i32 x=1;ptr i32 p=null;p=&x;*p+=2;return x;}", 3, ""),
    ("pointer-alias-snapshot", "unsafe i32 main(){i32 x=1;ptr i32 p=&x;ptr i32 q=p;p=null;*q+=2;return x;}", 3, ""),
    ("null-target-before-rhs", 'import system.io;i32 rhs(){io.print("rhs;");return 2;}unsafe i32 main(){ptr i32 p=null;*p+=rhs();return 0;}', "target-fault", ""),
    ("scalar-add-after-allocation", "import system.memory;unsafe i32 main(){ptr byte p=memory.alloc(1);scope memory.free(p);i32 x=1;x+=2;return x;}", 3, ""),
    ("allocation-byte-destination", "import system.memory;unsafe i32 main(){ptr byte p=memory.alloc(1);scope memory.free(p);*p=cast(byte,40);*p+=cast(byte,2);return cast(i32,*p);}", 42, ""),
    ("allocation-scalar-plain-add", "import system.memory;unsafe i32 main(){ptr byte p=memory.alloc(1);scope memory.free(p);i32 x=1;return x+2;}", 3, ""),
    ("pointer-self-update-provenance", "import system.memory;unsafe i32 main(){ptr byte base=memory.alloc(1);scope memory.free(base);ptr byte p=base;p=p+2;return 0;}", "target-fault", ""),
    ("typed-allocation-target", "import system.memory;unsafe i32 main(){ptr byte base=memory.alloc(4);scope memory.free(base);ptr i32 p=reinterpret(ptr i32,base);*p+=2;return 0;}", "target-fault", ""),
    ("widened-rhs", "i32 main(){u32 x=40;u8 y=2;x+=y;return cast(i32,x);}", 42, ""),
    ("ref-widened-rhs", "i32 step(ref u8 y){u32 x=40;x+=y;return cast(i32,x);}i32 main(){u8 y=2;return step(y);}", 42, ""),
]


def observe(compiler, spec, folder):
    name, program, expected, printed = spec
    folder.mkdir(parents=True)
    source = folder / "main.p"
    source.write_text(program + "\n", encoding="utf-8")
    executable = folder / "program.exe"
    build = child([compiler, "build", source, "--output=" + str(executable), "--no-cache"], folder, 30)
    row = {"case": name, "source": artifact(source), "expected": expected, "build": build, "passed": False}
    # Run both paths even when one rejects or faults; neither is an oracle.
    script = folder / "script.p"
    trailer = 'i32 value=main();io.print("RESULT=");io.print(value);'
    if re.search(r"\bunsafe\s+i32\s+main\s*\(", program):
        trailer = "unsafe {" + trailer + "}"
    script.write_text('import system.io;\n' + program + '\n' + trailer + '\n', encoding="utf-8")
    vm = child([compiler, "script", script], folder, 10)
    row["vm"] = vm
    native = child([executable], folder, 10) if not broken(build) and build["code"] == 0 and executable.exists() else None
    row["native"] = native
    if native is None or broken(native) or broken(vm):
        return row
    if expected == "target-fault":
        row["passed"] = (native["code"] in {70, 71} and unraw(native, "stdout") == printed.encode()
            and b"OpenC target fault" in unraw(native, "stderr") and vm["code"] == 1
            and unraw(vm, "stdout") == printed.encode() and b"SH28-RUNTIME" in unraw(vm, "stderr"))
    elif expected is None:
        row["passed"] = (native["code"] == 70 and unraw(native, "stdout") == printed.encode()
            and b"OpenC checked failure" in unraw(native, "stderr") and vm["code"] == 1
            and unraw(vm, "stdout") == printed.encode() and b"SH28-RUNTIME" in unraw(vm, "stderr"))
    else:
        row["passed"] = ((native["code"] & 0xFFFFFFFF) == (expected & 0xFFFFFFFF)
            and unraw(native, "stdout") == printed.encode() and not unraw(native, "stderr")
            and vm["code"] == 0 and unraw(vm, "stdout") == (printed + "RESULT=" + str(expected)).encode()
            and not unraw(vm, "stderr"))
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--select", default="")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    identity = artifact(compiler)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    rows = []
    for spec in CASES:
        if not re.search(args.select, spec[0]):
            continue
        row = observe(compiler, spec, output / spec[0])
        if args.baseline:
            row["baseline"] = observe(args.baseline.resolve(strict=True), spec, output / "baseline" / spec[0])
        rows.append(row)
        print("PASS" if row["passed"] else "FAIL", spec[0], flush=True)
    unchanged = artifact(compiler) == identity
    passed = bool(rows) and unchanged and all(row["passed"] for row in rows)
    report = {"schema": "openc.sh28.compound_assignments.v1", "status": "PASS" if passed else "FAIL",
              "compiler": identity, "compiler_unchanged": unchanged, "selection": args.select, "cases": rows}
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(report["status"], output / "report.json")
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
