"""Execute switch dispatch and transfer contracts through Native and VM."""
from __future__ import annotations
import argparse,hashlib,json,subprocess
from pathlib import Path

CASES=[
 ("first-case",'i32 n=1;switch n{case 1{return 11;}default{return 22;}}return 33;',11,""),
 ("default-no-match",'i32 n=2;switch n{case 1{return 11;}default{return 22;}}return 33;',22,""),
 ("middle-default-match",'i32 n=2;switch n{case 1{return 11;}default{return 22;}case 2{return 33;}}return 44;',33,""),
 ("first-default-match",'i32 n=2;switch n{default{return 22;}case 2{return 33;}}return 44;',33,""),
 ("last-case",'i32 n=3;switch n{case 1{return 11;}case 3{return 33;}default{return 22;}}return 44;',33,""),
 ("no-match-no-default",'i32 n=3;switch n{case 1{return 11;}case 2{return 22;}}return 44;',44,""),
 ("default-only",'switch 3{default{return 22;}}return 44;',22,""),
 ("subject-once",'switch subject(){case 2{return 33;}default{return 22;}}return 44;',33,"subject;"),
 ("no-fallthrough",'i32 n=0;switch 1{case 1{n=11;}case 2{n=22;}default{n=33;}}return n;',11,""),
 ("nested-break",'i32 n=0;switch 1{case 1{switch 2{case 2{n=11;break;}default{n=22;}}n=n+1;break;}default{n=33;}}return n;',12,""),
 ("loop-continue",'i32 i=0;i32 n=0;while i<3{i=i+1;switch i{case 2{continue;}default{n=n+1;}}n=n+10;}return n;',22,""),
 ("loop-break-vs-switch",'i32 i=0;i32 n=0;while i<3{i=i+1;switch i{case 2{break;}default{n=n+1;}}n=n+10;}return n;',32,""),
]
PREFIX='import system.io;i32 subject(){io.print("subject;");return 2;}\n'

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("--compiler",type=Path,required=True);parser.add_argument("--output",type=Path,required=True)
 args=parser.parse_args();compiler=args.compiler.resolve(strict=True);identity=hashlib.sha256(compiler.read_bytes()).hexdigest()
 output=args.output.resolve();output.mkdir(parents=True,exist_ok=False);rows=[]
 for name,body,expected,printed in CASES:
  folder=output/name;folder.mkdir();path=folder/"main.p";source=PREFIX+'i32 main(){'+body+'}\n';path.write_text(source,encoding="utf-8");exe=folder/"program.exe"
  build=subprocess.run([str(compiler),"build",str(path),"--output="+str(exe),"--no-cache"],capture_output=True,timeout=30)
  row={"case":name,"source_sha256":hashlib.sha256(source.encode()).hexdigest(),"build_exit":build.returncode,"passed":False}
  if build.returncode==0:
   native=subprocess.run([str(exe)],cwd=folder,capture_output=True,timeout=10)
   script=folder/"script.p";script.write_text(source+'io.print("RESULT=");io.print(main());',encoding="utf-8")
   vm=subprocess.run([str(compiler),"script",str(script)],cwd=folder,capture_output=True,timeout=10)
   # Warnings are expected for source following an exhaustive return; they
   # cannot change exit status, program stdout or selected-case effects.
   row["native"]={"exit":native.returncode,"stdout":native.stdout.decode(),"stderr":native.stderr.decode()}
   row["vm"]={"exit":vm.returncode,"stdout":vm.stdout.decode(),"stderr":vm.stderr.decode()}
   row["passed"]=native.returncode==expected and native.stdout==printed.encode() and not native.stderr and vm.returncode==0 and vm.stdout==("RESULT="+printed+str(expected)).encode() and all(not line or line.startswith("warning[OPENC-STMT-UNREACHABLE-001]") for line in vm.stderr.decode().splitlines())
  else:row["build_stdout"]=build.stdout.decode();row["build_stderr"]=build.stderr.decode()
  rows.append(row);print("PASS" if row["passed"] else "FAIL",name,flush=True)
 unchanged=hashlib.sha256(compiler.read_bytes()).hexdigest()==identity
 passed=unchanged and all(x["passed"] for x in rows)
 (output/"report.json").write_text(json.dumps({"schema":"openc.sh28.switch.v1","status":"PASS" if passed else "FAIL","compiler_sha256":identity,"compiler_unchanged":unchanged,"cases":rows},indent=2)+"\n")
 return 0 if passed else 1
if __name__=="__main__":raise SystemExit(main())
