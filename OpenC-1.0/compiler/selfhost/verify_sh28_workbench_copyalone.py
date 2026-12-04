"""Copy one complete EXE to a fresh directory, then run both actual UI suites.

This verifies absence of companion product files. --offline requires scoped
exact-copy outbound isolation, active verification and cleanup evidence.
Python/Pillow are external test machinery and are never product dependencies.
"""
from __future__ import annotations
import argparse
from contextlib import nullcontext
from sh28_offline import offline_copied_executable
from datetime import datetime, timezone
import hashlib
import json
import re
from pathlib import Path
import shutil
import subprocess
import sys
import time
from verify_sh28_workbench_qualification import generated_programs, summarize
from verify_sh28_workbench_metrics import configure_utf8_output

ROOT=Path(__file__).resolve().parents[2]

def require_offline_pass(isolation, executable, identity):
    """Accept only identity-bound helper evidence after verified rule removal."""
    if not isinstance(isolation,dict) or isolation.get("status")!="PASS" or isolation.get("network_isolation_asserted") is not True or isolation.get("cleanup_verified") is not True:
        raise RuntimeError("Offline verification and cleanup did not pass")
    if "error" in isolation or "cleanup_error" in isolation or isolation.get("sha256")!=identity:
        raise RuntimeError("Offline evidence has errors or differs from candidate identity")
    expected=str(Path(executable).resolve()).casefold();rule=None
    if str(isolation.get("program","")).casefold()!=expected:raise RuntimeError("Offline evidence targets a different executable")
    for operation in ("create","verify","remove"):
        row=isolation.get(operation,{});response=row.get("response",{})
        if type(row.get("exit_code")) is not int or row["exit_code"]!=0 or response.get("status")!="PASS" or response.get("operation")!=operation:
            raise RuntimeError("Offline operation lacks passing evidence: "+operation)
        name=response.get("rule_name","")
        if not re.fullmatch(r"OpenC-SH28-Offline-[0-9a-f]{32}",name) or (rule is not None and rule!=name) or str(response.get("program","")).casefold()!=expected:
            raise RuntimeError("Offline operation rule/executable identity differs: "+operation)
        rule=name
        if operation in ("create","verify"):
            active=response.get("evidence",{})
            if active.get("sha256")!=identity or active.get("rule_name")!=rule or str(active.get("program","")).casefold()!=expected:
                raise RuntimeError("Offline active rule evidence differs: "+operation)
    if isolation["remove"]["response"].get("rule_absent_from_active_and_persistent_stores") is not True:
        raise RuntimeError("Offline unique rule absence was not verified in both policy stores")

def main():
    configure_utf8_output()
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable",type=Path,required=True)
    parser.add_argument("--output",type=Path)
    parser.add_argument("--probe-executable",type=Path,help="external native test wrapper for plain REPL/code-page verification")
    parser.add_argument("--offline",action="store_true",help="require exact-copy outbound isolation, verification and cleanup")
    args=parser.parse_args()
    source=args.executable.resolve(strict=True)
    length=source.stat().st_size
    if length>12582912:raise SystemExit("Complete executable exceeds the hard 12 MiB ceiling")
    dest=args.output or ROOT/"build-output/z28/ui"/("copy-"+datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%f"))
    dest=dest.resolve()
    dest.mkdir(parents=True,exist_ok=False)
    executable=dest/"openc.exe"
    shutil.copyfile(source,executable)
    initial_files=sorted(p.name for p in dest.iterdir())
    assert initial_files==["openc.exe"]
    digest=hashlib.sha256(executable.read_bytes()).hexdigest()
    report={"schema":"openc.sh28.copy_alone_ui.v1","status":"FAIL",
            "source_executable":str(source),"copied_executable":str(executable),
            "sha256":digest,"complete_executable_bytes":length,
            "target_10_mib_met":length<=10485760,"hard_12_mib_met":True,
            "initial_files":initial_files,"network_isolation_asserted":False,"checks":[]}
    report["target"]="windows-x86_64"
    report["verifier_sha256"]={name:hashlib.sha256(Path(__file__).with_name(name).read_bytes()).hexdigest()
                               for name in (Path(__file__).name,"verify_sh28_workbench_gui.py","verify_sh28_workbench_tui.py","verify_sh28_workbench_metrics.py","verify_sh28_workbench_qualification.py","verify_sh28_gui_ux.py","verify_sh28_easy_run.py","verify_sh28_windows_integration.py","verify_sh28_clipboard_formats.py")}
    report["plain_repl_codepage_checked"]=False
    if args.probe_executable:
        report["external_probe_sha256"]=hashlib.sha256(args.probe_executable.read_bytes()).hexdigest()
    offline_evidence=dest.with_name(dest.name+"-offline")
    report["offline_required"]=args.offline
    try:
        with (offline_copied_executable(executable,offline_evidence) if args.offline else nullcontext(None)) as isolation:
            report["first_use"] = []
            for interface in ("gui","tui"):
                test=Path(__file__).with_name(f"verify_sh28_workbench_{interface}.py")
                command=[sys.executable,str(test),"--executable",str(executable),"--integration","--source-argument","--projects","--output",str(dest/f"{interface}-evidence")]
                start=time.perf_counter()
                result=subprocess.run(command,cwd=dest,capture_output=True,text=True,encoding="utf-8",errors="strict",timeout=60)
                (dest/f"{interface}.stdout").write_text(result.stdout,encoding="utf-8")
                (dest/f"{interface}.stderr").write_text(result.stderr,encoding="utf-8")
                report["checks"].append({"interface":interface,"command":command,"exit_code":result.returncode,
                                         "elapsed_seconds":round(time.perf_counter()-start,6)})
                metrics=dest/f"{interface}-evidence/ui-metrics.json"
                if metrics.exists():report["checks"][-1]["owned_process_metrics"]=json.loads(metrics.read_text(encoding="utf-8"))
                print(result.stdout.strip(),flush=True)
                if result.returncode:raise RuntimeError(result.stderr or f"{interface} failed")
            if args.probe_executable:
                test=Path(__file__).with_name("verify_sh28_workbench_tui.py")
                command=[sys.executable,str(test),"--executable",str(executable),"--plain-repl","--probe-executable",str(args.probe_executable.resolve(strict=True)),"--output",str(dest/"repl-evidence")]
                start=time.perf_counter();result=subprocess.run(command,cwd=dest,capture_output=True,text=True,encoding="utf-8",errors="strict",timeout=30)
                (dest/"repl.stdout").write_text(result.stdout,encoding="utf-8");(dest/"repl.stderr").write_text(result.stderr,encoding="utf-8")
                report["checks"].append({"interface":"plain-repl","command":command,"exit_code":result.returncode,"elapsed_seconds":round(time.perf_counter()-start,6)})
                print(result.stdout.strip(),flush=True)
                if result.returncode:raise RuntimeError(result.stderr or "plain REPL failed")
                report["plain_repl_codepage_checked"]=True
            report["owned_window_capture"]=str(dest/"gui-evidence/native-window.png")
            # Keep all compiler/program executions inside exact-copy isolation
            # when --offline is requested. The wrapper joins the shared VT model.
            report["product_qualification"]=summarize(report,dest,generated_programs(executable,dest))
            # Shell actions may activate Explorer or the existing Settings
            # window asynchronously. Run them after physical mouse gates so
            # their activation cannot steal the foreground from that test.
            for name in ("gui_ux", "easy_run", "windows_integration"):
                test = Path(__file__).with_name(f"verify_sh28_{name}.py")
                command = [sys.executable,str(test),"--executable",str(executable),"--output",str(dest / ("first-use-" + name))]
                result = subprocess.run(command,cwd=dest,capture_output=True,text=True,encoding="utf-8",errors="strict",timeout=60)
                (dest / (name + ".stdout")).write_text(result.stdout,encoding="utf-8")
                (dest / (name + ".stderr")).write_text(result.stderr,encoding="utf-8")
                report["first_use"].append({"name":name,"exit_code":result.returncode,"command":command})
                if result.returncode:raise RuntimeError(result.stderr or f"first-use {name} failed")
        if args.offline:
            require_offline_pass(isolation,executable,digest)
            report["network_isolation_asserted"]=True
            report["offline"]=isolation
        report["status"]="PASS"
    except (OSError,ValueError,KeyError,subprocess.TimeoutExpired,RuntimeError) as error:
        report["error"]=str(error)
        print(str(error),file=sys.stderr,flush=True)
    finally:
        if args.offline and (offline_evidence/"report.json").exists():
            report["offline"]=json.loads((offline_evidence/"report.json").read_text(encoding="utf-8"))
        (dest/"copy-alone-ui.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({"status":report["status"],"report":str(dest/"copy-alone-ui.json"),"sha256":digest}),flush=True)
    return 0 if report["status"]=="PASS" else 1

if __name__=="__main__":sys.exit(main())
