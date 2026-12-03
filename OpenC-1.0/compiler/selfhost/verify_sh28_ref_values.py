"""Native and VM countervalues for plain reference reads in value contexts.

Both roles use one hashed compiler. Rejection cases exercise mode, const,
resource, and overload ambiguity boundaries without changing Core fixtures.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import sys
import time
from verify_sh28_core_differential import ROOT, artifact, broken, child, unraw

CASES = [
    ("pointer-to-scalar-borrow-identity", "unsafe i32 modify(ref i32 x){ptr i32 p=&x;*p=17;return x;}unsafe i32 main(){i32 x=1;i32 n=modify(x);return x+n;}", 34, ""),
    ("pointer-to-aggregate-borrow-identity", "struct S{usize x;i32 y;}unsafe void modify(ref S x){ptr S p=&x;(*p).y=17;}unsafe i32 main(){S x=S{x=1,y=2};modify(x);return x.y;}", 17, ""),
    ("pointer-to-borrowed-field-identity", "struct S{usize x;i32 y;}unsafe void modify(ref S x){ptr i32 p=&x.y;*p=17;}unsafe i32 main(){S x=S{x=1,y=2};modify(x);return x.y;}", 17, ""),
    ("pointer-to-local-borrow-identity", "unsafe void modify(ref i32 x){ref i32 a=x;ptr i32 p=&a;*p=19;}unsafe i32 main(){i32 x=1;modify(x);return x;}", 19, ""),
    ("io-ref-i32", "void show(ref i32 x){io.print(x);}i32 main(){i32 x=-17;show(x);return 11;}", 11, "-17"),
    ("io-ref-const-i32", "void show(ref const i32 x){io.print(x);}i32 main(){i32 x=31;show(x);return 12;}", 12, "31"),
    ("value-i32-param", "i32 value(i32 x){return x;}i32 read(ref i32 x){return value(x);}i32 main(){i32 x=42;return read(x);}", 42, ""),
    ("value-refconst-param", "i32 value(i32 x){return x;}i32 read(ref const i32 x){return value(x);}i32 main(){i32 x=-9;return read(x);}", -9, ""),
    ("value-i32-return", "i32 read(ref i32 x){return x;}i32 main(){i32 x=43;return read(x);}", 43, ""),
    ("explicit-ref-to-local-copy", "i32 fetch(ref i32 x){i32 n=x;return n;}i32 main(){i32 x=42;return fetch(x);}", 42, ""),
    ("value-i8-param", "i8 value(i8 x){return x;}i32 read(ref i8 x){return cast(i32,value(x));}i32 main(){i8 x=-12;return read(x);}", -12, ""),
    ("widen-i8-return", "i64 read(ref const i8 x){return x;}i32 main(){i8 x=-13;return cast(i32,read(x));}", -13, ""),
    ("bool-value-param", "bool value(bool x){return x;}bool read(ref const bool x){return value(x);}i32 main(){bool x=false;if read(x){return 1;}return 44;}", 44, ""),
    ("f32-param-return", "f32 value(f32 x){return x;}f32 read(ref f32 x){return value(x);}i32 main(){f32 x=cast(f32,1.5);if read(x)==cast(f32,1.5){return 45;}return 1;}", 45, ""),
    ("f64-param-return", "f64 value(f64 x){return x;}f64 read(ref const f64 x){return value(x);}i32 main(){f64 x=-2.5;if read(x)==-2.5{return 46;}return 1;}", 46, ""),
    ("f32-widen-param", "f64 value(f64 x){return x;}f64 read(ref f32 x){return value(x);}i32 main(){f32 x=cast(f32,1.5);if read(x)==1.5{return 47;}return 1;}", 47, ""),
    ("f32-widen-return", "f64 read(ref const f32 x){return x;}i32 main(){f32 x=cast(f32,2.5);if read(x)==2.5{return 48;}return 1;}", 48, ""),
    ("small-struct-value-param", "struct P{i32 x;i32 y;}i32 value(P p){p.x=9;return p.y;}i32 read(ref P p){return value(p);}i32 main(){P p=P{x=3,y=49};i32 n=read(p);if p.x!=3{return 1;}return n;}", 49, ""),
    ("small-struct-value-return", "struct P{i32 x;i32 y;}P copy(ref const P p){return p;}i32 main(){P p=P{x=20,y=30};P q=copy(p);p.x=1;return q.x+q.y;}", 50, ""),
    ("ref-return-identity", "ref i32 alias(ref i32 x){return x;}i32 main(){i32 x=2;ref i32 r=alias(x);r=51;return x;}", 51, ""),
    ("mutable-ref-call-identity", "void set(ref i32 x){x=52;}void call(ref i32 x){set(x);}i32 main(){i32 x=2;call(x);return x;}", 52, ""),
    ("mutable-to-const-view", "i32 read(ref const i32 x){return x;}i32 call(ref i32 x){return read(x);}i32 main(){i32 x=53;return call(x);}", 53, ""),
    ("overload-value-exact", "i32 choose(i64 x){return 1;}i32 choose(i32 x){return 54;}i32 call(ref i32 x){return choose(x);}i32 main(){i32 x=3;return call(x);}", 54, ""),
    ("overload-value-exact-reversed", "i32 choose(i32 x){return 55;}i32 choose(i64 x){return 1;}i32 call(ref const i32 x){return choose(x);}i32 main(){i32 x=3;return call(x);}", 55, ""),
    ("const-scalar-overload-exact", "i32 choose(i64 x){return 1;}i32 choose(i32 x){return 56;}i32 main(){const i32 x=3;io.print(x);return choose(x);}", 56, "3"),
    ("const-index-overload-exact", "i32 choose(i64 x){return 1;}i32 choose(i32 x){return 57;}i32 main(){i32[2] a={4,5};const i32[] r=a;io.print(r[1]);return choose(r[0]);}", 57, "5"),
    ("ref-read-before-later-argument", "i32 change(ref i32 x){x=99;return 0;}i32 first(i32 x,i32 y){return x;}i32 read(ref i32 x){return first(x,change(x));}i32 main(){i32 x=58;return read(x);}", 58, ""),
    ("ref-return-read-before-cleanup", "void change(ref i32 x){x=99;}i32 read(ref i32 x){scope change(x);return x;}i32 main(){i32 x=59;i32 n=read(x);if x!=99{return 1;}return n;}", 59, ""),
    ("ref-call-result-value", "ref i32 alias(ref i32 x){return x;}i32 value(i32 x){return x;}i32 main(){i32 x=60;return value(alias(x));}", 60, ""),
    ("ref-unary-negate", "i32 read(ref i32 x){return -x;}i32 main(){i32 x=-61;return read(x);}", 61, ""),
    ("ref-unary-not", "bool read(ref bool x){return !x;}i32 main(){bool x=false;if read(x){return 62;}return 1;}", 62, ""),
    ("ref-condition", "i32 read(ref bool x){if x{return 63;}return 1;}i32 main(){bool x=true;return read(x);}", 63, ""),
    ("ref-checked-cast", "i32 read(ref i64 x){return cast(i32,x);}i32 main(){i64 x=64;return read(x);}", 64, ""),
    ("ref-assignment-copy", "void copy(ref i32 a,ref i32 b){b=a;}i32 main(){i32 a=66;i32 b=0;copy(a,b);a=1;return b;}", 66, ""),
    ("ref-argument-stack-float", "f64 value(i32 a,i32 b,i32 c,i32 d,f64 x){return x;}f64 read(ref f64 x){return value(1,2,3,4,x);}i32 main(){f64 x=3.25;if read(x)==3.25{return 67;}return 1;}", 67, ""),
    ("ref-binary-value", "i32 read(ref i32 x){return x+1;}i32 main(){i32 x=67;return read(x);}", 68, ""),
    ("ref-binary-compare", "bool read(ref i32 x){return x==69;}i32 main(){i32 x=69;if read(x){return x;}return 1;}", 69, ""),
    ("ref-binary-short-circuit", "bool read(ref bool x){return x && true;}i32 main(){bool x=false;if read(x){return 1;}return 70;}", 70, ""),
    ("ref-binary-float", "f64 read(ref f64 x){return 1.5+x;}i32 main(){f64 x=2.5;if read(x)==4.0{return 71;}return 1;}", 71, ""),
]
REJECTIONS = [
    ("const-ref-not-mutable", "void set(ref i32 x){x=7;}void bad(ref const i32 x){set(x);}i32 main(){return 0;}"),
    ("const-ref-return-not-mutable", "ref i32 bad(ref const i32 x){return x;}i32 main(){return 0;}"),
    ("ref-i64-not-narrowed", "void value(i32 x){}void bad(ref i64 x){value(x);}i32 main(){return 0;}"),
    ("ref-float-not-integer", "void value(i32 x){}void bad(ref f64 x){value(x);}i32 main(){return 0;}"),
    ("ambiguous-lossless-read", "void pick(i16 x){}void pick(i64 x){}void bad(ref i8 x){pick(x);}i32 main(){return 0;}"),
    ("ambiguous-no-conversion-distance", "void pick(i16 x,i32 y){}void pick(i64 x,i64 y){}void bad(ref i8 x,i32 y){pick(x,y);}i32 main(){return 0;}"),
    ("borrow-not-resource-transfer", "resource R{i32 n;}void take(own R r){}void bad(ref R r){take(r);}i32 main(){return 0;}"),
    ("borrow-not-own-pointer-transfer", "resource Bytes{own ptr byte p;}void take(own ptr byte p);void bad(ref Bytes b){take(b.p);}i32 main(){return 0;}"),
    ("value-not-out", "status fill(out i32 x){x=7;return status{code=0};}void bad(i32 x){status s=fill(x);}i32 main(){return 0;}"),
    ("borrow-not-local-resource-copy", "resource R{i32 n;}void bad(ref R r){R copy=r;destroy(copy);}i32 main(){return 0;}"),
    ("borrow-not-widened", "void set(ref i64 x){x=7;}void bad(ref i32 x){set(x);}i32 main(){return 0;}"),
    ("out-not-value", "void value(i32 x){}i32 main(){i32 x;value(out x);return 0;}"),
]

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--compiler",type=Path,required=True)
    p.add_argument("--output",type=Path,default=ROOT/"build-output/z28/ref-values/probes")
    p.add_argument("--timeout",type=float,default=20)
    a=p.parse_args();compiler=a.compiler.resolve()
    work=a.output.resolve()/(time.strftime("%Y%m%d-%H%M%S")+"-"+str(os.getpid()));work.mkdir(parents=True)
    report={"schema":"openc.sh28.ref_values.v1","compiler":artifact(compiler),"harness":artifact(Path(__file__)),"rows":[]}
    def save(): (work/"report.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
    for name,body,result,stdout in CASES:
        folder=work/name;folder.mkdir();source=folder/"main.p";source.write_text("import system.io;\n"+body,encoding="utf-8");exe=folder/"program.exe"
        build=child([compiler,"build",source,f"--output={exe}","--no-cache"],folder,a.timeout)
        execution=child([exe],folder,a.timeout) if build["code"]==0 and not broken(build) else None
        invocation='i32 __ref_result=main();io.print("\\nREF_RESULT=");io.print(__ref_result);'
        if "unsafe i32 main(" in body: invocation="unsafe{"+invocation+"}"
        script=folder/"script.p";script.write_text("import system.io;\n"+body+'\n'+invocation+'\n',encoding="utf-8")
        vm=child([compiler,"script",script],folder,a.timeout)
        native_ok=execution is not None and not broken(execution) and execution["code"]&0xffffffff==result&0xffffffff and unraw(execution,"stdout")==stdout.encode() and not unraw(execution,"stderr")
        vm_ok=not broken(vm) and vm["code"]==0 and unraw(vm,"stdout")==stdout.encode()+b"\nREF_RESULT="+str(result).encode() and not unraw(vm,"stderr")
        row={"case":name,"expected_result":result,"expected_stdout":stdout,"passed":native_ok and vm_ok,"native_passed":native_ok,"vm_passed":vm_ok,"build":build,"native":execution,"vm":vm};report["rows"].append(row);save();print("PASS" if row["passed"] else "FAIL",name,"native",native_ok,"vm",vm_ok,flush=True)
    for name,body in REJECTIONS:
        folder=work/name;folder.mkdir();source=folder/"main.p";source.write_text(body);project=folder/"openc.project.json";project.write_text(json.dumps({"name":name,"edition":"OpenC 1.0","profile":"standard","target":"windows-x86_64","modules":{"probe":[source.as_posix()]}}))
        check=child([compiler,"--native-check",project],folder,a.timeout)
        script=folder/"script.p";script.write_text(body+'\nmain();\n');vm=child([compiler,"script",script],folder,a.timeout)
        native_diagnostic=unraw(check,"stdout")+unraw(check,"stderr")
        passed=not broken(check) and check["code"]!=0 and any(x in native_diagnostic for x in (b"ERROR ",b"ACCEPTANCE_ERROR",b"SEMANTIC_ERROR")) and not broken(vm) and vm["code"]!=0 and (b"SH28-CHECK" in unraw(vm,"stderr") or b"SH28-MODULE-CHECK" in unraw(vm,"stderr"))
        report["rows"].append({"case":name,"passed":passed,"expected_reject":True,"check":check,"vm":vm});save();print("PASS" if passed else "FAIL",name,flush=True)
    report["passed"]=all(x["passed"] for x in report["rows"]) and report["compiler"]==artifact(compiler);save();print("REPORT",work/"report.json");return 0 if report["passed"] else 1

if __name__=="__main__":sys.exit(main())
