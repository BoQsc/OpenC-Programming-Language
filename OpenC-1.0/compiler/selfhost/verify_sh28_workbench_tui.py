"""Exercise the real console workbench through Windows ConPTY, not a mock UI."""
from __future__ import annotations
import argparse
import ctypes as C
from ctypes import wintypes as W
from pathlib import Path
import struct
import json
import os
import re
import subprocess
import threading
import time
from verify_sh28_workbench_metrics import OwnedMetrics, configure_utf8_output
from verify_sh28_workbench_gui import read_gui_export as read_closed_export

def saved_source_frame(data):
    """Recognize a fresh successful save, not the notice repeated in its prompt."""
    frames=data.split(b"\x1b[H")[1:]
    for index,frame in enumerate(frames):
        # A following home starts the next render. For the last render, the
        # final cursor-show marks completion; Saved alone can precede Save:.
        if index==len(frames)-1:
            end=frame.find(b"\x1b[?25h")
            if end<0:continue
            frame=frame[:end]
        lines=re.sub(rb'\x1b\[[0-?]*[ -/]*[@-~]',b'',frame).splitlines()
        if len(lines)<2 or not lines[1].startswith(b"File: "):continue
        if lines[1].rstrip().endswith(b"*"):continue
        if b"Saved" in lines and not any(line.startswith(b"Save: ") for line in lines):return True
    return False

def finish_tui(kernel,proc,input_pipe,pty,output_pipe,metrics,diagnostics):
    """Diagnostics must never prevent termination, handle closure or metrics."""
    try:
        diagnostics()
    finally:
        try:
            if kernel.WaitForSingleObject(proc,0)!=0:kernel.TerminateProcess(proc,1)
        finally:
            try:kernel.CloseHandle(input_pipe)
            finally:
                try:kernel.ClosePseudoConsole(pty)
                finally:
                    try:kernel.CloseHandle(output_pipe)
                    finally:
                        try:kernel.CloseHandle(proc)
                        finally:metrics.finish()

def main():
    configure_utf8_output()
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--executable",type=Path,required=True)
    p.add_argument("--integration",action="store_true")
    p.add_argument("--source-argument",action="store_true")
    p.add_argument("--projects",action="store_true")
    p.add_argument("--plain-repl",action="store_true")
    p.add_argument("--probe-executable",type=Path,help="native test wrapper from verify_sh28_workbench_hosts.py")
    p.add_argument("--output",type=Path,help="fresh evidence directory")
    args=p.parse_args()
    exe=args.executable.resolve();dest=args.output.resolve() if args.output else exe.parent/"tui-evidence";dest.mkdir(parents=True,exist_ok=not bool(args.output))
    source=dest/"source-世界.p";source.write_bytes("original 世界\n".encode())
    k=C.WinDLL("kernel32",use_last_error=True)
    k.CreatePipe.argtypes=[C.POINTER(W.HANDLE),C.POINTER(W.HANDLE),C.c_void_p,W.DWORD]
    k.CreatePseudoConsole.argtypes=[W.DWORD,W.HANDLE,W.HANDLE,W.DWORD,C.POINTER(W.HANDLE)];k.CreatePseudoConsole.restype=C.c_long
    k.ResizePseudoConsole.argtypes=[W.HANDLE,W.DWORD];k.ResizePseudoConsole.restype=C.c_long
    k.ClosePseudoConsole.argtypes=[W.HANDLE]
    k.InitializeProcThreadAttributeList.argtypes=[C.c_void_p,W.DWORD,W.DWORD,C.POINTER(C.c_size_t)]
    k.UpdateProcThreadAttribute.argtypes=[C.c_void_p,W.DWORD,C.c_size_t,C.c_void_p,C.c_size_t,C.c_void_p,C.c_void_p]
    k.DeleteProcThreadAttributeList.argtypes=[C.c_void_p]
    k.CreateProcessW.argtypes=[W.LPCWSTR,W.LPWSTR,C.c_void_p,C.c_void_p,W.BOOL,W.DWORD,C.c_void_p,W.LPCWSTR,C.c_void_p,C.c_void_p]
    k.ReadFile.argtypes=[W.HANDLE,C.c_void_p,W.DWORD,C.POINTER(W.DWORD),C.c_void_p]
    k.WriteFile.argtypes=[W.HANDLE,C.c_void_p,W.DWORD,C.POINTER(W.DWORD),C.c_void_p]
    k.CloseHandle.argtypes=[W.HANDLE]
    k.WaitForSingleObject.argtypes=[W.HANDLE,W.DWORD]
    k.GetExitCodeProcess.argtypes=[W.HANDLE,C.POINTER(W.DWORD)]
    k.GetProcessId.argtypes=[W.HANDLE];k.GetProcessId.restype=W.DWORD
    k.TerminateProcess.argtypes=[W.HANDLE,W.UINT]
    ir=W.HANDLE();iw=W.HANDLE();orr=W.HANDLE();ow=W.HANDLE();pty=W.HANDLE()
    assert k.CreatePipe(C.byref(ir),C.byref(iw),None,65536)
    assert k.CreatePipe(C.byref(orr),C.byref(ow),None,65536)
    assert k.CreatePseudoConsole(100|(32<<16),ir,ow,0,C.byref(pty))==0
    size=C.c_size_t();k.InitializeProcThreadAttributeList(None,1,0,C.byref(size))
    attrs=C.create_string_buffer(size.value)
    assert k.InitializeProcThreadAttributeList(attrs,1,0,C.byref(size))
    assert k.UpdateProcThreadAttribute(attrs,0,0x20016,pty,8,None,None)
    si=C.create_string_buffer(112);pi=C.create_string_buffer(24)
    struct.pack_into("<I",si,0,112);struct.pack_into("<I",si,60,0x100)
    struct.pack_into("<Q",si,104,C.addressof(attrs))
    launch=[str(exe),"edit","--tui"]+([str(source)] if args.source_argument else [])
    if args.plain_repl:
        if not args.probe_executable:p.error("--plain-repl requires --probe-executable")
        launch=[str(args.probe_executable.resolve()),"--repl-codepage-probe",str(exe)]
    raw=exe.read_bytes();nt=struct.unpack_from('<I',raw,60)[0]
    shell_host=not args.plain_repl and struct.unpack_from('<H',raw,nt+92)[0]==2
    environment=None;flags=0x80000
    command_line=subprocess.list2cmdline(launch)
    if shell_host:
        system=C.create_unicode_buffer(32768);assert k.GetSystemDirectoryW(system,len(system))
        inherited={name:value for name,value in os.environ.items() if not name.upper().startswith('OPENC_TEST_TUI_')}
        inherited.update(OPENC_TEST_TUI_EXE=str(exe),OPENC_TEST_TUI_SOURCE=str(source))
        environment=C.create_unicode_buffer('\0'.join(name+'='+value for name,value in sorted(inherited.items(),key=lambda item:item[0].upper()))+'\0\0')
        command_line='"'+str(Path(system.value)/'cmd.exe')+'" /d /q /v:off /s /c ""%OPENC_TEST_TUI_EXE%" edit --tui'+(' "%OPENC_TEST_TUI_SOURCE%"' if args.source_argument else '')+'"'
        flags|=0x400
    command=C.create_unicode_buffer(command_line)
    assert k.CreateProcessW(None,command,None,None,False,flags,environment,str(dest),si,pi),C.get_last_error()
    proc,thread=struct.unpack_from("<QQ",pi);k.CloseHandle(thread)
    metrics=OwnedMetrics(k.GetProcessId(W.HANDLE(proc)),dest/"ui-metrics.json")
    if shell_host:
        bootstrap=metrics;candidate=None;deadline=time.monotonic()+10
        try:
            while candidate is None and time.monotonic()<deadline:
                candidate=bootstrap.running_program(exe,set(),require_user_cpu=False)
                if candidate is None:time.sleep(.005)
            assert candidate is not None,'Console shell did not launch the exact GUI-subsystem candidate'
        finally:
            bootstrap.stop_event.set();bootstrap.thread.join(5)
        metrics=OwnedMetrics(candidate['pid'],dest/"ui-metrics.json")
        metrics.report['console_bootstrap']={'pid':bootstrap.pid,'host':'system cmd.exe','candidate_pid':candidate['pid'],'scope':'real terminal-shell launch; metrics root is candidate, not shell'}
        k.CloseHandle(candidate['handle'])
    if args.integration:metrics.report["required_gates"]=["worker","tool_tree","cancellation"]
    k.DeleteProcThreadAttributeList(attrs);k.CloseHandle(ir);k.CloseHandle(ow)
    output=bytearray();lock=threading.Lock()
    def reader():
        data=C.create_string_buffer(8192);count=W.DWORD()
        while k.ReadFile(orr,data,len(data),C.byref(count),None) and count.value:
            with lock:
                output.extend(data.raw[:count.value])
                if len(output)>8*1024*1024: del output[:4*1024*1024]
    read_thread=threading.Thread(target=reader,daemon=True);read_thread.start()
    def send(data):
        raw=data.encode("utf-8") if isinstance(data,str) else data
        count=W.DWORD();assert k.WriteFile(iw,raw,len(raw),C.byref(count),None) and count.value==len(raw)
    def wait(test,what,drain_after_exit=False):
        until=time.monotonic()+5
        while time.monotonic()<until:
            if test():return
            if k.WaitForSingleObject(proc,0)==0 and not drain_after_exit:raise AssertionError(f"TUI exited during {what}")
            time.sleep(.025)
        raise AssertionError(f"Timed out: {what}")
    sync_events=[]
    def save_source(expected,what):
        begin=len(output);send(b"\x13")
        wait(lambda:b"Save: " in output[begin:],what+" save prompt")
        accepted=len(output);send(b"\r")
        def saved():
            transcript=bytes(output[accepted:])
            if b"Save failed; source remains in editor" in transcript:
                raise AssertionError(what+": product reported Save failed")
            return saved_source_frame(transcript)
        # Native saves open with share mode zero. Reading the source while
        # waiting for completion can itself deny that open on Windows.
        wait(saved,what+" save completion")
        wait(lambda:source.read_text(encoding="utf-8")==expected,what)
        sync_events.append({"check":what,"prompt_start":begin,"accept_start":accepted,
                            "completion_end":len(output),"source_checked_after_save":True})
    try:
        if args.plain_repl:
            wait(lambda:b"openc>" in output,"plain REPL prompt")
            send('text.length("π🙂")\r')
            def result_seen():
                clean=re.sub(rb'\x1b\[[0-?]*[ -/]*[@-~]',b'',bytes(output)).replace(b'\r',b'')
                return any(line.strip()==b'2' for line in clean.splitlines())
            wait(result_seen,"actual Unicode scalar length result")
            send(":quit\r");assert k.WaitForSingleObject(proc,5000)==0
            code=W.DWORD();k.GetExitCodeProcess(proc,C.byref(code));assert code.value==0,code.value
            # Process signalling precedes ConPTY's final screen flush. Keep
            # reading the pipe after exit; the marker remains mandatory.
            wait(lambda:b"CP_UNCHANGED input=437 output=850" in output,"unchanged legacy console code pages",drain_after_exit=True)
            print('PASS plain REPL ConPTY: text.length("π🙂") => 2; input CP437/output CP850 unchanged')
            return
        wait(lambda:b"OpenC | F1 Help" in output,"initial VT screen")
        metrics.checkpoint("idle terminal workbench")
        if not args.source_argument:send(b"\x10");send(":open "+str(source)+"\r")
        wait(lambda:b"Opened" in output,"open command")
        send(b"\x01");send("edited e\u0301 世界\r")
        changed="edited e\u0301 世界\n"
        save_source(changed,"Unicode edit/save")
        send(b"\x1a") # undo newline, then save
        save_source(changed[:-1],"undo/save")
        send(b"\x19")
        save_source(changed,"redo/save")
        begin=len(output);send(b"\x06")
        # ConPTY can represent the prompt's final blank as a cursor move.
        wait(lambda:b"Find:" in output[begin:],"Find prompt")
        send("世界\r")
        # Replacing the search selection proves the match location, rather
        # than treating an accepted Find prompt as a search result.
        send("SEARCH")
        save_source("edited e\u0301 SEARCH\n","search-selected Unicode replacement")
        before=len(output);assert k.ResizePseudoConsole(pty,120|(40<<16))==0
        def resized_geometry():
            # ConPTY compresses absolute positioning into CRLF and relative
            # moves. Inspect a complete home-to-divider frame after resize.
            for frame in bytes(output[before:]).split(b"\x1b[H")[1:]:
                if b"Program terminal" not in frame:continue
                head=frame.split(b"Program terminal",1)[0]
                if head.count(b"\n")==24 and b"\x1b[119C" in frame:return True
            return False
        wait(resized_geometry,"resize redraw uses 120 columns and divider row 25")
        if args.integration:
            send(b"\x01");send("i32 main() {return 0;}\r")
            save_source("i32 main() {return 0;}\n","valid selected source save")
            wait(lambda:"i32 main()" in source.read_text(encoding="utf-8"),"valid selected source for worker context")
            def submit(value,completion=True):
                begin=len(output);send(b"\x10");send(value+"\r")
                if completion:wait(lambda:b"completed" in output[begin:],"worker completion: "+value)
            submit("i32 tui_counter=40;");submit("tui_counter+2")
            exported=dest/("session-"+str(time.time_ns())+".p")
            submit(":export "+str(exported))
            export_record={};metrics.report.setdefault("session_exports",[]).append(export_record)
            script=read_closed_export(exported,wait,export_record)
            assert "tui_counter" in script and ":export" not in script and script.rstrip().endswith(";")
            send(b"\x01");send("i32 main() {\r    return true;\r}\r")
            begin=len(output);send(b"\x1b[18~") # F7 build
            wait(lambda:b"Build failed" in output[begin:],"native TUI build diagnostic")
            decoy=dest/"wrong-file-世界.p";decoy.write_text("i32 decoy=73;\n",encoding="utf-8")
            begin=len(output);submit(":open "+str(decoy),completion=False)
            wait(lambda:b"i32 decoy=73" in output[-20000:],"unrelated diagnostic decoy")
            wait(lambda:b"REPL context reset" in output[begin:],"retired worker final stderr frame")
            begin=len(output);send(b"\x1bOS") # F4
            wait(lambda:b"Compiler diagnostic selected" in output[begin:],"diagnostic reopens recorded source")
            assert decoy.read_text(encoding="utf-8")=="i32 decoy=73;\n"
            project=dest/("project-"+str(time.time_ns()))
            submit(":newproject "+str(project),completion=False)
            wait(lambda:(project/"main.p").exists(),"embedded template project creation")
            # Let the completed new/open command settle before the edit stream.
            wait(lambda:b"Hello from OpenC" in output[-20000:],"new project in source editor")
            send(b"\x01");send('import system.io;\ri32 main() {io.println("TUI-RUN");while true {}return 0;}\r')
            cancellation_deadline=time.monotonic()+45;seen_programs=set()
            program_exe=project/"main.p.exe";metrics.program_names.add(program_exe.name.lower())
            metrics.report["required_gates"].append("generated_program")
            for sample in range(20):
                assert time.monotonic()<cancellation_deadline,"TUI cancellation workload exceeded 45 seconds"
                begin=len(output);send(b"\x1b[15~") # new F5 build/run
                wait(lambda:b"Program terminal active" in output[begin:],"native build/run "+str(sample))
                target=None
                def new_program():
                    nonlocal target
                    target=metrics.running_program(program_exe,seen_programs)
                    return target is not None
                wait(new_program,"new owned running program for TUI cancellation "+str(sample))
                metrics.checkpoint("running TUI cancellation program "+str(sample))
                try:
                    begin=len(output)
                    with metrics.cancellation(target,sample):
                        send(b"\x1b[19~") # F8
                        wait(lambda:metrics.kernel.WaitForSingleObject(target["handle"],0)==0 and b"Stopped" in output[begin:],"owned native program cancellation "+str(sample))
                finally:metrics.kernel.CloseHandle(target["handle"])
            if args.projects:
                base=dest/("multi-"+str(time.time_ns()));project_a=base/"a";project_b=base/"b"
                (project_a/"src").mkdir(parents=True);project_b.mkdir()
                for directory,subfolder,value in ((project_a,"src/",42),(project_b,"",7)):
                    (directory/(subfolder+"main.p")).write_text('import system.io;\nimport project.math;\ni32 main() {io.print("MULTI:");io.println(math.answer());return 0;}\n',encoding="utf-8")
                    (directory/"math.p").write_text(f'export i32 answer() {{return {value};}}\n',encoding="utf-8")
                    manifest={"name":"multi-tui","edition":"OpenC 1.0","profile":"standard","target":"windows-x86_64","modules":{"project.math":["math.p"],"project.main":[subfolder+"main.p"]}}
                    (directory/"openc.project.json").write_text(json.dumps(manifest),encoding="utf-8")
                submit(":browse "+str(project_a),completion=False);submit(":open "+str(project_a/"src/main.p"),completion=False)
                begin=len(output);send(b"\x1b[15~");wait(lambda:b"MULTI:42" in output[begin:],"selected-root multi-module build/run")
                submit("import project.math; math.answer()");submit("i32 context_sticky=99;")
                begin=len(output);submit(":open "+str(project_b/"main.p"),completion=False)
                wait(lambda:b"REPL context reset" in output[begin:],"explicit project session reset")
                submit("import project.math; math.answer()")
                begin=len(output);send(b"\x1b[15~");wait(lambda:b"MULTI:7" in output[begin:],"adjacent manifest takes precedence")
                begin=len(output);submit("context_sticky",completion=False)
                wait(lambda:b"Cell failed" in output[begin:] or b"Session worker exited" in output[begin:],"old project binding was not reused")
                (project_b/"math.p").write_text("export i32 answer() {return true;}\n",encoding="utf-8")
                begin=len(output);send(b"\x1b[18~")
                wait(lambda:b"Build failed" in output[begin:],"project dependency diagnostic")
                begin=len(output);send(b"\x1bOS")
                wait(lambda:b"Compiler diagnostic selected" in output[begin:] and b"export i32 answer()" in output[begin:],"numeric dependency diagnostic opens actual source")
                manifest_path=project_b/"openc.project.json"
                manifest_path.write_text(manifest_path.read_text(encoding="utf-8")+"\n",encoding="utf-8")
                begin=len(output);send(b"\x1bOS")
                wait(lambda:b"Project manifest changed" in output[begin:],"stale project snapshot refused")
        send(b"\x11")
        assert k.WaitForSingleObject(proc,5000)==0
        code=W.DWORD();k.GetExitCodeProcess(proc,C.byref(code));assert code.value==0,code.value
        with lock:(dest/"terminal-output.bin").write_bytes(output)
        print("PASS terminal TUI: combining/CJK edit, undo/redo/search/save, resize, clean close")
        if args.integration:print("PASS terminal integration: persistent worker, normalized export, project creation, native build/run/cancel")
        if args.projects:print("PASS project TUI: selected-root/adjacent manifests, multi-module build/import, explicit context reset")
    except BaseException as error:
        metrics.report["primary_error"]={"type":type(error).__name__,"message":str(error)}
        raise
    finally:
        def diagnostics():
            with lock:(dest/"terminal-output.bin").write_bytes(output)
            (dest/"input-sync.json").write_text(json.dumps({"saves":sync_events,"timeout_seconds":5},indent=2)+"\n",encoding="utf-8")
            print("Saved source:",repr(source.read_text(encoding="utf-8")))
        finish_tui(k,proc,iw,pty,orr,metrics,diagnostics)

if __name__=="__main__":main()
