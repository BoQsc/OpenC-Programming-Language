"""Probe real module records/shared semantic graph without flattening sources.

This verifies graph preparation and canonical all-source checking. Optional
--evaluator verifies actual cross-source Core execution and explicit overrides.
All generated compiler inputs and fixtures are isolated under build-output.
"""
from __future__ import annotations

import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "compiler/selfhost/source"

ENTRY = r'''import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
struct Sh28Session {
    DBuffer cell_source; ptr byte cell_fragments; usize cell_fragment_count;
    DBuffer source; DBuffer diagnostic; bool ready;
    text module_project_path; text module_source_path; ptr byte modules_state;
}
unsafe void modules_index(ref IrContext base) {
    base.native_layout_size_cache=memory.alloc((base.types.capacity+1)*size_of(usize));
    base.native_layout_alignment_cache=memory.alloc((base.types.capacity+1)*size_of(usize));
    base.native_layout_state_cache=memory.alloc((base.types.capacity+1)*size_of(usize));
    base.function_bucket_capacity=ir_index_capacity(base.symbols.length*2+1);
    base.function_bucket_heads=memory.alloc(base.function_bucket_capacity*size_of(usize));
    base.function_bucket_next=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.function_parameter_first=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.function_parameter_count=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.parameter_next=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.function_local_range_first=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.function_local_range_end=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.type_aggregate_symbols=memory.alloc((base.types.capacity+1)*size_of(usize));
    base.aggregate_field_first=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.field_next=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.enum_item_value=memory.alloc((base.symbols.length+1)*size_of(usize));
    base.symbol_export_cache=memory.alloc((base.symbols.length+1)*size_of(usize));
    ptr byte last=memory.alloc((base.symbols.length+1)*size_of(usize));
    ir_initialize_symbol_indexes(base,last);memory.free(last);
}
unsafe void modules_unindex(ref IrContext base) {
    memory.free(base.native_layout_size_cache);memory.free(base.native_layout_alignment_cache);memory.free(base.native_layout_state_cache);
    memory.free(base.function_bucket_heads);memory.free(base.function_bucket_next);
    memory.free(base.function_parameter_first);memory.free(base.function_parameter_count);memory.free(base.parameter_next);
    memory.free(base.function_local_range_first);memory.free(base.function_local_range_end);
    memory.free(base.type_aggregate_symbols);memory.free(base.aggregate_field_first);memory.free(base.field_next);
    memory.free(base.enum_item_value);memory.free(base.symbol_export_cache);
}
unsafe bool modules_contexts_body(ref Sh28Session session,ref IrContext base,ref Sh28EvalModules state) {
    usize record=0;
    while record<state.source_count {
        ResolutionParsedSource cached=resolution_cached_parsed_source(state.parsed,record);
        IrContext local=sh28_eval_modules_context(session,base,record);
        bool valid=local.syntax_data!=null && local.source_record==record &&
            local.module_index==read_usize(state.source_modules,record*8) &&
            local.token_data!=cached.token_data && local.syntax_data!=cached.syntax_data &&
            local.tokens.length==cached.tokens.length && local.syntax.length==cached.syntax.length &&
            local.module_data==base.module_data && local.source_data==base.source_data &&
            local.type_data==base.type_data && local.symbol_data==base.symbol_data &&
            local.detail_data==base.detail_data && local.function_bucket_heads==base.function_bucket_heads &&
            local.native_layout_size_cache==base.native_layout_size_cache && local.native_layout_size_cache!=null &&
            local.native_layout_alignment_cache==base.native_layout_alignment_cache &&
            local.native_layout_state_cache==base.native_layout_state_cache;
        if local.syntax_data!=null { c_release_source_context(local,null); }
        if !valid { return false; }
        // Recreate after release: retained parse backing must still be alive.
        IrContext repeated=sh28_eval_modules_context(session,base,record);
        bool retained=repeated.syntax_data!=null && repeated.syntax.length==cached.syntax.length;
        if repeated.syntax_data!=null { c_release_source_context(repeated,null); }
        if !retained { return false; }
        record=record+1;
    }
    IrContext rejected=sh28_eval_modules_context(session,base,state.source_count);
    if rejected.syntax_data!=null { return false; }
    session.diagnostic.length=0;
    io.print("CONTEXTS ");io.println(state.source_count);
    return true;
}
unsafe i32 main() {
    text contents; status read=file.read_text(process.argument(1),out contents);
    if !read.ok { return 90; }
    Sh28Session session=Sh28Session{
        cell_source=d_buffer_create(1),cell_fragments=null,cell_fragment_count=0,
        source=d_buffer_create(text.byte_length(contents)+1), diagnostic=d_buffer_create(4096),ready=false,
        module_project_path=process.argument(0),module_source_path=process.argument(1),modules_state=null
    };
    d_put(session.source,contents);
    PackedBuffer modules=PackedBuffer{length=1,capacity=1};
    PackedBuffer types=PackedBuffer{length=0,capacity=128};
    PackedBuffer symbols=PackedBuffer{length=0,capacity=128};
    IrContext base=backend_base_context("sh28.session","",memory.alloc(record_stride()),modules,
        memory.alloc(record_stride()),memory.alloc(128*record_stride()),types,
        memory.alloc(128*record_stride()),memory.alloc(128*record_stride()),symbols,1);
    bool prepared=sh28_eval_modules_prepare(session,base);
    bool valid=prepared;
    if prepared && (process.argument(2)=="validate" || process.argument(2)=="imports") {
        modules_index(base);
        if process.argument(2)=="imports" { valid=sh28_eval_modules_validate_imports(session,base); }
        else { valid=sh28_eval_modules_validate(session,base); }
        if valid { valid=modules_contexts_body(session,base,*reinterpret(ptr Sh28EvalModules,session.modules_state)); }
        modules_unindex(base);
    }
    if valid {
        io.print("GRAPH ");io.print(base.modules.length);io.print(" ");
        io.print(sh28_eval_modules_sources(session));io.print(" ");io.println(sh28_eval_modules_nodes(session));
        usize module=0;
        while module<base.modules.length {
            io.print("MODULE ");io.print(module);io.print(" ");
            io.println(project_slice(base.project_source,read_record_field(base.module_data,module,0),read_record_field(base.module_data,module,1)));
            module=module+1;
        }
        usize record=0;
        while record<sh28_eval_modules_sources(session) {
            io.print("SOURCE ");io.print(record);io.print(" ");
            io.println(project_source_record_path(base.project_source,base.project_root,base.source_data,record));
            record=record+1;
        }
    } else { io.error(d_buffer_text(session.diagnostic));io.error("\n"); }
    memory.free(base.module_data);memory.free(base.source_data);memory.free(base.type_data);
    memory.free(base.symbol_data);memory.free(base.detail_data);
    sh28_eval_modules_release(session.modules_state);
    d_buffer_destroy(session.source);d_buffer_destroy(session.diagnostic);d_buffer_destroy(session.cell_source);
    if !valid { return 1; } return 0;
}
'''


def run(argv, timeout=180, cwd=ROOT):
    return subprocess.run([str(x) for x in argv], cwd=cwd, capture_output=True, timeout=timeout)


def build(compiler, output):
    base = ROOT / "build-output/z28/platform/openc.project.json"
    project = json.loads(base.read_text())
    paths = []
    for path in project["modules"]["openc.selfhost.main"]:
        source = (base.parent / path).resolve()
        if source.name == "main_driver.p":
            target = output / source.name
            target.write_text(source.read_text().replace("unsafe i32 main() {", "unsafe i32 modules_oracle_main() {"), encoding="utf-8")
            source = target
        if source.name == "project_manifest.p":
            source = SOURCE / source.name
        paths.append(str(source))
    for source in sorted(SOURCE.glob("sh28_content*.p")):
        paths.append(str(source))
    paths.append(str(SOURCE / "sh28_eval_modules.p"))
    paths.append(str(SOURCE / "sh28_reachability.p"))
    paths.append(str(SOURCE / "sh28_eval_context.p"))
    paths.append(str(SOURCE / "sh28_eval_diagnostics.p"))
    entry = output / "entry.p"
    entry.write_text(ENTRY, encoding="utf-8")
    paths.append(str(entry))
    project["modules"] = {"openc.selfhost.main": paths}
    project["output_directory"] = str(output / "objects")
    manifest = output / "openc.project.json"
    manifest.write_text(json.dumps(project, indent=2), encoding="utf-8")
    executable = output / "modules.exe"
    result = run([compiler,"build",f"--project={manifest}",f"--output={executable}","--no-cache"],900)
    (output / "build.stdout").write_bytes(result.stdout)
    (output / "build.stderr").write_bytes(result.stderr)
    assert result.returncode == 0, (result.stdout+result.stderr).decode("utf-8","replace")[-8000:]
    return executable


def fixtures(executable, output):
    rows=[]
    def check(name, modules, sources, expected=None, mode="validate", project=True, required=None, diagnostic_required=None, missing_project=False, buffered_flow=False):
        folder=output/name
        folder.mkdir(exist_ok=True)
        for path, contents in sources.items():
            (folder/path).write_text(contents,encoding="utf-8")
        manifest=folder/("missing.project.json" if missing_project else "openc.project.json")
        if project and not missing_project:
            manifest.write_text(json.dumps({"name":name,"modules":modules}),encoding="utf-8")
        entry=folder/"entry.p"
        result=run([executable,manifest if project else "",entry,mode],30)
        stdout=result.stdout.decode("utf-8","replace").replace("\r\n","\n")
        stderr=result.stderr.decode("utf-8","replace")
        passed=result.returncode == (1 if expected else 0)
        if expected:
            passed=passed and expected in stderr and stdout == ""
            if buffered_flow:
                lines=stderr.splitlines()
                passed=passed and lines[0].startswith("error[SH28-MODULE-CHECK]") and all(line.startswith("error[OPENC-") for line in lines[1:])
            else:
                passed=passed and stderr.count("error[") == 1 and stderr.count("\n") == 1
        else:
            passed=passed and stderr == ""
        if required: passed=passed and all(text in stdout for text in required)
        if diagnostic_required: passed=passed and all(text in stderr for text in diagnostic_required)
        rows.append(dict(name=name,passed=passed,exit=result.returncode,stdout=stdout,stderr=stderr))
        print(name, "PASS" if passed else "FAIL",flush=True)
    check("transitive-real-records",{"calc":["calc.p"],"app":["entry.p","sibling.p"],"constants":["constants.p"]},{
        "entry.p":"import calc; i32 main(){return calc.answer()-42;}\n",
        "sibling.p":"i32 sibling(){return 2;}\n",
        "calc.p":"import constants; export i32 answer(){return constants.number();}\n",
        "constants.p":"export i32 number(){return 42;}\n"},required=["GRAPH 3 4 ","MODULE 0 app\n","MODULE 1 calc\n","MODULE 2 constants\n"])
    check("private-export-rejected",{"app":["entry.p"],"calc":["calc.p"]},{
        "entry.p":"import calc; i32 main(){return calc.secret();}\n","calc.p":"i32 secret(){return 42;}\n"},expected="SH28-MODULE-CHECK")
    check("missing-import",{"app":["entry.p"]},{"entry.p":"import missing.library; i32 main(){return 0;}\n"},expected="OPENC-MODULE-IMPORT-MISSING-001")
    check("imported-source-read-error",{"app":["entry.p"],"calc":["absent.p"]},{"entry.p":"import calc; i32 main(){return 0;}\n"},expected="OPENC-PROJECT-SOURCE-READ-001")
    check("imported-syntax-error",{"app":["entry.p"],"calc":["calc.p"]},{"entry.p":"import calc; i32 main(){return 0;}\n","calc.p":"export i32 broken( {\n"},expected="SH28-MODULE-SYNTAX",diagnostic_required=["calc.p", " rule=", " byte=", " length=", " line=", " column="])
    check("cycle-three-modules",{"app":["entry.p"],"a":["a.p"],"b":["b.p"]},{"entry.p":"import a; i32 main(){return 0;}\n","a.p":"import b; export i32 a(){return 1;}\n","b.p":"import app; export i32 b(){return 1;}\n"},expected="OPENC-MODULE-CYCLE-001",mode="graph")
    check("explicit-content-override",{"app":["entry.p"],"windows.foundation":["override.p"]},{"entry.p":"import windows.foundation; i32 main(){return foundation.custom();}\n","override.p":"export i32 custom(){return 0;}\n"},required=["GRAPH 2 2 ","MODULE 1 windows.foundation\n"])
    check("empty-project-absolute-source",{}, {"entry.p":"i32 main(){return 0;}\n"},project=False,required=["GRAPH 1 1 ","MODULE 0 sh28.session\n"])
    check("embedded-memory-module",{}, {"entry.p":"import system.memory; i32 main(){return 0;}\n"},project=False,mode="graph",required=["GRAPH 2 2 ","@openc/standard_library/system.memory/source/memory.p"])
    check("ambiguous-import-qualifier",{"app":["entry.p"],"one.lib":["one.p"],"two.lib":["two.p"]},{"entry.p":"import one.lib; import two.lib; i32 main(){return 0;}\n","one.p":"export i32 one(){return 1;}\n","two.p":"export i32 two(){return 2;}\n"},expected="OPENC-MODULE-QUALIFIER-AMBIGUOUS-001",mode="graph")
    check("cross-source-import-qualifier",{"app":["entry.p","sibling.p"],"one.lib":["one.p"],"two.lib":["two.p"]},{"entry.p":"import one.lib; i32 main(){return 0;}\n","sibling.p":"import two.lib; i32 sibling(){return 0;}\n","one.p":"export i32 one(){return 1;}\n","two.p":"export i32 two(){return 2;}\n"},expected="OPENC-MODULE-QUALIFIER-AMBIGUOUS-001",mode="graph")
    check("imported-source-parser-budget",{"app":["entry.p"],"large":["large.p"]},{"entry.p":"import large; i32 main(){return 0;}\n","large.p":"/*"+"x"*65536+"*/\n"},expected="SH28-MODULE-LIMIT",mode="graph")
    check("ambiguous-entry-identity",{"app":["entry.p"],"other":["entry.p"]},{"entry.p":"i32 main(){return 0;}\n"},expected="SH28-MODULE-PROJECT",mode="graph")
    check("required-manifest-missing",{}, {"entry.p":"i32 main(){return 0;}\n"},expected="SH28-MODULE-PROJECT",mode="graph",missing_project=True)
    check("aggregate-ast-budget",{"app":["entry.p"],"many":["many.p"]},{"entry.p":"import many; i32 main(){return 0;}\n","many.p":"".join(f"i32 g{i}(){{0;0;return 0;}}\n" for i in range(2000))},expected="SH28-MODULE-LIMIT",mode="graph",diagnostic_required=["16384 AST nodes"])
    check("buffered-imported-flow-diagnostic",{"app":["entry.p"],"bad":["bad.p"]},{"entry.p":"import bad; i32 main(){return 0;}\n","bad.p":"export i32 bad(){ i32 uninitialized; return uninitialized; }\n"},expected="SH28-MODULE-CHECK",mode="imports",buffered_flow=True,
          diagnostic_required=["OPENC-SAFE-INIT-001", "source=1", " byte=", " length=", " line=", " column=", " phase=", " path=", "bad.p"])
    root_modules={"app":["entry.p"],"calc":["calc.p"]}
    root_files={"entry.p":"import calc; i32 main(){i32 uninitialized;return uninitialized;}\n","calc.p":"export i32 okay(){return 1;}\n"}
    check("root-validation-deferred-to-caller",root_modules,root_files,mode="imports",required=["CONTEXTS 2\n", "GRAPH 2 2 "])
    check("all-source-gate-still-checks-root",root_modules,root_files,expected="SH28-MODULE-CHECK",buffered_flow=True,
          diagnostic_required=["OPENC-SAFE-INIT-001", "source=0", "generated=true"])
    return rows


def execution_checks(evaluator, compiler, output):
    # Explicit project overrides isolate user-module execution from unresolved
    # canonical Hosted curation. This is not a full Hosted module pass.
    builtins={f"system.{name}":[] for name in ("io","text","memory","path","process","file")}
    cases=[
        ("transitive-and-recursive", "import calc;\n", "io.println(calc.add(40,2)); io.println(calc.factorial(6));\n",
         {"calc":["calc.p"],"constants":["constants.p"]},
         {"calc.p":"import constants; export i32 add(i32 x,i32 y){return x+y+constants.zero();} export i32 factorial(i32 n){if n<2{return 1;} return n*factorial(n-1);}\n",
          "constants.p":"export i32 zero(){return 0;}\n"}, "42\n720\n", True),
        ("imported-resource-reference-and-scope", "import calc;\n",
         "calc.Pair value=calc.make(); scope calc.show(value); calc.bump(value); io.println(value.x+value.y);\n",
         {"calc":["calc.p"]},
         {"calc.p":"import system.io; export struct Pair{i32 x;i32 y;} export Pair make(){return Pair{x=4,y=5};} export void bump(ref Pair value){value.x=value.x+1;} export void show(Pair value){io.println(value.x+value.y);}\n"},
         "10\n9\n",True),
        ("user-runtime-name-collisions", "import owned;\n",
         "io.println(owned.win_foundation_last_error_runtime()); io.println(owned.ocw_utf16_encode(5));\n",
         {"owned":["owned.p"]},
         {"owned.p":"export i32 win_foundation_last_error_runtime(){return 17;} export i32 ocw_utf16_encode(i32 value){return value+1;}\n"},
         "17\n6\n",False),
        ("explicit-hosted-function-override", "", "io.println(text.byte_length(\"abc\"));\n",
         {"system.text":["custom_text.p"]},
         {"custom_text.p":"export usize byte_length(text value){return 1234;}\n"}, "1234\n",True),
    ]
    rows=[]
    for name,declarations,body,modules,files,expected,oracle in cases:
        folder=output/("execution-"+name);folder.mkdir(exist_ok=True)
        for path,contents in files.items(): (folder/path).write_text(contents,encoding="utf-8")
        script=folder/"entry.p";script.write_text(declarations+body,encoding="utf-8")
        mapping={"app":["entry.p"],**builtins,**modules}
        manifest=folder/"openc.project.json";manifest.write_text(json.dumps({"name":name,"modules":mapping}),encoding="utf-8")
        vm=run([evaluator,"script",script],60)
        observed=vm.stdout.decode("utf-8","replace").replace("\r\n","\n")
        error=vm.stderr.decode("utf-8","replace")
        passed=vm.returncode==0 and observed==expected and error==""
        row=dict(name=name,passed=passed,vm_exit=vm.returncode,stdout=observed,stderr=error,
                 native_oracle=oracle,scope="explicit project overrides for builtin modules; user Core module execution")
        if oracle:
            native_source=folder/"oracle.p"
            native_source.write_text("import system.io; import system.text;\n"+declarations+"\nunsafe i32 main(){\n"+body+"return 0;}\n",encoding="utf-8")
            native_mapping={**mapping,"app":["oracle.p"]}
            native_manifest=folder/"native.project.json";native_manifest.write_text(json.dumps({"name":name,"modules":native_mapping}),encoding="utf-8")
            native_exe=folder/"oracle.exe"
            build_result=run([compiler,"build",f"--project={native_manifest}",f"--output={native_exe}","--no-cache"],180)
            row["native_build_exit"]=build_result.returncode
            row["native_build_diagnostic"]=(build_result.stdout+build_result.stderr).decode("utf-8","replace")
            if build_result.returncode==0:
                native=run([native_exe],30)
                row["native_exit"]=native.returncode
                row["native_stdout"]=native.stdout.decode("utf-8","replace").replace("\r\n","\n")
                row["passed"]=passed and native.returncode==0 and row["native_stdout"]==expected
            else: row["passed"]=False
        rows.append(row)
        print("execution-"+name,"PASS" if row["passed"] else "FAIL",flush=True)
    return rows


def canonical_hosted_checks(evaluator, output):
    folder=output/"canonical-hosted";folder.mkdir(exist_ok=True)
    assert not (folder/"openc.project.json").exists(), "canonical gate requires no project overrides"
    data=folder/"roundtrip.txt"
    literal=json.dumps(str(data).replace("\\","/"),ensure_ascii=False)
    cases=[
        ("canonical-six-module-loading", "1+2", "3\n"),
        ("canonical-text-scalars", 'text.length("A🙂世")', "3\n"),
        ("canonical-utf8-owned-bytes", '''memory.Bytes bytes; status encoded=text.encode_utf8("canonical Україна 🙂",out bytes);
if encoded.ok { text value; status decoded=text.decode_utf8(bytes,out value); if decoded.ok {io.println(value);} memory.bytes_destroy(bytes); } encoded.ok''', "canonical Україна 🙂\ntrue\n"),
        ("canonical-path-owned-bytes", '''memory.Bytes bytes; status joined=path.join("alpha","beta",out bytes);
if joined.ok { text value; status decoded=text.decode_utf8(bytes,out value); if decoded.ok {io.println(value);} memory.bytes_destroy(bytes); } joined.ok''', "alpha/beta\ntrue\n"),
        ("canonical-process-and-path", "path.is_absolute(process.executable_path())", "true\n"),
        ("canonical-file-resource-roundtrip", f'''status written=file.write_text({literal},"canonical 🙂");
text value; status loaded=file.read_text({literal},out value); if loaded.ok {{io.println(value);}} written.ok && loaded.ok''', "canonical 🙂\ntrue\n"),
    ]
    rows=[]
    def check(name,cell,expected):
        result=run([evaluator,"eval",cell],60,cwd=folder)
        observed=result.stdout.decode("utf-8","replace").replace("\r\n","\n")
        error=result.stderr.decode("utf-8","replace")
        row=dict(name=name,passed=result.returncode==0 and observed==expected and error=="",
                 exit=result.returncode,stdout=observed,stderr=error,
                 scope="canonical six Hosted modules; no project overrides; representative public API behavior")
        if name=="canonical-file-resource-roundtrip":
            row["file_bytes_match"]=data.exists() and data.read_bytes()=="canonical 🙂".encode("utf-8")
            row["passed"]=row["passed"] and row["file_bytes_match"]
        rows.append(row)
        print(name,"PASS" if row["passed"] else "FAIL",flush=True)
    for name,cell,expected in cases: check(name,cell,expected)
    check("canonical-windows-foundation",'''import windows.foundation;
foundation.Utf16 wide; status encoded=foundation.encode_utf16("Windows 🙂",out wide);
if encoded.ok {foundation.OwnedText value; status decoded=foundation.decode_utf16(wide,out value);
if decoded.ok {unsafe {io.println(foundation.view(value));} foundation.text_destroy(value);} foundation.utf16_destroy(wide);} encoded.ok''',"Windows 🙂\ntrue\n")
    check("canonical-windows-desktop",'''import windows.window;
window.Window desktop; status got=window.desktop(out desktop);
if got.ok {if window.valid(desktop) {io.println("valid");} else {io.println("invalid");}} got.ok''',"valid\ntrue\n")
    user32=ctypes.WinDLL("user32",use_last_error=True)
    user32.CreateWindowExW.argtypes=[wintypes.DWORD,wintypes.LPCWSTR,wintypes.LPCWSTR,
        wintypes.DWORD,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,
        wintypes.HWND,wintypes.HMENU,wintypes.HINSTANCE,wintypes.LPVOID]
    user32.CreateWindowExW.restype=wintypes.HWND
    user32.IsWindowVisible.argtypes=[wintypes.HWND]
    user32.DestroyWindow.argtypes=[wintypes.HWND]
    title="Imported VM Україна 世界 🙂"
    handle=user32.CreateWindowExW(0,"STATIC",title,0,0,0,1,1,None,None,None,None)
    assert handle and not user32.IsWindowVisible(handle)
    try:
        check("canonical-windows-hidden-title",f'''import windows.foundation; import windows.window;
window.Window value=window.Window{{value={handle}}}; foundation.OwnedText title;
status got=window.title(value,out title); if got.ok {{unsafe {{io.println(foundation.view(title));}} foundation.text_destroy(title);}} got.ok''',title+"\ntrue\n")
    finally:
        assert user32.DestroyWindow(handle)
    return rows


def integrated_graph_checks(compiler,output):
    rows=[]
    cases=[
        ("integrated-missing-import",{"app":["entry.p"]},{"entry.p":"import missing.library; io.println(\"bad\");"},"OPENC-MODULE-IMPORT-MISSING-001"),
        ("integrated-private-export",{"app":["entry.p"],"calc":["calc.p"]},{"entry.p":"import calc; io.print(calc.secret());","calc.p":"i32 secret(){return 42;}"},"SH28-CHECK"),
        ("integrated-import-syntax",{"app":["entry.p"],"calc":["calc.p"]},{"entry.p":"import calc; io.println(\"bad\");","calc.p":"export i32 broken( {"},"SH28-MODULE-SYNTAX"),
        ("integrated-import-read",{"app":["entry.p"],"calc":["absent.p"]},{"entry.p":"import calc; io.println(\"bad\");"},"OPENC-PROJECT-SOURCE-READ-001"),
        ("integrated-module-cycle",{"app":["entry.p"],"calc":["calc.p"]},{"entry.p":"import calc; io.println(\"bad\");","calc.p":"import app; export i32 number(){return 0;}"},"OPENC-MODULE-CYCLE-001"),
        ("integrated-qualifier-ambiguity",{"app":["entry.p"],"one.lib":["one.p"],"two.lib":["two.p"]},{"entry.p":"import one.lib; import two.lib; io.println(\"bad\");","one.p":"export i32 one(){return 1;}","two.p":"export i32 two(){return 2;}"},"OPENC-MODULE-QUALIFIER-AMBIGUOUS-001")]
    for name,modules,files,expected in cases:
        folder=output/name;folder.mkdir()
        for path,source in files.items():(folder/path).write_text(source,encoding="utf-8")
        (folder/"openc.project.json").write_text(json.dumps({"modules":modules}),encoding="utf-8")
        result=run([compiler,"script",folder/"entry.p"],30,cwd=folder)
        stdout=result.stdout.decode("utf-8","replace");stderr=result.stderr.decode("utf-8","replace")
        row={"name":name,"passed":result.returncode==1 and stdout=="" and expected in stderr,
             "exit":result.returncode,"stdout":stdout,"stderr":stderr,"expected_rule":expected}
        rows.append(row);print(name,"PASS" if row["passed"] else "FAIL",flush=True)
    return rows


def profile_graph_checks(compiler, output):
    """Policy must survive root replacement and reach imported source checks."""
    cases = [
        ("critical", {"profile":"critical"}, True),
        ("standard", {"profile":"standard"}, False),
        ("default-nested-critical", {"metadata":{"profile":"critical"}}, False),
        ("critical-nested-standard", {"metadata":{"profile":"standard"},"profile":"critical"}, True),
        ("critical-after-modules", {"profile":"critical"}, True),
        ("default-quoted-critical", {"notes":'quoted "profile":"critical" is not policy'}, False),
    ]
    rows = []
    rule = "OPENC-STMT-UNREACHABLE-001"
    for name, metadata, critical in cases:
        folder = output/("profile-"+name); folder.mkdir()
        (folder/"entry.p").write_text('import calc; io.print(calc.value()); io.println("");\n', encoding="utf-8")
        (folder/"calc.p").write_text('export i32 value(){return 7; i32 dead=9;}\n', encoding="utf-8")
        manifest = {**metadata, "modules":{"app":["entry.p"],"calc":["calc.p"]}}
        if name == "critical-after-modules": manifest = {"modules":manifest["modules"], **metadata}
        (folder/"openc.project.json").write_text(json.dumps(manifest),encoding="utf-8")
        result = run([compiler,"script",folder/"entry.p"],30,cwd=folder)
        stdout = result.stdout.decode("utf-8","replace").replace("\r\n","\n")
        stderr = result.stderr.decode("utf-8","replace")
        passed = result.returncode == (1 if critical else 0) and stdout == ("" if critical else "7\n")
        if critical: passed = passed and rule in stderr and "warning[" not in stderr
        else: passed = passed and "error[" not in stderr and f"warning[{rule}]" in stderr
        row = {"name":"profile-"+name,"passed":passed,"exit":result.returncode,"stdout":stdout,"stderr":stderr,
               "expected_profile":"critical" if critical else "standard", "scope":"top-level policy retained through synthetic module graph manifest"}
        rows.append(row); print(row["name"],"PASS" if passed else "FAIL",flush=True)
    return rows


def public_graph_checks(compiler, output):
    """New exports through transitive, multi-source graphs in both engines."""
    library = {f"system.{m}":[f"@openc/standard_library/system.{m}/source/{m}.p"]
               for m in ("file","memory","path","process","text","io")}
    library.update({f"windows.{m}":[f"@openc/standard_library/windows.{m}/source/{m}.p"]
                    for m in ("foundation","window")})
    cases = [
        ("public-normalize-transitive", {"demo.facade":["facade.p"], "demo.paths":["paths.p"]},
         {"facade.p":'''import demo.paths; import system.io;
export void show(){io.println(paths.normalized());}''',
          "paths.p":'''import system.path;
export text normalized(){return path.normalize("//server/share/alpha/../../世界/./🙂");}'''},
         "facade.show();", "//server/share/世界/🙂\n", {}),
        ("public-hosted-windows-multisource", {"demo.facade":["facade.p"],"demo.records":["records.p","convert.p"]},
         {"facade.p":'''import demo.records; import system.io; import windows.window;
export void show(){records.roundtrip(); window.Window value; status got=window.desktop(out value);
if got.ok {io.print(window.valid(value)); io.println("");}}''',
          "records.p":'''import system.path; import system.file;
export void roundtrip(){text name=path.normalize("folder/../graph.txt"); status written=file.write_text(name,"graph Україна 🙂");
if !written.ok {return;} text value; status got=file.read_text(name,out value);
if !got.ok {return;} convert(value);}''',
          "convert.p":'''import windows.foundation; import system.io;
void convert(text value){foundation.Utf16 wide; status encoded=foundation.encode_utf16(value,out wide); if !encoded.ok {return;}
scope foundation.utf16_destroy(wide); foundation.OwnedText decoded; status got=foundation.decode_utf16(wide,out decoded); if !got.ok {return;}
scope foundation.text_destroy(decoded); unsafe {io.println(foundation.view(decoded));}}'''},
         "facade.show();", "graph Україна 🙂\ntrue\n", {"graph.txt":"graph Україна 🙂".encode("utf-8")}),
    ]
    from verify_sh28_eval_hosted import effects, execute
    rows = []
    for name, modules, sources, body, expected, expected_effects in cases:
        folder = output/name; folder.mkdir()
        for path, source in sources.items(): (folder/path).write_text(source,encoding="utf-8")
        imports = "import demo.facade;\n"
        script = folder/"entry.p"; script.write_text(imports+body+"\n",encoding="utf-8")
        native = folder/"native.p"; native.write_text(imports+"unsafe i32 main(){"+body+"return 0;}\n",encoding="utf-8")
        (folder/"openc.project.json").write_text(json.dumps({"modules":{"app":["entry.p"],**modules}}),encoding="utf-8")
        manifest = folder/"native.project.json"
        manifest.write_text(json.dumps({"modules":{"app":["native.p"],**modules,**library}}),encoding="utf-8")
        executable = folder/"native.exe"
        build_result = run([compiler,"build",f"--project={manifest}",f"--output={executable}","--no-cache"],180)
        (folder/"build.stdout").write_bytes(build_result.stdout); (folder/"build.stderr").write_bytes(build_result.stderr)
        vm_cwd = folder/"vm-effects"; vm_cwd.mkdir()
        native_cwd = folder/"native-effects"; native_cwd.mkdir()
        vm = execute([compiler,"script",script],vm_cwd,folder,"vm")
        native_result = execute([executable],native_cwd,folder,"native") if build_result.returncode == 0 else None
        oracle = {"exit":0,"stdout":expected,"stderr":""}
        passed = vm == oracle and native_result == oracle and effects(vm_cwd) == expected_effects and effects(native_cwd) == expected_effects
        row = {"name":name,"passed":passed,"build_exit":build_result.returncode,"vm":vm,"native":native_result,
               "native_oracle":True,"scope":"public embedded modules reached through transitive user modules and separate source records",
               "file_effects_match":effects(vm_cwd) == expected_effects and effects(native_cwd) == expected_effects}
        rows.append(row); print(name,"PASS" if passed else "FAIL",flush=True)
    return rows


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--skip-build",action="store_true",help="Reuse an explicit component graph probe only")
    parser.add_argument("--component-probe",action="store_true",help="Also build the separate native graph introspection harness; never replaces evaluator")
    parser.add_argument("--evaluator",type=Path,help="Must be byte-identical to --compiler; defaults to the compiler")
    parser.add_argument("--canonical-hosted",action="store_true",help="Compatibility flag; canonical/public module checks always run")
    args=parser.parse_args()
    compiler=args.compiler.resolve(strict=True);evaluator=(args.evaluator or args.compiler).resolve(strict=True)
    digest=hashlib.sha256(compiler.read_bytes()).hexdigest()
    if hashlib.sha256(evaluator.read_bytes()).hexdigest()!=digest:parser.error("--evaluator must be the same binary as --compiler")
    output=args.output.resolve();output.mkdir(parents=True,exist_ok=False)
    rows=[];component=None
    if args.component_probe:
        executable=output/"modules.exe"
        if not args.skip_build:executable=build(compiler,output)
        component={"sha256":hashlib.sha256(executable.read_bytes()).hexdigest(),"scope":"optional separate native source-context pointer introspection; not evaluator identity"}
        rows+=fixtures(executable,output)
    rows+=integrated_graph_checks(evaluator,output)
    profiles=profile_graph_checks(evaluator,output);rows+=profiles
    public_graph=public_graph_checks(compiler,output);rows+=public_graph
    execution=execution_checks(evaluator,compiler,output);rows+=execution
    canonical=canonical_hosted_checks(evaluator,output);rows+=canonical
    from verify_sh28_eval_windows import public_module_checks, public_windows_inventory
    windows=public_module_checks(compiler,output/"public-windows");rows+=windows
    required, windows_abi, windows_gaps = public_windows_inventory(windows)
    gaps = list(windows_gaps)
    from verify_sh28_eval_hosted import public_hosted_checks
    hosted = public_hosted_checks(compiler,output/"public-hosted"); rows+=hosted["cases"]
    gaps += hosted["coverage_gaps"]
    gaps += [row["name"] for row in rows if not row["passed"]]
    same_binary=hashlib.sha256(compiler.read_bytes()).hexdigest()==digest==hashlib.sha256(evaluator.read_bytes()).hexdigest()
    report={"schema":"openc.sh28.module_graph.public_windows.v2","status":"PASS" if not gaps and same_binary else "FAIL",
        "same_binary":same_binary,"compiler":{"path":str(compiler),"sha256":digest,"bytes":compiler.stat().st_size},
        "evaluator":{"path":str(evaluator),"sha256":digest},"passed":sum(row["passed"] for row in rows),"total":len(rows),
        "cross_source_execution_verified":all(row["passed"] for row in execution),
        "source_context_ownership_verified":all(row["passed"] for row in execution) and all(row["passed"] for row in windows if row["name"]=="public-windows-cross-cell-resource"),
        "source_context_ownership_scope":"actual repeated source generations, user aggregate scope cleanup, and retained Windows resources; pointer introspection only with --component-probe",
        "component_probe":component,"canonical_hosted_modules_verified":all(row["passed"] for row in canonical),
        "complete_windows_api_coverage":not windows_gaps,"coverage_gaps":sorted(set(gaps)),
        "windows_public_api_inventory":required,"message_box_private_desktop":True,"tests":rows}
    report["profile_preservation_verified"] = all(row["passed"] for row in profiles)
    report["public_export_graph_parity_verified"] = all(row["passed"] for row in public_graph)
    report["complete_hosted_api_coverage"] = hosted["complete_hosted_api_coverage"]
    report["runtime_abi_inventory"] = {"hosted":hosted["abi_surface_inventory"]["runtime_alias_coverage"],"windows":windows_abi}
    (output/"result.json").write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    print(json.dumps({k:v for k,v in report.items() if k not in ("tests","runtime_abi_inventory")},indent=2),flush=True)
    return 0 if report["status"]=="PASS" else 1


if __name__=="__main__":raise SystemExit(main())
