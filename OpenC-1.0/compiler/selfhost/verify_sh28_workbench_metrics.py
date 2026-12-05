"""Observe only a verifier-owned UI process and its descendants on Windows.

Sampling is evidence, not a hard Job limit. Native component compilation uses
the separate pre-resume 256 MiB private / 64 MiB working-set build guard.
"""
from __future__ import annotations

import ctypes as C
from contextlib import contextmanager
from ctypes import wintypes as W
import json
import math
from pathlib import Path
import sys
import threading
import time

from windows_process_measure import _process_memory


def configure_utf8_output():
    """Keep verifier logs lossless without changing product console code pages."""
    for stream in (sys.stdout, sys.stderr):
        reconfigure = getattr(stream, "reconfigure", None)
        if reconfigure is not None:
            reconfigure(encoding="utf-8", errors="strict")


class Entry(C.Structure):
    _fields_ = [("size", W.DWORD), ("usage", W.DWORD), ("pid", W.DWORD),
                ("heap", C.c_size_t), ("module", W.DWORD), ("threads", W.DWORD),
                ("parent", W.DWORD), ("priority", W.LONG), ("flags", W.DWORD),
                ("name", W.WCHAR * 260)]


def owned_lineage(root, expected_creation, parents, creation_of):
    if creation_of(root) != expected_creation:
        return {}
    owned = {root: expected_creation}
    examined = {root}
    while True:
        children = {pid for pid, parent in parents.items() if parent in owned and pid not in examined}
        if not children:
            return owned
        for pid in children:
            examined.add(pid)
            creation = creation_of(pid)
            if creation is not None and creation >= owned[parents[pid]]:
                owned[pid] = creation


class OwnedMetrics:
    def __init__(self, pid: int, output: Path):
        self.pid, self.output = pid, output
        self.kernel = C.WinDLL("kernel32", use_last_error=True)
        k = self.kernel
        k.CreateToolhelp32Snapshot.argtypes = [W.DWORD, W.DWORD]
        k.CreateToolhelp32Snapshot.restype = W.HANDLE
        k.Process32FirstW.argtypes = [W.HANDLE, C.POINTER(Entry)]
        k.Process32NextW.argtypes = [W.HANDLE, C.POINTER(Entry)]
        k.OpenProcess.argtypes = [W.DWORD, W.BOOL, W.DWORD]
        k.OpenProcess.restype = W.HANDLE
        k.CloseHandle.argtypes = [W.HANDLE]
        k.GetExitCodeProcess.argtypes=[W.HANDLE,C.POINTER(W.DWORD)]
        k.GetProcessTimes.argtypes=[W.HANDLE,C.POINTER(W.FILETIME),C.POINTER(W.FILETIME),C.POINTER(W.FILETIME),C.POINTER(W.FILETIME)]
        k.QueryFullProcessImageNameW.argtypes=[W.HANDLE,W.DWORD,W.LPWSTR,C.POINTER(W.DWORD)]
        k.WaitForSingleObject.argtypes=[W.HANDLE,W.DWORD]
        self.root_creation = self._creation(pid)
        if self.root_creation is None:
            raise RuntimeError('Cannot establish owned UI process identity')
        self.report = {"schema": "openc.sh28.owned_ui_metrics.v1", "root_pid": pid,
                       "measurement": "descendant snapshots at 20ms intervals; includes console hosts when owned ancestry identifies them",
                       "hard_enforcement": False, "samples": 0, "root_samples":0,"root_peak_private_bytes": 0,
                       "root_peak_working_set_bytes": 0, "tree_peak_private_bytes": 0,
                       "tree_peak_working_set_bytes": 0, "checkpoints": [], "actions": [], "errors": []}
        self.report['root_creation_filetime'] = self.root_creation
        self.report['ancestry_validation'] = 'creation-ordered parent chains plus handle identity revalidation; PID reuse does not adopt older orphan processes'
        self.program_names=set()
        self.report.update(worker_peak_private_bytes=0,generated_program_peak_private_bytes=0,worker_samples=0,generated_program_samples=0,latency={},required_gates=[],process_peaks={},cancellation_runs=[])
        self.lock = threading.Lock()
        self.stop_event = threading.Event()
        self.thread = threading.Thread(target=self._loop, daemon=True)
        self.thread.start()

    def _handle_creation(self, handle):
        creation=W.FILETIME();exit_time=W.FILETIME();kernel=W.FILETIME();user=W.FILETIME()
        if not self.kernel.GetProcessTimes(handle,C.byref(creation),C.byref(exit_time),C.byref(kernel),C.byref(user)):
            return None
        return (creation.dwHighDateTime<<32)|creation.dwLowDateTime

    def _creation(self, pid):
        handle=self.kernel.OpenProcess(0x1000,False,pid)
        if not handle:
            return None
        try:
            return self._handle_creation(handle)
        finally:
            self.kernel.CloseHandle(handle)

    def _inventory(self):
        k = self.kernel
        snapshot = k.CreateToolhelp32Snapshot(2, 0)
        if snapshot in (None, C.c_void_p(-1).value):
            raise C.WinError(C.get_last_error())
        parents = {};names={}
        try:
            entry = Entry(); entry.size = C.sizeof(entry)
            available = k.Process32FirstW(snapshot, C.byref(entry))
            while available:
                parents[entry.pid] = entry.parent
                names[entry.pid] = entry.name.lower()
                available = k.Process32NextW(snapshot, C.byref(entry))
        finally:
            k.CloseHandle(snapshot)
        identities = owned_lineage(self.pid,self.root_creation,parents,self._creation)
        return set(identities),names,identities

    def _sample(self):
        k=self.kernel;owned,names,identities=self._inventory()
        private = working = 0
        root = None
        workers=[];programs=[]
        for pid in owned:
            handle = k.OpenProcess(0x410, False, pid)
            if not handle: continue  # process can exit between enumeration and open
            try:
                if self._handle_creation(handle) != identities[pid]:
                    continue
                counters = _process_memory(handle)
                private += int(counters.PrivateUsage)
                working += int(counters.WorkingSetSize)
                if pid!=self.pid and names.get(pid) not in ("conhost.exe","openconsole.exe"):
                    peak=int(counters.PeakPagefileUsage)
                    if names.get(pid)==names.get(self.pid):workers.append(peak)
                    if names.get(pid) in self.program_names:programs.append(peak)
                    with self.lock:
                        old=self.report["process_peaks"].get(str(pid),{})
                        self.report["process_peaks"][str(pid)]={"name":names.get(pid),"peak_private_bytes":max(peak,old.get("peak_private_bytes",0))}
                if pid == self.pid:
                    root = {"private_bytes": int(counters.PrivateUsage),
                            "working_set_bytes": int(counters.WorkingSetSize),
                            "peak_private_bytes": int(counters.PeakPagefileUsage),
                            "peak_working_set_bytes": int(counters.PeakWorkingSetSize)}
            finally:
                k.CloseHandle(handle)
        with self.lock:
            r = self.report; r["samples"] += 1
            r["tree_peak_private_bytes"] = max(r["tree_peak_private_bytes"], private)
            r["tree_peak_working_set_bytes"] = max(r["tree_peak_working_set_bytes"], working)
            if workers:
                r["worker_samples"]+=len(workers);r["worker_peak_private_bytes"]=max(r["worker_peak_private_bytes"],*workers)
            if programs:
                r["generated_program_samples"]+=len(programs);r["generated_program_peak_private_bytes"]=max(r["generated_program_peak_private_bytes"],*programs)
            if root:
                r["root_samples"] += 1
                r["root_peak_private_bytes"] = max(r["root_peak_private_bytes"], root["peak_private_bytes"])
                r["root_peak_working_set_bytes"] = max(r["root_peak_working_set_bytes"], root["peak_working_set_bytes"])
        return root

    def _loop(self):
        while not self.stop_event.is_set():
            try: self._sample()
            except Exception as error:
                with self.lock: self.report["errors"].append(str(error))
            self.stop_event.wait(.02)

    def checkpoint(self, name):
        root = self._sample()
        with self.lock: self.report["checkpoints"].append({"name": name, "root": root})

    def running_program(self, executable, seen):
        """Return a handle and creation identity only for a new live owned EXE."""
        owned,names,identities=self._inventory();k=self.kernel
        expected=str(Path(executable).resolve()).casefold()
        for pid in owned-{self.pid}:
            if names.get(pid)!=Path(executable).name.lower():continue
            handle=k.OpenProcess(0x100000|0x1410,False,pid)
            if not handle:continue
            keep=False
            try:
                image=C.create_unicode_buffer(32768);size=W.DWORD(len(image))
                if not k.QueryFullProcessImageNameW(handle,0,image,C.byref(size)) or image.value.casefold()!=expected:continue
                creation=W.FILETIME();exit_time=W.FILETIME();kernel=W.FILETIME();user=W.FILETIME()
                assert k.GetProcessTimes(handle,C.byref(creation),C.byref(exit_time),C.byref(kernel),C.byref(user))
                user_cpu=(user.dwHighDateTime<<32)|user.dwLowDateTime
                if user_cpu==0:continue  # require observed execution of the busy-loop workload
                identity=(pid,(creation.dwHighDateTime<<32)|creation.dwLowDateTime)
                if identity[1]!=identities[pid]:continue
                code=W.DWORD();assert k.GetExitCodeProcess(handle,C.byref(code))
                if identity in seen or code.value!=259 or k.WaitForSingleObject(handle,0)!=258:continue
                seen.add(identity);keep=True
                return {"pid":pid,"creation_filetime":identity[1],"image":image.value,"verified_running":True,"user_cpu_before_cancel_100ns":user_cpu,"handle":handle}
            finally:
                if not keep:k.CloseHandle(handle)
        return None

    @contextmanager
    def cancellation(self, target, sample):
        """Keep every attempted cancellation, including timeouts and bad exits."""
        row={key:value for key,value in target.items() if key!="handle"}
        row.update(sample=sample,status="FAIL",verified_terminated=False,exit_code=None)
        self.report["cancellation_runs"].append(row)
        started=time.monotonic()
        try:
            yield
            row["verified_terminated"]=self.kernel.WaitForSingleObject(target["handle"],0)==0
            assert row["verified_terminated"],"cancelled program has not terminated"
            code=W.DWORD();assert self.kernel.GetExitCodeProcess(target["handle"],C.byref(code))
            row["exit_code"]=code.value
            assert code.value==130,(target["pid"],code.value)
            row["status"]="PASS"
        except BaseException as error:
            row["error"]=str(error)
            raise
        finally:
            # A missing UI acknowledgement may coincide with process exit;
            # retain both observations without changing the failed verdict.
            row["verified_terminated"]=self.kernel.WaitForSingleObject(target["handle"],0)==0
            code=W.DWORD()
            if self.kernel.GetExitCodeProcess(target["handle"],C.byref(code)):
                row["exit_code"]=code.value
            row["elapsed_seconds"]=self.action("native program cancellation acknowledgement",started,.250,"cancellation",percentile=95)

    def action(self, name, started, limit=None, gate=None,percentile=100):
        elapsed=time.monotonic()-started
        with self.lock: self.report["actions"].append({"name": name, "elapsed_seconds": elapsed})
        if gate:self.latency(gate,[elapsed],limit,percentile=percentile)
        return elapsed

    def latency(self,name,values,limit,percentile=95):
        old=self.report["latency"].get(name,{"samples_seconds":[]})
        samples=old["samples_seconds"]+values;ordered=sorted(samples)
        observed=ordered[max(0,math.ceil(len(ordered)*percentile/100)-1)]
        minimum={"cancellation":20,"keypress":100,"warm_evaluation":64}.get(name,1)
        self.report["latency"][name]={"samples_seconds":samples,"sample_count":len(samples),"minimum_samples":minimum,"percentile":percentile,"observed_seconds":observed,"maximum_seconds":max(samples),"limit_seconds":limit,"pass":observed<=limit and len(samples)>=minimum}

    def finish(self):
        self.stop_event.set(); self.thread.join(timeout=3)
        r = self.report
        idle=[x["root"]["private_bytes"] for x in r["checkpoints"] if x["name"].startswith("idle") and x["root"]]
        r["gates"]={"idle_gui":bool(idle) and max(idle)<=64*1024**2,
            "worker":r["worker_samples"]>0 and r["worker_peak_private_bytes"]<=128*1024**2,
            "tool_tree":r["root_samples"]>0 and r["tree_peak_private_bytes"]<=512*1024**2,
            "generated_program":r["generated_program_samples"]>0 and r["generated_program_peak_private_bytes"]<=128*1024**2}
        r["gates"].update({name:item["pass"] for name,item in r["latency"].items()})
        if "cancellation" in r["required_gates"]:
            runs=r["cancellation_runs"];latency=r["latency"].get("cancellation",{})
            identities={(item["pid"],item["creation_filetime"]) for item in runs}
            r["cancellation_workload_verified"]=(len(runs)>=20 and len(identities)==len(runs) and
                len(runs)==latency.get("sample_count") and
                all(item.get("status")=="PASS" and item.get("user_cpu_before_cancel_100ns",0)>0 and item.get("verified_running") is True and item.get("verified_terminated") is True and item.get("exit_code")==130 for item in runs) and
                [item["elapsed_seconds"] for item in runs]==latency.get("samples_seconds"))
            r["gates"]["cancellation"]=r["gates"].get("cancellation",False) and r["cancellation_workload_verified"]
        r["observed_under_plan_hypotheses"] = (r["root_samples"]>0 and not r["errors"] and r["root_peak_private_bytes"]<=64*1024**2 and r["tree_peak_private_bytes"]<=512*1024**2)
        r["status"]="PASS" if r["observed_under_plan_hypotheses"] and all(r["gates"].get(k,False) for k in r["required_gates"]) else "FAIL"
        self.output.write_text(json.dumps(r, indent=2) + "\n", encoding="utf-8")
        if r["errors"]: raise AssertionError("UI memory observation failed: " + str(r["errors"]))
        if not r["observed_under_plan_hypotheses"]: raise AssertionError("UI exceeded plan's parent/tree RAM hypotheses")
        if r["status"]!="PASS":raise AssertionError("UI gates failed: "+str({k:r["gates"].get(k) for k in r["required_gates"] if not r["gates"].get(k,False)}))
