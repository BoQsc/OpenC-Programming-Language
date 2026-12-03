"""Check scope captures, argument ABI, and cleanup effects in Native and the VM."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

from test_sh28_eval import CASES as EVAL_CASES
from verify_sh28_core_differential import artifact, broken, child, unraw


NOTE = 'void note(text s){io.print(s);}'
ZERO = 'i32 zero(){return 0;}'
CASES = []
for spec in EVAL_CASES:
    if spec.name.startswith("compound-checked-"):
        CASES.append((spec.name, spec.declarations + ' unsafe i32 main(){' + spec.body + 'return 0;}', spec.expected, True))
        plain = re.sub(r"value(<<|>>|[+*/%-])=([^;]+);", r"value=value\1(\2);", spec.body)
        # An ordinary binary expression rejects a literal invalid count early.
        # Keep this control at runtime, matching the compound execution probe.
        plain = plain.replace('value=value>>(32);', 'i32 shift=32;value=value>>shift;')
        CASES.append(("ordinary-" + spec.name.removeprefix("compound-"),
                      spec.declarations + ' unsafe i32 main(){' + plain + 'return 0;}', spec.expected, True))

CASES += [
    ("caller-cleanup-through-leaf", NOTE + ZERO + 'i32 fail(){i32 x=9;x/=zero();return x;}i32 main(){scope note("outer;");return fail();}', 'outer;', True),
    ("three-frames-lifo", NOTE + ZERO + 'i32 fail(){scope note("inner;");i32 x=9;x/=zero();return x;}i32 middle(){scope note("middle;");return fail();}i32 main(){scope note("outer;");return middle();}', 'inner;middle;outer;', True),
    ("recursion-unwind", 'void note(i32 x){io.print(x);}'+ZERO+'i32 fail(i32 depth){scope note(depth);if depth>0{return fail(depth-1);}i32 x=9;return x/zero();}i32 main(){return fail(3);}', '0123', True),
    ("inactive-registration", NOTE+ZERO+'i32 main(){scope note("active;");i32 x=9;x/=zero();scope note("later;");return x;}', 'active;', True),
    ("conditional-registration", NOTE+ZERO+'i32 main(){if zero()!=0{scope note("inactive;");}scope note("active;");i32 x=9;return x/zero();}', 'active;', True),
    ("same-frame-lifo", NOTE+ZERO+'i32 main(){scope note("first;");scope note("second;");i32 x=9;return x/zero();}', 'second;first;', True),
    ("normal-return-once", NOTE+'i32 main(){scope note("first;");scope note("second;");return 0;}', 'second;first;', False),
    ("zero-capture-return", 'void emit(){io.print("zero;");}i32 main(){scope emit();return 0;}', 'zero;', False),
    ("zero-capture-fault", ZERO+'void emit(){io.print("zero;");}i32 main(){scope emit();i32 n=9;return n/zero();}', 'zero;', True),
    ("normal-callee-not-repeated", NOTE+ZERO+'void done(){scope note("done;");}i32 main(){scope note("outer;");done();i32 x=9;return x/zero();}', 'done;outer;', True),
    ("optional-failure", NOTE+'i32 main(){scope note("optional;");optional i32 n=none;return n.value;}', 'optional;', True),
    ("bounds-failure", NOTE+'usize index(){return 3;}i32 main(){scope note("bounds;");i32[1] a={1};return a[index()];}', 'bounds;', True),
    ("cast-failure", NOTE+'i32 wide(){return 128;}i32 main(){scope note("cast;");return cast(i32,cast(i8,wide()));}', 'cast;', True),
    ("float-cast-failure", NOTE+'f64 number(){return 1.5;}i32 main(){scope note("float;");return cast(i32,number());}', 'float;', True),
    ("unary-failure", NOTE+'i32 number(){return -2147483647-1;}i32 main(){scope note("unary;");return -number();}', 'unary;', True),
    ("caller-storage-survives", ZERO+'unsafe void observe(ptr i32 p){io.print(*p);}unsafe i32 fail(){i32 x=9;ptr i32 p=&x;scope observe(p);x/=zero();return x;}unsafe i32 main(){i32 x=7;ptr i32 p=&x;scope observe(p);return fail();}', '97', True),
    ("borrow-return-before-cleanup", 'void change(ref i32 x){x=99;}i32 read(ref i32 x){scope change(x);return x;}i32 main(){i32 x=59;i32 n=read(x);io.print(n);io.print(":");io.print(x);return 0;}', '59:99', False),
    ("float-return-survives-cleanup", NOTE+'f64 read(){scope note("done;");return 3.25;}i32 main(){if read()==3.25{io.print("value;");}return 0;}', 'done;value;', False),
    ("mixed-register-stack-arguments", 'void show(i32 a,f64 b,i32 c,f32 d,f64 e){io.print(a);if b==2.5 && d==cast(f32,3.5) && e==4.5{io.print(c);}}i32 main(){f32 d=cast(f32,3.5);scope show(4,2.5,2,d,4.5);return 0;}', '42', False),
]

# Exercise the same argument ABI on normal return and the cold fault pad.
# In particular a local cleanup borrow must retain its lvalue address, while
# a by-value argument must keep its registration-time snapshot.
for name, declarations, setup, action, expected in [
    ('float64-argument', 'void show(f64 x){if x==3.25{io.print("float;");}else{io.print("BAD;");}}', '', 'show(3.25)', 'float;'),
    ('float32-argument', 'void show(f32 x){if x==cast(f32,3.25){io.print("float;");}else{io.print("BAD;");}}', 'f32 x=cast(f32,3.25);', 'show(x)', 'float;'),
    ('borrow-local-scalar', 'void show(ref const i32 x){i32 n=x;io.print(n);}', 'i32 x=42;', 'show(x)', '42'),
    ('borrow-local-aggregate', 'struct P{i32 x;i32 y;}void show(ref const P p){io.print(p.x);io.print(p.y);}', 'P p=P{x=4,y=2};', 'show(p)', '42'),
    ('borrow-field', 'struct P{i32 x;i32 y;}void show(ref const i32 x){i32 n=x;io.print(n);}', 'P p=P{x=4,y=2};', 'show(p.y)', '2'),
    ('borrow-alias', 'void show(ref const i32 x){i32 n=x;io.print(n);}', 'i32 x=42;ref i32 q=x;', 'show(q)', '42'),
    ('borrow-print-direct', 'void show(ref const i32 x){io.print(x);}', 'i32 x=42;', 'show(x)', '42'),
    ('borrow-print-narrow', 'void show(ref const i8 x){io.print(x);}', 'i8 x=-7;', 'show(x)', '-7'),
    ('borrow-print-bool', 'void show(ref const bool x){io.print(x);}', 'bool x=true;', 'show(x)', 'true'),
    ('borrow-print-text', 'void show(ref const text x){io.print(x);}', 'text x="text;";', 'show(x)', 'text;'),
]:
    for fault in (False, True):
        ending = 'i32 n=9;return n/zero();' if fault else 'return 0;'
        CASES.append((name + ('-fault' if fault else '-return'), declarations + ZERO +
                      'i32 main(){' + setup + 'scope ' + action + ';' + ending + '}', expected, fault))

for fault in (False, True):
    ending = 'i32 n=9;return n/zero();' if fault else 'return 0;'
    CASES.append(('small-borrow-to-value' + ('-fault' if fault else '-return'),
                  'struct P{i32 x;i32 y;}void show(P p){io.print(p.x);io.print(p.y);}' + ZERO +
                  'i32 read(ref P p){scope show(p);' + ending + '}' +
                  'i32 main(){P p=P{x=4,y=2};return read(p);}', '42', fault))

for name, declarations, setup, change in [
    ('scalar', 'void show(i32 x){io.print(x);}i32 read(ref i32 x)', 'i32 x=42;', 'x=99;'),
    ('small-aggregate', 'struct P{i32 x;i32 y;}void show(P x){io.print(x.x);io.print(x.y);}i32 read(ref P x)', 'P x=P{x=4,y=2};', 'x.x=9;'),
    ('large-aggregate', 'struct P{i64 x;i64 y;}void show(P x){io.print(x.x);io.print(x.y);}i32 read(ref P x)', 'P x=P{x=4,y=2};', 'x.x=9;'),
]:
    for fault in (False, True):
        ending = 'i32 n=9;return n/zero();' if fault else 'return 0;'
        CASES.append(('capture-borrowed-' + name + ('-fault' if fault else '-return'), ZERO + declarations +
                      '{scope show(x);' + change + ending + '}i32 main(){' + setup + 'return read(x);}', '42', fault))


def observe(compiler, spec, folder, module_coff=False):
    name, body, expected, fault = spec
    folder.mkdir(parents=True)
    program = 'import system.io;\n' + body + '\n'
    source = folder / 'main.p'
    source.write_text(program, encoding='utf-8')
    script = folder / 'script.p'
    script.write_text(program + '\nunsafe {i32 result=main();}\n', encoding='utf-8')
    executable = folder / 'program.exe'
    if module_coff:
        project = folder / 'openc.project.json'
        project.write_text(json.dumps({'modules': {'app': [str(source)]}}), encoding='utf-8')
        command = [compiler, 'artifact', '--project='+str(project), '--kind=module-coff-set',
                   '--output='+str(folder / 'objects'), '--linked-exe='+str(executable)]
    else:
        command = [compiler, 'build', source, '--output='+str(executable), '--no-cache']
    build = child(command, folder, 30)
    native = child([executable], folder, 10) if not broken(build) and build['code'] == 0 and executable.exists() else None
    vm = child([compiler, 'script', script], folder, 10)
    row = dict(case=name, source=artifact(source), expected=expected, checked_failure=fault, build=build, native=native, vm=vm, passed=False)
    if native is None or broken(native) or broken(vm):
        return row
    matched = unraw(native, 'stdout') == expected.encode() == unraw(vm, 'stdout')
    if fault:
        row['passed'] = matched and native['code'] == 70 and b'OpenC checked failure' in unraw(native, 'stderr') and vm['code'] == 1 and b'SH28-RUNTIME' in unraw(vm, 'stderr')
    else:
        row['passed'] = matched and native['code'] == vm['code'] == 0 and not unraw(native, 'stderr') and not unraw(vm, 'stderr')
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--compiler', type=Path, required=True)
    parser.add_argument('--baseline', type=Path)
    parser.add_argument('--select', default='')
    parser.add_argument('--module-coff', action='store_true')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    identity = artifact(compiler)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    rows = []
    for spec in CASES:
        if not re.search(args.select, spec[0]):
            continue
        row = observe(compiler, spec, output / spec[0], args.module_coff)
        if args.baseline:
            row['baseline'] = observe(args.baseline.resolve(strict=True), spec, output / 'baseline' / spec[0], args.module_coff)
        rows.append(row)
        print('PASS' if row['passed'] else 'FAIL', spec[0], flush=True)
    unchanged = identity == artifact(compiler)
    passed = bool(rows) and unchanged and all(r['passed'] for r in rows)
    report = dict(schema='openc.sh28.native_cleanup.v1', compiler=identity, compiler_unchanged=unchanged, selection=args.select,
                  native_mode='module-coff' if args.module_coff else 'direct', status='PASS' if passed else 'FAIL', cases=rows)
    (output / 'report.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    print(report['status'], output / 'report.json')
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())
