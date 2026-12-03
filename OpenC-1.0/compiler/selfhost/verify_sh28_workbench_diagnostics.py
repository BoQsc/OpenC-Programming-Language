"""Twelve real compiler diagnostics mapped by the actual headless workbench."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import verify_sh28_workbench_hosts as hosts


def literal(value):
    return json.dumps(str(value),ensure_ascii=False)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args();compiler=args.compiler.resolve(strict=True)
    output=args.output.resolve();output.mkdir(parents=True,exist_ok=False)
    report={"schema":"openc.sh28.diagnostic_matrix.v1","status":"FAIL","compiler_sha256":hashlib.sha256(compiler.read_bytes()).hexdigest(),"cases":[]}
    names=["dependency-first","entry-first","same-basename","source-array","absolute","leading-parent","interior-parent","bom-crlf-unicode","stale-content","stale-manifest","same-bytes-replacement","dirty-decoy"]
    code=['unsafe i32 main() { Sh28Host h=sh28_host(); Sh28Workbench w=sh28_workbench();']
    try:
        for index,name in enumerate(names):
            case=output/name;case.mkdir();(case/"src").mkdir();(case/"lib").mkdir()
            entry=case/"src/main.p";dep=case/"lib/math-世界.p"
            entry_text='import project.math;\ni32 main() { return math.answer(); }\n'
            entry.write_text(entry_text,encoding="utf-8")
            dep_text='export i32 answer() { return true; }\n'
            if name=="bom-crlf-unicode":dep_text='\ufeff// 世界\r\n'+dep_text.replace('\n','\r\n')
            if name=="same-basename":dep=case/"lib/main.p"
            dep.write_bytes(dep_text.encode("utf-8"))
            dep_relative=dep.relative_to(case).as_posix()
            if name=="absolute":dep_relative=dep.as_posix()
            if name=="leading-parent":dep_relative="../"+name+"/"+dep_relative
            if name=="interior-parent":dep_relative="src/../"+dep_relative
            sources=[dep_relative]
            if name=="source-array":
                (case/"lib/first.p").write_text("// first source\n",encoding="utf-8")
                sources=["lib/first.p",dep_relative]
            modules={"project.math":sources,"project.main":["src/main.p"]}
            if name in ("entry-first","source-array"):modules={"project.main":["src/main.p"],"project.math":sources}
            manifest=case/"openc.project.json"
            manifest.write_text(json.dumps({"name":"navigation","edition":"OpenC 1.0","profile":"standard","target":"windows-x86_64","modules":modules},ensure_ascii=False),encoding="utf-8")
            command=[str(compiler),"build","--project="+str(manifest),"--output="+str(case/"error.exe"),"--no-cache"]
            result=subprocess.run(command,cwd=case,capture_output=True,text=True,encoding="utf-8",timeout=30)
            (case/"compiler.stdout").write_text(result.stdout,encoding="utf-8")
            (case/"compiler.stderr").write_text(result.stderr,encoding="utf-8")
            detail=re.search(r"ACCEPTANCE_DETAIL functions return_type (\d+) (\d+) (\d+)",result.stdout)
            assert result.returncode==1 and detail,(name,result.stdout,result.stderr)
            source,start,length=map(int,detail.groups())
            flattened=[p for a in modules.values() for p in a]
            assert source==flattened.index(dep_relative),(name,source,flattened)
            # Compiler offsets exclude the initial BOM and retain CRLF bytes.
            compiler_bytes=dep_text.removeprefix('\ufeff').encode('utf-8')
            normalized=compiler_bytes[:start].replace(b'\r\n',b'\n')
            expected_start=len(normalized);expected_end=len(compiler_bytes[:start+length].replace(b'\r\n',b'\n'))
            item={"name":name,"source_record":source,"raw_start":start,"raw_length":length,"normalized_range":[expected_start,expected_end]}
            report["cases"].append(item)
            diagnostic=detail.group(0)+"\n"
            code += [f'sh28_document_load(w.document,{literal(entry)}, {literal(entry_text)});',
                f'sh28_set(w.manifest,{literal(manifest)});sh28_diagnostic_snapshot(h,w);w.diagnostic_build=true;w.diagnostic_at=0;',
                f'sh28_clear(w.diagnostics);sh28_put(w.diagnostics,{literal(diagnostic)});']
            refusal=None
            if name=="stale-content":
                code += [f'file.write_text({literal(dep)},"export i32 answer() {{ return 1234; }}\\n");'];refusal="Diagnostic source changed"
            if name=="stale-manifest":
                code += [f'file.write_text({literal(manifest)},"{{\\\"modules\\\":{{}}}}");'];refusal="Project manifest changed"
            if name=="same-bytes-replacement":
                code += [f'Sh28Bytes old_name=sh28_wide({literal(dep)});Sh28Bytes new_name=sh28_wide({literal(str(dep)+".old")});',
                    'sh28_host_bind(h,89,"kernel32.dll","MoveFileExW");',
                    f'if sh28_os(h,89,sh28_address(old_name.data),sh28_address(new_name.data),0,0,0,0)==0 {{return {100+index};}}sh28_free(old_name);sh28_free(new_name);',
                    f'file.write_text({literal(dep)},{literal(dep_text)});'];refusal="Diagnostic source changed"
            if name=="dirty-decoy":code += ['sh28_insert(w.document,"unsaved");'];refusal="Rebuild after editing"
            code += ['sh28_diagnostic_next(h,w);']
            if refusal:
                code += [f'if !text.equal(sh28_view(w.document.path),{literal(entry)}) || !sh28_prefix(sh28_view(w.notice),{literal(refusal)}) {{io.error(sh28_view(w.notice));return {20+index};}}']
            else:
                code += [f'if !text.equal(sh28_view(w.document.path),{literal(dep)}) || w.document.cursor!={expected_start} || w.document.anchor!={expected_end} || !sh28_prefix(sh28_view(w.notice),"Compiler diagnostic selected") {{io.println(w.document.cursor);io.println(w.document.anchor);io.error(sh28_view(w.notice));return {20+index};}}']
            code += [f'io.println({literal("PASS "+name)});']
        code+=['sh28_workbench_free(h,w);sh28_host_free(h);return 0;}']
        hosts.FIXTURE=hosts.FIXTURE.split('unsafe i32 main() {',1)[0]+'\n'.join(code)
        executable=hosts.build(compiler,output/"harness")
        run=hosts.run([executable],cwd=output,timeout=30)
        (output/"matrix.stdout").write_text(run.stdout,encoding="utf-8")
        assert run.stdout.count("PASS ")==12
        report["status"]="PASS";print(run.stdout.strip())
    except Exception as error:
        report["error"]=str(error);raise
    finally:(output/"diagnostics.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")


if __name__=="__main__":main()
