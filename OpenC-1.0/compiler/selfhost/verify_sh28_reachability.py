"""Check shared AST reachability, profile severity and original byte spans."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

RULE = "OPENC-STMT-UNREACHABLE-001"
CASES = [
 ("switch-default-terminates", 'i32 main(){i32 n=1;switch n{case 1{return 2;}default{return 3;}}return 4;}', "return 4;", False, ""),
 ("switch-enum-terminates", 'enum E{a,b}i32 main(){E e=E.a;switch e{case E.a{return 2;}case E.b{return 3;}}return 4;}', "return 4;", False, ""),
 ("switch-bool-terminates", 'i32 main(){bool b=true;switch b{case true{return 2;}case false{return 3;}}return 4;}', "return 4;", False, ""),
 ("switch-break-can-finish", 'i32 main(){i32 n=1;switch n{case 1{break;}default{return 3;}}return 4;}', None, False, ""),
 ("switch-continue-exits-body", 'i32 main(){while false{switch true{case true{continue;}case false{return 3;}}i32 dead=1;}return 0;}', "i32 dead=1;", False, ""),
 ("after-return", 'import system.io;i32 main(){io.print("effect;");return 0;i32 dead=1;}', "i32 dead=1;", False, "effect;"),
 ("both-if-branches", 'i32 main(){if true{return 1;}else{return 2;}return 3;}', "return 3;", False, ""),
 ("else-if", 'i32 main(){if true{return 1;}else if false{return 2;}else{return 3;}return 4;}', "return 4;", False, ""),
 ("after-break", 'i32 main(){while true{break;i32 dead=1;}return 0;}', "i32 dead=1;", False, ""),
 ("after-continue", 'i32 main(){while false{continue;i32 dead=1;}return 0;}', "i32 dead=1;", False, ""),
 ("utf8-span", 'i32 main(){/*世界🙂*/return 0;i32 dead=1;}', "i32 dead=1;", False, ""),
 ("comment-is-not-control-flow", 'i32 main(){/*return 0;*/i32 a=1;return a;}', None, False, ""),
 ("string-is-not-control-flow", 'i32 main(){text a="return 0; i32 dead=1;";return 0;}', None, False, ""),
 ("loop-may-finish", 'i32 main(){while false{break;}return 2;}', None, False, ""),
 ("unreachable-is-type-checked", 'i32 main(){return 0;i32 dead=true;}', "i32 dead=true;", True, ""),
]

def run(argv, folder):
 p=subprocess.run([str(x) for x in argv],cwd=folder,capture_output=True,timeout=30)
 return {"exit":p.returncode,"stdout":p.stdout.decode("utf-8","replace"),"stderr":p.stderr.decode("utf-8","replace")}

def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument("--compiler",type=Path,required=True)
 parser.add_argument("--output",type=Path,required=True)
 args=parser.parse_args();compiler=args.compiler.resolve(strict=True)
 identity=hashlib.sha256(compiler.read_bytes()).hexdigest()
 output=args.output.resolve();output.mkdir(parents=True,exist_ok=False)
 rows=[]
 for name,source,dead,invalid,printed in CASES:
  for profile in ("standard","critical"):
   folder=output/(name+"-"+profile);folder.mkdir();path=folder/"main.p"
   path.write_text(source+"\n",encoding="utf-8")
   project=folder/"openc.project.json"
   project.write_text(json.dumps({"name":"reachability","version":"1.0.0","edition":"OpenC 1.0","target":"windows-x86_64","profile":profile,"modules":{"example":["main.p"]}}),encoding="utf-8")
   executable=folder/"program.exe"
   native=run([compiler,"build","--project="+str(project),"--output="+str(executable),"--no-cache"],folder)
   artifact=run([executable],folder) if native["exit"]==0 else None
   path.write_text(source+"\nmain();\n",encoding="utf-8")
   vm=run([compiler,"script",path],folder)
   reject=invalid or (dead is not None and profile=="critical")
   checks={"same_acceptance":(native["exit"]!=0)==reject and (vm["exit"]!=0)==reject,
    "no_compile_stdout_on_success":bool(native["exit"]) or native["stdout"]=="",
    "no_effect_before_rejection":vm["stdout"]==("" if reject else printed),
    "native_program_effects":artifact is None or artifact["stdout"]==printed,
    "native_rule":(RULE in (native["stdout"]+native["stderr"]))==(dead is not None),
    "vm_rule":(RULE in vm["stderr"])==(dead is not None)}
   if dead is not None:
    start=source.encode().index(dead.encode());length=len(dead.encode())
    checks["native_original_span"]=(f" 0 {start} {length}" in native["stdout"] if profile=="critical" else f"byte={start} length={length}" in native["stderr"])
    checks["vm_original_span"]=f"byte={start} length={length}" in vm["stderr"]
    if profile=="standard":
     checks["warning_severity"]="warning["+RULE+"]" in native["stderr"] and "warning["+RULE+"]" in vm["stderr"]
   rows.append({"case":name,"profile":profile,"source_sha256":hashlib.sha256(source.encode()).hexdigest(),"checks":checks,"passed":all(checks.values()),"native_build":native,"native_program":artifact,"vm":vm})
   print("PASS" if all(checks.values()) else "FAIL",name,profile,flush=True)
 unchanged=hashlib.sha256(compiler.read_bytes()).hexdigest()==identity
 passed=unchanged and all(row["passed"] for row in rows)
 report={"schema":"openc.sh28.reachability.v1","status":"PASS" if passed else "FAIL","compiler_sha256":identity,"compiler_unchanged":unchanged,"cases":rows}
 (output/"report.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
 return 0 if passed else 1

if __name__=="__main__":raise SystemExit(main())
