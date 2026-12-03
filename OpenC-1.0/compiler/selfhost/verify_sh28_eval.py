"""SH-28 evaluator verification; all generated inputs stay under ignored z28/eval.

This is deliberately a differential runner, not an evaluator implementation.
The canonical selfhost project and CLI are never modified.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
from datetime import datetime

ROOT = Path(__file__).resolve().parents[2]
SELFHOST = ROOT / 'compiler/selfhost'
WORK = ROOT / 'build-output/z28/eval'


def run(argv, *, input=None, timeout=300):
    p = subprocess.run([str(x) for x in argv], input=input, text=True,
                       encoding='utf-8', errors='replace', capture_output=True,
                       timeout=timeout, cwd=ROOT)
    return p


def prepare():
    WORK.mkdir(parents=True, exist_ok=True)
    project = json.loads((SELFHOST / 'openc.project.json').read_text())
    sources = project['modules']['openc.selfhost.main']
    replacement = WORK / 'main_driver.p'
    driver = subprocess.run(['git', 'show', 'HEAD:OpenC-1.0/compiler/selfhost/source/main_driver.p'], capture_output=True, text=True, check=True).stdout
    replacement.write_text(driver.replace('unsafe i32 main() {', 'unsafe i32 sh28_oracle_main() {'))
    resolved = [(SELFHOST / s).resolve().as_posix() if s != 'source/main_driver.p'
                else replacement.as_posix() for s in sources if not Path(s).name.startswith('sh28_')]
    # Freeze all established compiler inputs at HEAD. Parallel streams are
    # allowed to change the canonical files while this isolated suite runs.
    baseline_root = WORK / 'baseline'
    baseline_root.mkdir(exist_ok=True)
    head = subprocess.run(['git', 'rev-parse', 'HEAD'], capture_output=True, text=True, check=True).stdout.strip()
    marker = baseline_root / 'HEAD.txt'
    reusable = marker.exists() and marker.read_text() == head
    for ordinal, item in enumerate(resolved):
        if Path(item).name == 'main_driver.p':
            continue
        relative = Path(item).relative_to(SELFHOST).as_posix()
        snapshot = baseline_root / Path(item).name
        if not reusable or not snapshot.exists():
            baseline = subprocess.run(['git', 'show', 'HEAD:OpenC-1.0/compiler/selfhost/' + relative],
                                      capture_output=True, text=True, check=True).stdout
            snapshot.write_text(baseline)
        resolved[ordinal] = snapshot.as_posix()
    marker.write_text(head)
    resolved += [p.resolve().as_posix() for p in sorted((SELFHOST / 'source').glob('sh28_eval*.p'))]
    resolved += [p.resolve().as_posix() for pattern in ('sh28_session*.p', 'sh28_script*.p')
                 for p in sorted((SELFHOST / 'source').glob(pattern))]
    resolved += [(SELFHOST / 'source/sh28_platform.p').as_posix(), (SELFHOST / 'source/sh28_platform_backend.p').as_posix()]
    resolved += [p.resolve().as_posix() for p in sorted((SELFHOST / 'source').glob('sh28_content*.p'))]
    manifest_source = SELFHOST / 'source/project_manifest.p'
    resolved = [manifest_source.as_posix() if Path(item).name == 'project_manifest.p' else item for item in resolved]
    # Shared frontend integration dependencies are snapshotted explicitly;
    # these implement normative ownership/forwarding rather than VM exceptions.
    integration = ('flow_precheck_part3.p', 'flow_ownership_analyze.p')
    resolved = [(SELFHOST / 'source' / Path(item).name).as_posix() if Path(item).name in integration else item for item in resolved]
    resolved.append((SELFHOST / 'source/sh28_out_forward.p').as_posix())
    resolved.append((SELFHOST / 'source/sh28_worker.p').as_posix())
    harness = WORK / 'entry.p'
    # New shared const-representation helper is an explicit integration
    # dependency; preserve its current source while other baseline files stay
    # frozen to avoid unrelated parallel source edits.
    part2 = SELFHOST / 'source/backend_native_scalar_part2.p'
    current_part2 = WORK / 'owned-native-scalar-part2.p'
    current_part2.write_bytes(part2.read_bytes())
    resolved = [current_part2.as_posix() if Path(item).name == 'backend_native_scalar_part2.p' else item for item in resolved]
    harness.write_text('''import system.memory;
import system.io;
import system.process;
import system.text;
unsafe usize sh28_gui_window_proc(usize a, usize b, usize c, usize d) { return 0; }
unsafe i32 main() {
    if process.argument(0) == "--sh28-session-worker" { return sh28_session_worker_command(); }
    if process.argument(0) == "repl" { return sh28_repl_command(); }
    if process.argument(0) == "eval" { return sh28_eval_command(); }
    if process.argument(0) == "script" { return sh28_script_command(); }
    if process.argument(0) == "persist" {
        Sh28Session session = sh28_session_create();
        if !sh28_eval_text(session, "i32 counter = 1; io.println(\\"once\\");") { io.error(sh28_session_diagnostic(session)); return 20; }
        io.print(sh28_session_output(session));
        if !sh28_eval_text(session, "counter = counter + 1; counter") { io.error(sh28_session_diagnostic(session)); return 21; }
        io.print(sh28_session_output(session)); io.println(sh28_session_result(session));
        if sh28_session_compile(session, "i32 broken = true;", false) { return 22; }
        if !sh28_eval_text(session, "counter") { io.error(sh28_session_diagnostic(session)); return 23; }
        io.println(sh28_session_result(session)); sh28_session_destroy(session); return 0;
    }
    if process.argument(0) == "hosted-status" {
        Sh28Session session = sh28_session_create();
        ptr byte args = memory.alloc(4 * record_stride()); ptr byte result = memory.alloc(record_stride());
        ptr byte outputs = memory.alloc(2 * record_stride());
        if args == null || result == null || outputs == null { memory.free(args); memory.free(result); memory.free(outputs); sh28_session_destroy(session); return 40; }
        usize index=0;
        while index < 4 { sh28_zero(args+index*record_stride(),15); index=index+1; }
        sh28_zero(result,semantic_type_status()); sh28_zero(outputs,15); sh28_zero(outputs+record_stride(),15);
        write_record_field(outputs,0,0,123); write_record_field(outputs,1,0,456);
        sh28_set_text(session,args,"__sh28_missing_4b2e__/absent.bin");
        write_record_field(args,1,3,resolution_pointer_encode(outputs));
        write_record_field(args,2,3,resolution_pointer_encode(outputs+record_stride()));
        bool ok=sh28_hosted_external(session,session.context,"oc_file_read_bytes_raw",args,3,result);
        if ok { ok=sh28_word(result)==sh28_bits(cast(i64,-9)) && sh28_word(outputs)==123 && sh28_word(outputs+record_stride())==456; }
        if ok {
            sh28_set_text(session,args,"a"); sh28_zero(args+record_stride(),15); write_record_field(args,1,0,1);
            write_record_field(args,2,3,resolution_pointer_encode(outputs)); sh28_zero(result,semantic_type_status());
            ok=sh28_hosted_external(session,session.context,"oc_text_byte_at",args,3,result);
            if ok { ok=sh28_word(result)==sh28_bits(cast(i64,-4)) && sh28_word(outputs)==123; }
        }
        if ok {
            sh28_set_text(session,args,"unused.bin"); sh28_zero(args+record_stride(),15); sh28_zero(args+2*record_stride(),15);
            write_record_field(args,2,0,1); sh28_zero(result,semantic_type_status());
            ok=sh28_hosted_external(session,session.context,"oc_file_write_bytes",args,3,result);
            if ok { ok=sh28_word(result)==sh28_bits(cast(i64,-10)); }
        }
        memory.free(args); memory.free(result); memory.free(outputs); sh28_session_destroy(session);
        if !ok { return 41; } return 0;
    }
    if process.argument(0) == "aligned" {
        Sh28Session session = sh28_session_create();
        ptr byte args = memory.alloc(3 * record_stride()); ptr byte result = memory.alloc(record_stride());
        if args == null || result == null { memory.free(args); memory.free(result); sh28_session_destroy(session); return 30; }
        sh28_zero(args, 15); sh28_zero(args + record_stride(), 15); sh28_zero(result, 15);
        write_record_field(args, 0, 0, 17); write_record_field(args, 1, 0, 4096);
        bool ok = sh28_hosted_external(session, session.context, "oc_memory_allocate", args, 2, result);
        usize address = sh28_word(result);
        if ok { ok = address != 0 && (address & 4095) == 0; }
        if ok { ok = sh28_release_allocation(session, address); }
        if ok { ok = !sh28_release_allocation(session, address); }
        memory.free(args); memory.free(result); sh28_session_destroy(session);
        if !ok { return 31; } return 0;
    }
    if process.argument(0) == "owner" {
        Sh28Session owned = sh28_session_create();
        ptr byte owner = reinterpret(ptr byte, &owned);
        scope sh28_session_destroy_owner(owner);
        if !sh28_eval_text(owned, "1 + 2") { return 7; }
        return 0;
    }
    return 2;
}
''')
    resolved.append(harness.as_posix())
    integration_root = WORK / 'integration'
    integration_root.mkdir(exist_ok=True)
    for ordinal,item in enumerate(resolved):
        if Path(item).name in ('project_manifest.p','flow_precheck_part3.p','flow_ownership_analyze.p'):
            snapshot = integration_root / Path(item).name
            snapshot.write_bytes(Path(item).read_bytes()); resolved[ordinal] = snapshot.as_posix()
    owned_root = WORK / 'owned'
    owned_root.mkdir(exist_ok=True)
    for ordinal, item in enumerate(resolved):
        if Path(item).name.startswith('sh28_'):
            snapshot = owned_root / Path(item).name
            snapshot.write_bytes(Path(item).read_bytes())
            resolved[ordinal] = snapshot.as_posix()
    project['modules'] = {'openc.selfhost.main': resolved}
    project['standard_library_directory'] = (ROOT / 'standard_library').as_posix()
    project['runtime_directory'] = (ROOT / 'runtime').as_posix()
    project['output_directory'] = WORK.as_posix()
    project_path = WORK / 'openc.project.json'
    project_path.write_text(json.dumps(project, indent=2))
    return project_path


def differential(compiler, exe):
    from test_sh28_eval import CASES
    rows = []
    oracle_root = WORK / 'oracle'
    oracle_root.mkdir(exist_ok=True)
    for case in CASES:
        folder = oracle_root / case.name
        folder.mkdir(exist_ok=True)
        source = folder / 'main.p'
        source.write_text('import system.io; import system.text; import system.path; import system.memory; import system.file; import system.process;\n' + case.declarations +
                          '\nunsafe i32 main() {\n' + case.body + '\nio.print(' + case.expression +
                          '); io.println(""); return 0; }\n', encoding='utf-8')
        project = folder / 'openc.project.json'
        project.write_text(json.dumps({'name': case.name, 'edition': 'OpenC 1.0', 'profile': 'standard',
                          'target': 'windows-x86_64', 'modules': {'test.main': [str(source)], **{'system.' + name: [str(ROOT / 'standard_library' / ('system.' + name) / 'source' / (name + '.p'))] for name in ('io','text','memory','path','file','process')}}}))
        native_exe = folder / 'native.exe'
        build = run([compiler, 'build', '--project=' + str(project), '--output=' + str(native_exe), '--no-cache'])
        cell = case.declarations + '\n' + case.body + '\n' + case.expression
        if case.name in {'raw-pointer-arithmetic', 'pointer-equality', 'raw-memory', 'address-local', 'pointer-store', 'float64-bits', 'float32-bits', 'integer-to-float-bits', 'unchecked-narrowing'}:
            cell = case.declarations + '\nunsafe {\n' + case.body + '\nio.print(' + case.expression + '); io.println("");\n}'
        evaluated = run([exe, 'eval', cell])
        native = run([native_exe]) if build.returncode == 0 else None
        matched = native is not None and native.stdout == evaluated.stdout and (case.expected is None or native.stdout == case.expected)
        if case.checked_failure:
            matched = matched and native.returncode != 0 and evaluated.returncode == 1 and 'OpenC checked failure' in native.stderr and 'SH28-RUNTIME' in evaluated.stderr
        else:
            matched = matched and native.returncode == evaluated.returncode == 0
        row = dict(case=case.name, expression=cell, native_build_code=build.returncode,
                   native_build_stdout=build.stdout, native_build_stderr=build.stderr,
                   eval_code=evaluated.returncode, eval_stdout=evaluated.stdout, eval_stderr=evaluated.stderr,
                   native_code=native.returncode if native else None,
                   native_stdout=native.stdout if native else None,
                   native_stderr=native.stderr if native else None,
                   expected=case.expected,
                   checked_failure=case.checked_failure, passed=bool(matched))
        rows.append(row)
    return rows

def lifecycle(exe):
    rows = []
    def repl(name, source, expected, error_contains=''):
        p = run([exe, 'repl'], input=source)
        rows.append(dict(case=name, stdout=p.stdout, stderr=p.stderr, code=p.returncode,
                         passed=p.returncode == 0 and p.stdout == expected and error_contains in p.stderr))
    repl('cleanup-after-failed-cell',
         'void bye(){io.println("bye");} scope bye(); io.println("now");\ni32 bad = true;\n:reset\n:quit\n',
         'now\nbye\n', 'SH28-CHECK')
    repl('type-never-executes', 'i32 x=2;\n:type x = x + 1\nx\n:vars\n:quit\n',
         'i32\n2\nx : i32 = 2\n')
    repl('runtime-fault-requires-reset', 'i32 x=2;\nx / 0\nx\n:reset\n3\n:quit\n',
         '3\n', 'SH28-SESSION')
    repl('cross-cell-ref', 'i32 x=2;\nref i32 r=x;\nr=9;\nx\n:quit\n', '9\n')
    repl('duplicate-does-not-commit', 'i32 x=2;\ni32 x=3;\nx\n:quit\n', '2\n', 'SH28-CHECK')
    repl('multiline-cell', 'i32 twice(i32 x) {\nreturn x * 2;\n}\ntwice(21)\n:quit\n', '42\n')
    p = run([exe, 'repl'], input='i32 twice(i32 x) {\n')
    rows.append(dict(case='incomplete-eof', stdout=p.stdout, stderr=p.stderr, code=p.returncode,
                     passed=p.returncode == 1 and 'SH28-INCOMPLETE' in p.stderr))
    long_expression = '1' + ' + 0' * 300
    repl('long-line-over-1024', long_expression + '\n:quit\n', '1\n')
    p = run([exe, 'repl'], input='1' + ' ' * 65536 + '\n2\n:quit\n')
    rows.append(dict(case='line-over-64KiB-stops', code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                     passed=p.returncode == 1 and p.stdout == '' and 'SH28-LIMIT' in p.stderr))
    repl('declaration-insertion-keeps-struct', 'struct A {i32 x;}\nA a=A{x=7};\nstruct B {i64 y;}\nvoid bump(ref A q){q.x=11;}\na.x\nbump(a);\na.x\n:quit\n', '7\n11\n')
    repl('hypothetical-type-keeps-struct', 'struct A {i32 x;}\nA a=A{x=7};\n:type a.x\nstruct B {i64 y;}\na.x\n:quit\n', 'i32\n7\n')
    repl('unknown-name-after-failure', 'i32 bad=true;\nbad\n:quit\n', '', 'SH28-CHECK')
    repl('slice-ref-alias-after-insertion', 'i32[3] a={1,2,3};\ni32[] s=a;\nref i32 r=s[1];\nstruct Insert {i64 x;}\nr=9;\na[1]\ns[1]\n:quit\n', '9\n9\n')
    repl('scope-ref-mutation-rejected', 'void show(ref i32 x){i32 n=x;io.print(n); }\ni32 x=2;\nscope show(x);\nx=7;\n:reset\n:quit\n', '2', 'OPENC-CLEANUP-REF-001')
    repl('cleanup-stderr-survives-reset', 'void bye(){io.error("bye");}\nscope bye();\n:reset\n:quit\n', '', 'bye')
    repl('void-expression-has-no-result', 'io.print(42)\nvoid f(){io.print(9);}\nf()\nvoid g(i32 n){io.print(n);}\ng(7)\n:type g(8)\n:quit\n', '4297void\n')
    repl('cleanup-preserves-expression-result', 'void done(){io.print("done");}\nscope done(); 1+2\n:quit\n', '3\ndone')
    repl('stderr-captured', 'io.error("problem"); io.print("normal");\n:quit\n', 'normal', 'problem')
    public_cases = [
        ('public-memory-bytes', 'memory.Bytes bytes;status s=memory.allocate(4,out bytes);if s.ok {scope memory.bytes_destroy(bytes);memory.clear(bytes);io.print(bytes.length);}', '4'),
        ('public-text-owned-roundtrip', 'memory.Bytes bytes;status e=text.encode_utf8("hé😀",out bytes);if e.ok {scope memory.bytes_destroy(bytes);text value;status d=text.decode_utf8(bytes,out value);if d.ok {io.print(value);io.print(text.length(value));}}', 'hé😀3'),
        ('public-path-owned-bytes', 'memory.Bytes bytes;status s=path.join("alpha","beta",out bytes);if s.ok {scope memory.bytes_destroy(bytes);text t;status d=text.decode_utf8(bytes,out t);if d.ok {io.print(t);}}', 'alpha/beta'),
        ('public-process-locations', 'io.print(process.argument_count());io.print(text.byte_length(process.current_directory())>0);io.print(text.byte_length(process.executable_path())>0);', '0truetrue'),
    ]
    for name,source,expected in public_cases:
        p=run([exe,'eval',source])
        rows.append(dict(case=name,code=p.returncode,stdout=p.stdout,stderr=p.stderr,
                         oracle='actual embedded six-module Core wrappers with specified expected output',
                         passed=p.returncode==0 and p.stdout==expected and p.stderr==''))
    scripts = WORK / 'scripts'
    scripts.mkdir(exist_ok=True)
    script = scripts / 'arguments.p'
    script.write_text('io.println(process.argument(0)); io.print(process.argument_count());')
    p = run([exe, 'script', script, '--', 'alpha', 'beta'])
    rows.append(dict(case='script-arguments', stdout=p.stdout, stderr=p.stderr, code=p.returncode,
                     passed=p.returncode == 0 and p.stdout == 'alpha\n2'))
    export = scripts / 'exported.p'
    if export.exists(): export.unlink()
    repl('export-source', 'void emit(i32 n) { io.print(n); } io.println("start"); i32 x=5;\nx=x+1; emit(x);\n:export ' + str(export) + '\n:vars\n:quit\n',
         'start\n6x : i32 = 6\n')
    p = run([exe, 'script', export])
    rows.append(dict(case='export-fresh-execution', stdout=p.stdout, stderr=p.stderr, code=p.returncode,
                     passed=p.returncode == 0 and p.stdout == 'start\n6'))
    # Exercise the production eval owner path, including a retained cleanup.
    owner = run([exe, 'eval', 'void done(){io.print("done");} scope done(); 1+2'])
    rows.append(dict(case='stable-owner-cleanup', code=owner.returncode, stdout=owner.stdout, stderr=owner.stderr,
                     passed=owner.returncode == 0 and owner.stdout == 'done3\n' and owner.stderr == ''))
    first = scripts / 'load-first.p'; other = scripts / 'load-other.p'
    first.write_text('i32 loaded=17; loaded')
    other.write_text('i32 other=23; other')
    repl('load-fresh-and-frozen-context', ':load ' + str(first) + '\nloaded\n:load ' + str(other) + '\nloaded\n:reset\n:load ' + str(other) + '\n:quit\n',
         '17\n17\n17\n23\n', 'SH28-LOAD-CONTEXT')
    p = run([exe, 'eval', 'external(c,"oc_file_read_bytes_raw") status read_raw(text path,ref usize data,ref usize size); external(c,"oc_text_byte_at") status at(text t,usize i,ref byte b); external(c,"oc_file_write_bytes") status write_raw(text path,ptr const byte data,usize size); unsafe {usize data=123; usize size=456; status a=read_raw("__sh28_missing_4b2e__/absent.bin",data,size); byte b=123; status c=at("a",1,b); status d=write_raw("unused.bin",null,1); io.print(a.code==-9 && data==123 && size==456 && c.code==-4 && b==cast(byte,123) && d.code==-10); }'])
    rows.append(dict(case='hosted-stable-status-out-unchanged', code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                     passed=p.returncode == 0 and p.stdout == 'true' and p.stderr == ''))
    p = run([exe, 'eval', 'external(c,"oc_memory_allocate") own ptr byte alloc(usize n,usize a); external(c,"oc_memory_release") void release(own ptr byte p); unsafe {ptr byte p=alloc(17,4096); scope release(p); io.print(p!=null && (memory.load_usize(reinterpret(ptr byte,&p))&4095)==0); }'])
    rows.append(dict(case='hosted-aligned-allocation-base-free-once', code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                     passed=p.returncode == 0 and p.stdout == 'true' and p.stderr == ''))
    p = run([exe, 'eval', 'external(c,"oc_memory_allocate") own ptr byte alloc(usize n,usize a); unsafe {ptr byte p=alloc(17,3);}'])
    rows.append(dict(case='hosted-invalid-alignment', code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                     passed=p.returncode == 1 and p.stdout == '' and 'OPENC-MEM-ALIGNMENT-001' in p.stderr))
    ffi = run([exe, 'eval', 'external(c, "GetCurrentProcessId") u32 pid(); pid() != 0'])
    rows.append(dict(case='system-dll-ffi', stdout=ffi.stdout, stderr=ffi.stderr, code=ffi.returncode,
                     passed=ffi.returncode == 0 and ffi.stdout == 'true\n'))
    # A literal OOB index is rejected by shared static checks. Use a dynamic
    # index for the runtime gate, and retain a separate static rejection gate.
    p = run([exe, 'eval', 'i32[2] a={1,2}; a[3]'])
    rows.append(dict(case='static-bounds-rejected', code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                     passed=p.returncode == 1 and p.stdout == '' and 'SH28-CHECK' in p.stderr))
    for expression in ['i8 x=127; x+1', '1 / 0', 'cast(i8, 128)', 'i32[2] a={1,2}; i32 i=3; a[i]']:
        p = run([exe, 'eval', expression])
        rows.append(dict(case='checked-fault', expression=expression, stdout=p.stdout, stderr=p.stderr, code=p.returncode,
                         passed=p.returncode != 0 and 'SH28-RUNTIME' in p.stderr))
    source = 'i32 marker=1;\nmarker/0'
    p = run([exe, 'eval', source])
    position = source.rindex('marker')
    rows.append(dict(case='runtime-original-cell-position', code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                     passed=p.returncode == 1 and p.stdout == '' and 'SH28-RUNTIME' in p.stderr
                     and f'source=0 cell=true byte={position} length=8 line=2 column=1' in p.stderr))
    for name,source in [
        ('null-pointer-target-fault','unsafe i32 f(){ptr i32 p=null;return *p;} unsafe {io.print(f());}'),
        ('typed-pointer-lifetime-target-fault','unsafe i32 f(){ptr byte p=memory.alloc(4);scope memory.free(p);ptr i32 q=reinterpret(ptr i32,p);return *q;} unsafe {io.print(f());}'),
        ('cross-allocation-pointer-target-fault','unsafe isize f(){ptr byte a=memory.alloc(1);ptr byte b=memory.alloc(1);scope memory.free(a);scope memory.free(b);return a-b;} unsafe {io.print(f());}'),
        ('pointer-self-update-outside-bounds-target-fault','unsafe {ptr byte base=memory.alloc(1);scope memory.free(base);ptr byte p=base;p=p+2;io.print(cast(u8,*p));}'),
    ]:
        p = run([exe,'eval',source])
        rows.append(dict(case=name, code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                         passed=p.returncode == 1 and p.stdout == '' and 'SH28-RUNTIME' in p.stderr))
    # Real project records, exports, source-local contexts and persistent
    # imported cleanup. Explicit empty system modules isolate this Core graph
    # gate from the separate actual embedded Hosted module gate.
    project_folder = WORK / 'module-execution'
    project_folder.mkdir(exist_ok=True)
    project_script = project_folder / 'script.p'
    project_script.write_text('import calc; calc.Pair p=calc.make(7); calc.bump(p); scope calc.show(p); io.println("once");')
    (project_folder / 'calc.p').write_text('import constants; import system.io; export struct Pair{i32 x;i32 y;} export i32 add(i32 a,i32 b){return a+b+constants.zero();} export Pair make(i32 x){return Pair{x=x,y=x+1};} export void bump(ref Pair p){p.y=p.y+1;} export void show(Pair p){io.print(p.y);}')
    (project_folder / 'constants.p').write_text('export i32 zero(){return 0;}')
    project_modules = {'app':['script.p'],'calc':['calc.p'],'constants':['constants.p']}
    for module in ('io','text','memory','path','file','process'):
        project_modules['system.' + module] = []
    (project_folder / 'openc.project.json').write_text(json.dumps({'name':'real-module-execution','modules':project_modules}))
    repl('imported-values-and-cleanup-persist', ':load ' + str(project_script) + '\nstruct Shift{i64 x;}\ni32 added=10;\np.y\n:reset\n:quit\n', 'once\n9\n9')
    project_script.write_text('import calc; io.print(calc.add(40,2));')
    p = run([exe,'script',project_script])
    rows.append(dict(case='transitive-module-execution', code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                     passed=p.returncode == 0 and p.stdout == '42' and p.stderr == ''))
    # A source function with a friendly bridge-like identifier must execute
    # its Core body.
    project_script.write_text('i32 win_foundation_encode_runtime(){return 37;} io.print(win_foundation_encode_runtime());')
    p = run([exe,'script',project_script])
    rows.append(dict(case='bridge-like-name-core-body', code=p.returncode, stdout=p.stdout, stderr=p.stderr,
                     passed=p.returncode == 0 and p.stdout == '37' and p.stderr == ''))
    # Copy-only evaluator check: no standard-library tree or config beside it.
    import shutil
    foreign = WORK / 'foreign'
    foreign.mkdir(exist_ok=True)
    copied = foreign / 'openc.exe'
    shutil.copyfile(exe, copied)
    p = subprocess.run([str(copied), 'eval', '1 + 2'], cwd=foreign, capture_output=True, text=True, timeout=30)
    rows.append(dict(case='copy-only-foreign-directory', stdout=p.stdout, stderr=p.stderr, code=p.returncode,
                     passed=p.returncode == 0 and p.stdout == '3\n'))
    return rows

def main():
    global WORK
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--compiler', type=Path, help='Shipping candidate: execute this exact compiler for every compiler/evaluator check; never build a prototype')
    mode.add_argument('--seed-compiler', type=Path, help='Intermediate component proof only: build an isolated evaluator with this seed')
    parser.add_argument('--evaluator', type=Path, help='Intermediate component proof only: existing evaluator, requires --seed-compiler')
    parser.add_argument('--work', type=Path, help='Fresh evidence directory under build-output/z28')
    parser.add_argument('--skip-build', action='store_true')
    parser.add_argument('--build-only', action='store_true')
    args = parser.parse_args()
    candidate_mode = args.compiler is not None
    if candidate_mode and (args.evaluator or args.skip_build or args.build_only):
        parser.error('--compiler cannot be combined with prototype build/reuse options')
    WORK = (args.work or ROOT / 'build-output/z28' / ('eval-candidate-' + datetime.now().strftime('%Y%m%d-%H%M%S-%f'))).resolve()
    if not WORK.is_relative_to((ROOT / 'build-output/z28').resolve()):
        parser.error('--work must stay under ignored build-output/z28')
    if WORK.exists():
        parser.error('--work must be a fresh directory')
    WORK.mkdir(parents=True)
    compiler = (args.compiler or args.seed_compiler).resolve(strict=True)
    compiler_hash = hashlib.sha256(compiler.read_bytes()).hexdigest()
    frozen_sources = []
    if candidate_mode:
        exe = compiler
    elif args.evaluator:
        exe = args.evaluator.resolve(strict=True)
    else:
        project = prepare()
        digest = hashlib.sha256(); digest.update(compiler.read_bytes())
        frozen_project = json.loads(project.read_text())
        frozen_sources = [Path(item) for group in frozen_project['modules'].values() for item in group]
        for path in frozen_sources:
            digest.update(path.name.encode()); digest.update(path.read_bytes())
        exe = WORK / ('eval-prototype-' + digest.hexdigest()[:12] + '.exe')
        if not args.skip_build:
            build = run([compiler, 'build', '--project=' + str(project), '--output=' + str(exe), '--no-cache'])
            (WORK / 'build.stdout').write_text(build.stdout)
            (WORK / 'build.stderr').write_text(build.stderr)
            if build.returncode:
                print(build.stdout[-12000:] + build.stderr[-12000:]); return build.returncode
    if args.build_only:
        (WORK / 'latest-eval.txt').write_text(str(exe))
        print(json.dumps({'executable':str(exe),'bytes':exe.stat().st_size,'built':True})); return 0
    rows = []
    for expression, expected in [('1 + 2', '3\n'), ('(8 * 7) - 2', '54\n'), ('false && (1 / 0 == 0)', 'false\n'), ('"hello" == "hello"', 'true\n')]:
        p = run([exe, 'eval', expression])
        rows.append(dict(expression=expression, expected=expected, stdout=p.stdout, stderr=p.stderr, code=p.returncode,
                         passed=p.returncode == 0 and p.stdout == expected))
    p = run([exe, 'repl'], input='i32 counter=1; io.println("once");\ncounter=counter+1; counter\ni32 broken=true;\ncounter\n:quit\n')
    rows.append(dict(case='persistent-no-replay-failed-cell', stdout=p.stdout, stderr=p.stderr, code=p.returncode,
                     passed=p.returncode == 0 and p.stdout == 'once\n2\n2\n' and p.stderr.count('error[SH28-CHECK]') == 1))
    rows += differential(compiler, exe)
    rows += lifecycle(exe)
    piped = run([exe, 'repl'], input='i32 x = 1; io.println("once");\nx = x + 1; x\n:type x + 2\n:vars\nx\n:quit\n')
    rows.append(dict(case='piped-repl-type-vars', code=piped.returncode, stdout=piped.stdout, stderr=piped.stderr,
                     passed=piped.returncode == 0 and piped.stdout == 'once\n2\ni32\nx : i32 = 2\n2\n'))
    unchanged = compiler_hash == hashlib.sha256(compiler.read_bytes()).hexdigest()
    rows.append(dict(case='compiler-artifact-unchanged', passed=unchanged))
    report = dict(schema='sh28-eval-candidate-v2', executable=str(exe), executable_bytes=exe.stat().st_size, tests=rows,
                  compiler=str(compiler), compiler_sha256=compiler_hash,
                  executable_sha256=hashlib.sha256(exe.read_bytes()).hexdigest(),
                  source_sha256={str(path.relative_to(WORK)): hashlib.sha256(path.read_bytes()).hexdigest()
                                 for path in frozen_sources},
                  same_binary=candidate_mode, artifacts_unchanged=unchanged,
                  verification_isolation=('supplied compiler only; production eval/repl/script; native oracle programs built by that same binary; copy-only check uses byte-identical copy' if candidate_mode else 'intermediate component prototype; HEAD compiler snapshots with explicit current integration inputs'),
                  coverage_scope='Evaluator operations, differential execution and persistent-session lifecycle; complete Core/Hosted/module/resource coverage is required by separate final-matrix gates.',
                  complete_core_hosted_coverage=False)
    (WORK / 'report.json').write_text(json.dumps(report, indent=2))
    (WORK / 'latest-eval.txt').write_text(str(exe))
    print(json.dumps({'report':str(WORK / 'report.json'), 'same_binary':candidate_mode, 'executable': str(exe), 'executable_bytes': report['executable_bytes'], 'passed': sum(row['passed'] for row in rows), 'total': len(rows), 'failed': [row for row in rows if not row['passed']]}, indent=2))
    return 0 if all(row['passed'] for row in rows) else 1

if __name__ == '__main__':
    sys.exit(main())

