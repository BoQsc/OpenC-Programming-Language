"""Message-driven GUI UX regression; never activates windows or moves the pointer."""
from __future__ import annotations

import argparse
import ctypes as C
from ctypes import wintypes as W
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time

from verify_sh28_workbench_metrics import configure_utf8_output


def main():
    configure_utf8_output()
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    exe=args.executable.resolve(strict=True);dest=args.output.resolve();dest.mkdir(parents=True)
    report={"status":"FAIL","executable":str(exe),"sha256":hashlib.sha256(exe.read_bytes()).hexdigest(),
            "input":"owned control messages only; SW_SHOWNOACTIVATE startup",
            "foreground_activation_calls":False,"cursor_calls":False,"checks":{}}
    user=C.WinDLL("user32",use_last_error=True)
    callback=C.WINFUNCTYPE(W.BOOL,W.HWND,W.LPARAM)
    user.EnumWindows.argtypes=[callback,W.LPARAM]
    user.GetWindowThreadProcessId.argtypes=[W.HWND,C.POINTER(W.DWORD)]
    user.GetClassNameW.argtypes=[W.HWND,W.LPWSTR,C.c_int]
    user.GetDlgItem.argtypes=[W.HWND,C.c_int];user.GetDlgItem.restype=W.HWND
    user.SendMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM];user.SendMessageW.restype=W.LPARAM
    user.PostMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM]
    user.GetWindowRect.argtypes=[W.HWND,C.POINTER(W.RECT)]
    user.MoveWindow.argtypes=[W.HWND,C.c_int,C.c_int,C.c_int,C.c_int,W.BOOL]
    user.IsWindowVisible.argtypes=[W.HWND]
    startup=subprocess.STARTUPINFO();startup.dwFlags=subprocess.STARTF_USESHOWWINDOW;startup.wShowWindow=4
    environment=os.environ.copy();scratch_home=dest/"localappdata-世界";scratch_home.mkdir()
    environment["LOCALAPPDATA"]=str(scratch_home)
    report["private_localappdata"]=str(scratch_home)
    process=subprocess.Popen([str(exe),"gui"],cwd=dest,startupinfo=startup,env=environment,
        stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    window=0;editor=terminal=guide=status=0
    def text(hwnd):
        data=C.create_unicode_buffer(1048578)
        user.SendMessageW(hwnd,13,len(data),C.addressof(data))
        return data.value.replace("\r\n","\n")
    def windows():
        found=[]
        @callback
        def visit(hwnd,_):
            pid=W.DWORD();user.GetWindowThreadProcessId(hwnd,C.byref(pid))
            if pid.value==process.pid:
                name=C.create_unicode_buffer(128);user.GetClassNameW(hwnd,name,128)
                found.append((hwnd,name.value))
            return True
        user.EnumWindows(visit,0);return found
    def wait(predicate,what,allow_dialog=False):
        deadline=time.monotonic()+5
        while time.monotonic()<deadline:
            if predicate():return
            assert process.poll() is None,("GUI exited",process.returncode,what)
            dialogs=[hwnd for hwnd,name in windows() if name=="#32770" and user.IsWindowVisible(hwnd)]
            assert allow_dialog or not dialogs,("Unexpected modal dialog",what,dialogs)
            time.sleep(.001)
        raise AssertionError("Timed out: "+what)
    def write(source):
        data=C.create_unicode_buffer(source.replace("\n","\r\n"))
        user.SendMessageW(editor,12,0,C.addressof(data));user.SendMessageW(editor,185,1,0)
    def action(control):
        assert user.PostMessageW(window,273,control,0)
    try:
        def find():
            nonlocal window
            for hwnd,name in windows():
                if name=="OpenC.SH28.Workbench.v1":window=hwnd;return True
            return False
        wait(find,"owned native window")
        wait(lambda:all(user.GetDlgItem(window,control) for control in tuple(range(100,116))+(200,201,204,206)),"UX controls")
        editor=user.GetDlgItem(window,200);terminal=user.GetDlgItem(window,201)
        guide=user.GetDlgItem(window,206);status=user.GetDlgItem(window,204)
        wait(lambda:"Welcome to OpenC" in text(terminal) and "Ready" in text(status),"welcome and ready")
        assert "Write code" in text(guide) and "Run (F5)" in text(guide)
        assert "Saved automatically" in text(guide)
        labels={control:text(user.GetDlgItem(window,control)) for control in (107,109,110)}
        assert labels=={107:"Run (F5)",109:"Stop (F8)",110:"Save As..."},labels
        left=[]
        for control in (107,109,110):
            bounds=W.RECT();user.GetWindowRect(user.GetDlgItem(window,control),C.byref(bounds));left.append(bounds.left)
        assert left==sorted(left) and len(set(left))==3,left
        report["checks"]["welcome"]={"labels":labels,"guide":text(guide),"output":text(terminal)}

        assert text(editor)=="",text(editor)
        write('io.println("Hello, world!");\n')
        action(107)
        wait(lambda:any(line.strip()=="Hello, world!" for line in text(terminal).splitlines()) and
             text(status)=="Run finished successfully","first-open example Run")
        report["checks"]["starter_run"]={"status":text(status),"no_save_dialog":True}

        source='io.println("GUI-SCRATCH-世界");\n'
        write(source);action(107)
        wait(lambda:"GUI-SCRATCH-世界" in text(terminal) and text(status)=="Run finished successfully","untitled script Run")
        assert "Scratch (autosaved)" in text(window),text(window)
        assert text(editor)==source
        report["checks"]["scratch_run"]={"title":text(window),"status":text(status),"no_save_dialog":True}

        # Explicit Save As must still offer a named copy after autosave.
        dialog=0
        def find_save_dialog():
            nonlocal dialog
            for hwnd,name in windows():
                if name=="#32770" and user.IsWindowVisible(hwnd):dialog=hwnd;return True
            return False
        action(110);wait(find_save_dialog,"explicit Save As dialog",allow_dialog=True)
        dialog_title=text(dialog)
        assert user.PostMessageW(dialog,273,2,0) # IDCANCEL on this owned dialog
        wait(lambda:not any(hwnd==dialog and user.IsWindowVisible(hwnd) for hwnd,_ in windows()),
             "Save As cancellation",allow_dialog=True)
        assert text(editor)==source and "Scratch (autosaved)" in text(window)
        report["checks"]["save_as"]={"explicit_dialog_after_autosave":True,"caption":dialog_title,
            "cancel_preserved_source":True}

        write('i32 main() { while true {} return 0; }\n');action(107)
        wait(lambda:text(guide).startswith("Running -"),"running state")
        action(109);wait(lambda:text(status)=="Stopped","Stop")
        report["checks"]["stop"]={"status":text(status),"guide":text(guide)}

        bad='i32 main() { return "bad"; }\n'
        write(bad);action(107)
        wait(lambda:text(status).startswith("Build failed") and text(guide).startswith("Last build failed"),"native build errors")
        errors=text(terminal)
        assert "ACCEPTANCE_DETAIL" in errors or "error" in errors.lower(),errors
        write(bad+"\n")
        wait(lambda:text(window).endswith(" *"),"edited source model")
        assert text(terminal)==errors,"editing hid the last build diagnostics"
        bounds=W.RECT();user.GetWindowRect(window,C.byref(bounds))
        assert user.MoveWindow(window,bounds.left,bounds.top,1000,720,True)
        wait(lambda:text(terminal)==errors,"diagnostics after resize")
        action(102);wait(lambda:text(status)=="Saved","save scratch after diagnostic")
        assert text(terminal)==errors,"Save hid the last build diagnostics"
        assert "Last build failed" in text(guide)
        report["checks"]["persistent_diagnostics"]={"text":errors,"survives_edit_resize_save":True}

        write('import system.io;\ni32 main() { io.println("GUI-RECOVERED"); return 0; }\n');action(107)
        wait(lambda:"GUI-RECOVERED" in text(terminal) and text(status)=="Run finished successfully","fixed native program Run")
        assert not text(guide).startswith("Last build failed")
        report["checks"]["recovery"]={"status":text(status),"guide":text(guide)}
        user.PostMessageW(window,16,0,0);process.wait(timeout=5)
        assert process.returncode==0
        report["status"]="PASS"
    finally:
        if window and process.poll() is None:
            report["last_controls"]={"editor":text(editor),"terminal":text(terminal),
                "status":text(status),"guide":text(guide),"title":text(window)}
        if process.poll() is None:process.kill();process.wait(timeout=5)
        (dest/"gui-ux.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print("PASS GUI UX: welcome, visible Run/Stop/Save As, autosaved script Run, Stop, persistent errors, recovery")


if __name__=="__main__":main()
