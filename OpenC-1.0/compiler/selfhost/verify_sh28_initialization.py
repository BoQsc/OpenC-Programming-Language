"""Check continuing-path definite initialization in Native and script modes."""
from __future__ import annotations
import argparse,hashlib,json,subprocess
from pathlib import Path
from verify_sh28_core_differential import expected_warnings_only

CASES = [('return-else-init', 'i32 f(bool b){i32 n;if b{return 7;}else{n=11;}return n;}i32 main(){return f(true)+f(false);}', 18), ('init-else-return', 'i32 f(bool b){i32 n;if b{n=11;}else{return 7;}return n;}i32 main(){return f(true)+f(false);}', 18), ('both-init', 'i32 f(bool b){i32 n;if b{n=11;}else{n=7;}return n;}i32 main(){return f(true)+f(false);}', 18), ('one-init-reject', 'i32 f(bool b){i32 n;if b{n=11;}return n;}i32 main(){return f(false);}', None), ('double-one-arm-reject', 'i32 f(bool b){i32 n;if b{n=1;n=2;}return n;}i32 main(){return f(false);}', None), ('unreachable-uninit', 'i32 main(){i32 n;return 3;return n;}', 3), ('while-zero-reject', 'i32 main(){i32 n;while false{n=3;}return n;}', None), ('switch-exhaustive', 'enum E{a,b}i32 f(E e){i32 n;switch e{case E.a{n=7;}case E.b{n=11;}}return n;}i32 main(){return f(E.a)+f(E.b);}', 18), ('switch-default', 'i32 f(i32 v){i32 n;switch v{case 0{n=7;}default{n=11;}}return n;}i32 main(){return f(0)+f(1);}', 18), ('switch-not-exhaustive', 'i32 f(i32 v){i32 n;switch v{case 0{n=7;}}return n;}i32 main(){return f(1);}', None), ('switch-return-arm', 'i32 f(i32 v){i32 n;switch v{case 0{return 7;}default{n=11;}}return n;}i32 main(){return f(0)+f(1);}', 18), ('else-if-init', 'i32 f(i32 v){i32 n;if v==1{return 7;}else if v==2{n=11;}else{n=13;}return n;}i32 main(){return f(1)+f(2)+f(3);}', 31)]

def warning_only(data):
 return expected_warnings_only(data,(b"OPENC-STMT-UNREACHABLE-001",))

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("--compiler",type=Path,required=True);parser.add_argument("--output",type=Path,required=True)
 args=parser.parse_args();compiler=args.compiler.resolve(strict=True);identity=hashlib.sha256(compiler.read_bytes()).hexdigest()
 output=args.output.resolve();output.mkdir(parents=True,exist_ok=False);rows=[]
 for name,source,expected in CASES:
  folder=output/name;folder.mkdir();path=folder/"main.p"
  # No trailing newline: source-unit and sole-function spans coincide. The
  # function resolver must select a function, not source_unit's kind zero.
  path.write_text(source,encoding="utf-8");exe=folder/"program.exe"
  native=subprocess.run([str(compiler),"build",str(path),"--output="+str(exe),"--no-cache"],capture_output=True,timeout=30,creationflags=subprocess.CREATE_NO_WINDOW)
  script=folder/"script.p";script.write_text('import system.io;'+source+'\nio.print("RESULT=");io.print(main());',encoding="utf-8")
  vm=subprocess.run([str(compiler),"script",str(script)],capture_output=True,timeout=30,creationflags=subprocess.CREATE_NO_WINDOW)
  row={"case":name,"source_sha256":hashlib.sha256(source.encode()).hexdigest(),"expected":expected,"passed":False,
   "native_build":{"exit":native.returncode,"stdout":native.stdout.decode(),"stderr":native.stderr.decode()},
   "vm":{"exit":vm.returncode,"stdout":vm.stdout.decode(),"stderr":vm.stderr.decode()}}
  if expected is None:
   row["passed"]=native.returncode!=0 and vm.returncode!=0 and b"OPENC-SAFE-INIT-001" in native.stdout+native.stderr and b"OPENC-SAFE-INIT-001" in vm.stderr and not vm.stdout
  elif native.returncode==0:
   program=subprocess.run([str(exe)],cwd=folder,capture_output=True,timeout=10,creationflags=subprocess.CREATE_NO_WINDOW)
   row["native_program"]={"exit":program.returncode,"stdout":program.stdout.decode(),"stderr":program.stderr.decode()}
   row["compiler_warnings_only"]={"native":warning_only(native.stderr),"vm":warning_only(vm.stderr)}
   row["passed"]=not native.stdout and all(row["compiler_warnings_only"].values()) and program.returncode==expected and not program.stdout and not program.stderr and vm.returncode==0 and vm.stdout==("RESULT="+str(expected)).encode()
  rows.append(row);print("PASS" if row["passed"] else "FAIL",name,flush=True)
 unchanged=hashlib.sha256(compiler.read_bytes()).hexdigest()==identity;passed=unchanged and all(x["passed"] for x in rows)
 (output/"report.json").write_text(json.dumps({"schema":"openc.sh28.initialization.v1","status":"PASS" if passed else "FAIL","compiler_sha256":identity,"compiler_unchanged":unchanged,"cases":rows},indent=2)+"\n")
 return 0 if passed else 1
if __name__=="__main__":raise SystemExit(main())
