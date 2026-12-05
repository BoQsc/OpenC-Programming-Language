"""Drive actual native controls; verify shared edits, clipboard, resize and close."""
from __future__ import annotations
import argparse
import ctypes as C
from ctypes import wintypes as W
from pathlib import Path
import subprocess
import struct
import json
import os
import time
import uuid
from verify_sh28_workbench_metrics import OwnedMetrics, configure_utf8_output


def install_scene_lookup(user):
    original=user.GetDlgItem
    if getattr(original,'openc_scene_lookup',False):return
    original.argtypes=[W.HWND,C.c_int];original.restype=W.HWND
    def lookup(window,identifier):
        control=original(window,identifier)
        if control or identifier==299:return control
        scene=original(window,299)
        return original(scene,identifier) if scene else None
    lookup.argtypes=original.argtypes;lookup.restype=original.restype
    lookup.openc_scene_lookup=True
    user.GetDlgItem=lookup


def gui_startup(quiet=None):
    if os.environ.get("OPENC_PRIVATE_TEST_DESKTOP")=="1":quiet=False
    if quiet is None:quiet=os.environ.get("GITHUB_ACTIONS","").lower()!="true"
    startup=subprocess.STARTUPINFO()
    startup.dwFlags=subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow=7 if quiet else 4 # SW_SHOWMINNOACTIVE / SW_SHOWNOACTIVATE
    return startup


def post_owned_button(user,window,control,pid,record):
    """Queue one real button notification, without activation or input injection."""
    button=user.GetDlgItem(window,control)
    owner=W.DWORD();user.GetWindowThreadProcessId(button,C.byref(owner))
    assert button and owner.value==pid and user.GetAncestor(button,2)==window,"Button is not owned"
    assert user.IsWindowEnabled(button),"Owned button is disabled"
    record.update(control=control,button=button,message="BM_CLICK",attempts=1)
    assert user.PostMessageW(button,245,0,0),"Post BM_CLICK failed"


def submit_gui_command(value,write,post_enter,read_command,wait,completion=None,record=None):
    """Do not reuse the field until the queued Enter handler has consumed it.

    A previous 'Cell completed' status is not acknowledgement of this request.
    Asynchronous callers must supply a result specific to the new operation.
    """
    if record is None:record={}
    record.update(command=value,consumed=False,completed=False)
    wait(lambda:read_command()=="","empty command field before "+value)
    write(value)
    assert read_command()==value,"Command text did not reach the owned field"
    assert post_enter(),"Post command Enter failed"
    wait(lambda:read_command()=="","command consumed: "+value)
    record["consumed"]=True
    if completion is not None:
        wait(completion,"command result: "+value)
        record["completed"]=True


def fresh_gui_result(expected,read_terminal,read_status):
    def result_visible():return any(line.strip()==expected for line in read_terminal().splitlines())
    assert not result_visible(),"Command result already visible; choose a fresh result witness: "+expected
    return lambda:result_visible() and "completed" in read_status()


def read_gui_export(path,wait,record):
    """Observe the new export after its exclusive writer closes, within wait's budget."""
    result=None
    record.update(path=str(path),observations=[])
    def readable():
        nonlocal result
        try:result=path.read_text(encoding="utf-8")
        except (FileNotFoundError,PermissionError) as error:
            record["observations"].append(type(error).__name__);return False
        record["observations"].append("readable");return True
    wait(readable,"closed, readable session export")
    return result


class MonitorInfo(C.Structure):
    _fields_=[("size",W.DWORD),("monitor",W.RECT),("work",W.RECT),("flags",W.DWORD)]


class GuiThreadInfo(C.Structure):
    _fields_=[("size",W.DWORD),("flags",W.DWORD),
              ("active",W.HWND),("focus",W.HWND),("capture",W.HWND),
              ("menu",W.HWND),("move_size",W.HWND),("caret",W.HWND),("caret_rect",W.RECT)]


def configure_mouse_api(user):
    signatures={
        "GetWindowThreadProcessId":([W.HWND,C.POINTER(W.DWORD)],W.DWORD),
        "GetGUIThreadInfo":([W.DWORD,C.POINTER(GuiThreadInfo)],W.BOOL),
        "GetForegroundWindow":([],W.HWND),"SetForegroundWindow":([W.HWND],W.BOOL),
        "SetActiveWindow":([W.HWND],W.HWND),"BringWindowToTop":([W.HWND],W.BOOL),
        "AttachThreadInput":([W.DWORD,W.DWORD,W.BOOL],W.BOOL),
        "PeekMessageW":([C.POINTER(W.MSG),W.HWND,W.UINT,W.UINT,W.UINT],W.BOOL),
        "GetAncestor":([W.HWND,W.UINT],W.HWND),
        "IsWindowEnabled":([W.HWND],W.BOOL),"IsWindowVisible":([W.HWND],W.BOOL),
        "GetCursorPos":([C.POINTER(W.POINT)],W.BOOL),
        "SetCursorPos":([C.c_int,C.c_int],W.BOOL),
        "ClientToScreen":([W.HWND,C.POINTER(W.POINT)],W.BOOL),
        "WindowFromPoint":([W.POINT],W.HWND),
    }
    for name,(arguments,result) in signatures.items():
        function=getattr(user,name);function.argtypes=arguments;function.restype=result


def owned_mouse_click(user,window,button,owned_pid,wait,record):
    """One native mouse pair, with observable foreground/hit/capture preconditions."""
    record.update(messages=[],control="New",hardware_input_injected=False,attempts=1,states=[])
    pid=W.DWORD();thread=user.GetWindowThreadProcessId(button,C.byref(pid))
    assert thread and pid.value==owned_pid and user.GetAncestor(button,2)==window,"Mouse target is not owned"
    original=W.POINT();assert user.GetCursorPos(C.byref(original)),"GetCursorPos failed"
    target=None;pressed=False;released=False
    def snapshot(stage):
        info=GuiThreadInfo();info.size=C.sizeof(info)
        assert user.GetGUIThreadInfo(thread,C.byref(info)),"GetGUIThreadInfo failed"
        pointer=W.POINT();assert user.GetCursorPos(C.byref(pointer))
        state={"stage":stage,"foreground":user.GetForegroundWindow(),"active":info.active,
               "focus":info.focus,"capture":info.capture,"cursor":[pointer.x,pointer.y],
               "hit":user.WindowFromPoint(pointer),"enabled":bool(user.IsWindowEnabled(button)),
               "visible":bool(user.IsWindowVisible(button))}
        record["states"].append(state)
        return state
    try:
        snapshot("before")
        if user.GetForegroundWindow()!=window:
            # Share input only with this verifier-owned GUI, never another
            # application's foreground queue. Detach before mouse input.
            kernel=C.WinDLL("kernel32")
            kernel.GetCurrentThreadId.restype=W.DWORD
            caller=kernel.GetCurrentThreadId()
            message=W.MSG();user.PeekMessageW(C.byref(message),None,0,0,0)
            attached=caller!=thread and bool(user.AttachThreadInput(caller,thread,True))
            record["activation_input_attached"]=attached
            try:
                user.BringWindowToTop(window);user.SetActiveWindow(window)
                record["activation_return"]=bool(user.SetForegroundWindow(window))
            finally:
                if attached:
                    record["activation_input_detached"]=bool(user.AttachThreadInput(caller,thread,False))
                    assert record["activation_input_detached"],"Owned activation input detach failed"
        wait(lambda:user.GetForegroundWindow()==window,"owned mouse foreground")
        assert user.IsWindowEnabled(button) and user.IsWindowVisible(button),"Mouse target disabled/hidden"
        client=W.RECT();assert user.GetClientRect(button,C.byref(client))
        x=(client.left+client.right)//2;y=(client.top+client.bottom)//2
        assert client.left<=x<client.right and client.top<=y<client.bottom,"Empty mouse target"
        point=W.POINT(x,y);assert user.ClientToScreen(button,C.byref(point))
        target=(point.x,point.y);record["target_screen"]=list(target)
        assert user.SetCursorPos(*target),"SetCursorPos failed"
        def ready():
            state=snapshot("precondition")
            return (state["foreground"]==window and state["cursor"]==list(target) and
                    state["hit"]==button and state["enabled"] and state["visible"])
        wait(ready,"owned mouse pointer hit-test")
        packed=(y<<16)|(x&65535)
        assert user.PostMessageW(button,513,1,packed),"Post mouse DOWN failed"
        pressed=True;record["messages"].append("WM_LBUTTONDOWN")
        wait(lambda:snapshot("down")["capture"]==button,"owned mouse press capture")
        assert user.PostMessageW(button,514,0,packed),"Post mouse UP failed"
        released=True;record["messages"].append("WM_LBUTTONUP")
        wait(lambda:snapshot("up")["capture"]!=button,"owned mouse release capture")
        record["button_state_after"]=user.SendMessageW(button,242,0,0) # BM_GETSTATE
        assert not record["button_state_after"]&4,"Mouse button remains pushed"
    except BaseException as error:
        record["error"]=str(error)
        raise
    finally:
        # A failed press still gets exactly one UP. WM_CANCELMODE executes on
        # the owning GUI thread and releases any residual native capture.
        if pressed and not released:
            record["cleanup_up_posted"]=bool(user.PostMessageW(button,514,0,packed))
            record["messages"].append("WM_LBUTTONUP")
        if pressed:user.SendMessageW(button,31,0,0) # WM_CANCELMODE, never a click substitute
        current=W.POINT()
        if target is not None and user.GetCursorPos(C.byref(current)):
            record["cursor_restored"]=False
            if (current.x,current.y)==target:
                record["cursor_restored"]=bool(user.SetCursorPos(original.x,original.y))
        snapshot("cleanup")


def native_range_color(window,start,end):
    """Read a RichEdit TOM range; never borrow the renderer's live selection."""
    ole=C.WinDLL("ole32");access=C.WinDLL("oleacc");automation=C.WinDLL("oleaut32")
    ole.CoInitializeEx.argtypes=[C.c_void_p,W.DWORD];ole.CoInitializeEx.restype=C.c_long
    ole.CoUninitialize.argtypes=[]
    access.AccessibleObjectFromWindow.argtypes=[W.HWND,W.DWORD,C.c_void_p,C.POINTER(C.c_void_p)]
    access.AccessibleObjectFromWindow.restype=C.c_long
    automation.SysStringLen.argtypes=[C.c_void_p];automation.SysStringLen.restype=W.UINT
    automation.SysFreeString.argtypes=[C.c_void_p]
    initialized=ole.CoInitializeEx(None,2)
    assert initialized>=0,"TOM COM initialization failed: "+hex(initialized&0xffffffff)
    document=C.c_void_p();span=C.c_void_p();font=C.c_void_p();content=C.c_void_p()
    def call(pointer,index,types,*arguments):
        table=C.cast(pointer,C.POINTER(C.POINTER(C.c_void_p))).contents
        function=C.WINFUNCTYPE(C.c_long,C.c_void_p,*types)(table[index])
        result=function(pointer,*arguments)
        assert result>=0,"TOM native call failed: "+hex(result&0xffffffff)
    try:
        iid=C.create_string_buffer(uuid.UUID("8cc497c0-a1df-11ce-8098-00aa0047be5d").bytes_le)
        result=access.AccessibleObjectFromWindow(window,0xfffffff0,iid,C.byref(document)) # OBJID_NATIVEOM
        assert result>=0 and document.value,"RichEdit native object unavailable: "+hex(result&0xffffffff)
        call(document,24,[C.c_long,C.c_long,C.POINTER(C.c_void_p)],start,end,C.byref(span)) # ITextDocument.Range
        call(span,7,[C.POINTER(C.c_void_p)],C.byref(content)) # ITextRange.GetText
        actual=C.wstring_at(content,automation.SysStringLen(content)) if content.value else ""
        call(span,18,[C.POINTER(C.c_void_p)],C.byref(font)) # ITextRange.GetFont
        color=C.c_long();call(font,24,[C.POINTER(C.c_long)],C.byref(color)) # ITextFont.GetForeColor
        return {"method":"ITextDocument.Range/ITextFont.GetForeColor","utf16_range":[start,end],
                "text":actual,"COLORREF":color.value}
    finally:
        if content.value:automation.SysFreeString(content)
        for pointer in (font,span,document):
            if pointer.value:call(pointer,2,[]) # IUnknown.Release
        ole.CoUninitialize()


def observe_marker_color(window,read_text,wait,record,read_range=native_range_color):
    """Acknowledge rendered explicit red within the existing five-second wait."""
    record.update(method="native TOM range in unchanged terminal text",attempts=[])
    deadline=time.monotonic()+5
    def observe():
        before=read_text()
        attempt={"text_before":before};record["attempts"].append(attempt)
        if "WORKBENCH-RUN" not in before:
            attempt["outcome"]="marker not rendered";return False
        marker=before.index("WORKBENCH-RUN")
        start=len(before[:marker].encode("utf-16-le"))//2
        result=read_range(window,start,start+1)
        after=read_text();attempt.update(text_after=after,native_range=result)
        if time.monotonic()>=deadline:
            attempt["outcome"]="native query exceeded five-second deadline"
            raise AssertionError("Native terminal color observation exceeded five-second deadline")
        if before!=after:
            attempt["outcome"]="terminal text changed during native query";return False
        attempt["outcome"]="unchanged text epoch"
        # TOM returns an automatic-color sentinel for CFE_AUTOCOLOR, rather
        # than trusting a possibly stale CHARFORMAT crTextColor field.
        assert result["text"]=="W",attempt
        # The host first sets text, then formats native runs. Equal text
        # snapshots alone do not prove that the formatting pass finished.
        if result["COLORREF"]!=0xCD:
            attempt["outcome"]="native range not yet explicit red";return False
        assert result["COLORREF"]==0xCD,attempt
        record.update(accepted_attempt=len(record["attempts"]),native_range=result)
        return True
    wait(observe,"stable native terminal marker color epoch")
    return record["native_range"]


def geometry_rectangles(work_area, max_track, min_track):
    """Choose two distinct, exact outer rectangles without asking Win32 to clamp."""
    left,top,right,bottom=work_area
    available=(right-left-32,bottom-top-32)
    width=min(1320,available[0],max_track[0])
    height=min(880,available[1],max_track[1])
    if width<=min_track[0] or height<=min_track[1]:
        raise ValueError("Work area/track limits cannot support two distinct resize rectangles")
    second_width=max(min_track[0],min(1200,width-64))
    second_height=max(min_track[1],min(800,height-48))
    x=left+16;y=top+16
    second_x=x+min(8,(width-second_width)//2)
    second_y=y+min(8,(height-second_height)//2)
    return ((x,y,x+width,y+height),
            (second_x,second_y,second_x+second_width,second_y+second_height))


def native_geometry_plan(user,window):
    monitor=user.MonitorFromWindow(window,2)  # MONITOR_DEFAULTTONEAREST
    assert monitor,"No monitor for owned GUI window"
    info=MonitorInfo();info.size=C.sizeof(info)
    assert user.GetMonitorInfoW(monitor,C.byref(info)),"GetMonitorInfoW failed"
    dpi=user.GetDpiForWindow(window);assert dpi>0
    max_track=tuple(user.GetSystemMetricsForDpi(index,dpi) for index in (59,60))
    min_track=tuple(user.GetSystemMetricsForDpi(index,dpi) for index in (34,35))
    assert all(value>0 for value in max_track+min_track),"Invalid Win32 track limits"
    work=tuple(getattr(info.work,field) for field in ("left","top","right","bottom"))
    resize,dpi_change=geometry_rectangles(work,max_track,min_track)
    return {"work_area":work,"max_track":max_track,"min_track":min_track,"monitor_dpi":dpi,
            "resize_bounds":resize,"dpi_bounds":dpi_change}

def capture_owned_window(user,window,dest):
    actual=W.RECT();user.GetWindowRect(window,C.byref(actual))
    # Capture only the tested window, including when another user app is
    # in front. Never capture the desktop as qualification evidence.
    from PIL import Image
    gdi=C.WinDLL("gdi32")
    user.GetWindowDC.argtypes=[W.HWND];user.GetWindowDC.restype=W.HDC
    user.ReleaseDC.argtypes=[W.HWND,W.HDC]
    user.PrintWindow.argtypes=[W.HWND,W.HDC,W.UINT]
    gdi.CreateCompatibleDC.argtypes=[W.HDC];gdi.CreateCompatibleDC.restype=W.HDC
    gdi.CreateCompatibleBitmap.argtypes=[W.HDC,C.c_int,C.c_int];gdi.CreateCompatibleBitmap.restype=W.HBITMAP
    gdi.SelectObject.argtypes=[W.HDC,W.HGDIOBJ];gdi.SelectObject.restype=W.HGDIOBJ
    gdi.GetDIBits.argtypes=[W.HDC,W.HBITMAP,W.UINT,W.UINT,C.c_void_p,C.c_void_p,W.UINT]
    gdi.DeleteDC.argtypes=[W.HDC];gdi.DeleteObject.argtypes=[W.HGDIOBJ]
    width=actual.right-actual.left;height=actual.bottom-actual.top
    dc=user.GetWindowDC(window);memory=gdi.CreateCompatibleDC(dc);bitmap=gdi.CreateCompatibleBitmap(dc,width,height)
    previous=gdi.SelectObject(memory,bitmap)
    assert user.PrintWindow(window,memory,2)
    gdi.SelectObject(memory,previous)
    header=C.create_string_buffer(40);struct.pack_into("<IiiHHIIiiII",header,0,40,width,-height,1,32,0,0,0,0,0,0)
    pixels=C.create_string_buffer(width*height*4)
    assert gdi.GetDIBits(memory,bitmap,0,height,pixels,header,0)==height
    Image.frombytes("RGB",(width,height),pixels.raw,"raw","BGRX").save(dest/"native-window.png")
    gdi.DeleteObject(bitmap);gdi.DeleteDC(memory);user.ReleaseDC(window,dc)


def main():
    configure_utf8_output()
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--executable",type=Path,required=True)
    p.add_argument("--integration",action="store_true",help="test evaluator, native build/run/cancel and embedded templates")
    p.add_argument("--source-argument",action="store_true",help="exercise canonical openc gui FILE.p dispatch")
    p.add_argument("--projects",action="store_true",help="exercise multi-module build/import and context replacement")
    p.add_argument("--output",type=Path,help="fresh evidence directory")
    p.add_argument("--quiet-startup",action="store_true",default=None,help="start minimized without activation (local default; hosted Actions defaults to shown without activation)")
    args=p.parse_args()
    findings=[]
    observations={"schema":"openc.sh28.native_controls.v1","status":"FAIL","checks":{}}
    exe=args.executable.resolve()
    dest=args.output.resolve() if args.output else exe.parent/"gui-evidence"
    dest.mkdir(parents=True,exist_ok=not bool(args.output))
    source=dest/"source-世界.p"
    original="original 世界\nline two\n"
    source.write_text(original,encoding="utf-8")
    user=C.WinDLL("user32",use_last_error=True)
    configure_mouse_api(user)
    user.SetProcessDpiAwarenessContext.argtypes=[C.c_void_p]
    user.SetProcessDpiAwarenessContext(C.c_void_p(-4))
    kernel=C.WinDLL("kernel32",use_last_error=True)
    user.FindWindowW.argtypes=[W.LPCWSTR,W.LPCWSTR]; user.FindWindowW.restype=W.HWND
    user.GetDlgItem.argtypes=[W.HWND,C.c_int]; user.GetDlgItem.restype=W.HWND
    install_scene_lookup(user)
    user.SendMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM]; user.SendMessageW.restype=W.LPARAM
    user.PostMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM]
    user.SetWindowTextW.argtypes=[W.HWND,W.LPCWSTR]
    user.GetWindowTextW.argtypes=[W.HWND,W.LPWSTR,C.c_int]
    user.GetWindowTextLengthW.argtypes=[W.HWND]; user.GetWindowTextLengthW.restype=C.c_int
    user.GetClientRect.argtypes=[W.HWND,C.POINTER(W.RECT)]
    user.MoveWindow.argtypes=[W.HWND,C.c_int,C.c_int,C.c_int,C.c_int,W.BOOL]
    user.GetWindowRect.argtypes=[W.HWND,C.POINTER(W.RECT)]
    user.GetDpiForWindow.argtypes=[W.HWND];user.GetDpiForWindow.restype=W.UINT
    user.MonitorFromWindow.argtypes=[W.HWND,W.DWORD];user.MonitorFromWindow.restype=W.HANDLE
    user.GetMonitorInfoW.argtypes=[W.HANDLE,C.POINTER(MonitorInfo)];user.GetMonitorInfoW.restype=W.BOOL
    user.GetSystemMetricsForDpi.argtypes=[C.c_int,W.UINT];user.GetSystemMetricsForDpi.restype=C.c_int
    user.ScreenToClient.argtypes=[W.HWND,C.POINTER(W.POINT)];user.ScreenToClient.restype=W.BOOL
    user.GetWindowThreadProcessId.argtypes=[W.HWND,C.POINTER(W.DWORD)]
    enum_callback=C.WINFUNCTYPE(W.BOOL,W.HWND,W.LPARAM)
    user.EnumWindows.argtypes=[enum_callback,W.LPARAM]
    user.GetClassNameW.argtypes=[W.HWND,W.LPWSTR,C.c_int]
    user.OpenClipboard.argtypes=[W.HWND]
    user.SetClipboardData.argtypes=[W.UINT,W.HANDLE];user.SetClipboardData.restype=W.HANDLE
    kernel.GlobalAlloc.argtypes=[W.UINT,C.c_size_t];kernel.GlobalAlloc.restype=W.HGLOBAL
    kernel.GlobalLock.argtypes=[W.HGLOBAL];kernel.GlobalLock.restype=C.c_void_p
    kernel.GlobalUnlock.argtypes=[W.HGLOBAL]
    startup=gui_startup(args.quiet_startup)
    observations["startup_show_window"]=startup.wShowWindow
    process=subprocess.Popen([str(exe),"gui"]+([str(source)] if args.source_argument else []),cwd=dest,
        startupinfo=startup,creationflags=subprocess.CREATE_NO_WINDOW,
        stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    metrics=OwnedMetrics(process.pid,dest/"ui-metrics.json")
    metrics.program_names.add((source.name+".exe").lower())
    if args.integration:metrics.report["required_gates"]=["idle_gui","worker","tool_tree","generated_program","keypress","warm_evaluation","cancellation"]
    def wait(test,what,timeout=5):
        until=time.monotonic()+timeout
        while time.monotonic()<until:
            if test(): return
            if process.poll() is not None: raise AssertionError(f"GUI exited {process.returncode}: {what}")
            time.sleep(.001)
        raise AssertionError(f"Timed out: {what}")
    try:
        window=0
        def find():
            nonlocal window
            @enum_callback
            def owned(hwnd,param):
                nonlocal window
                pid=W.DWORD();user.GetWindowThreadProcessId(hwnd,C.byref(pid))
                name=C.create_unicode_buffer(128);user.GetClassNameW(hwnd,name,len(name))
                if pid.value==process.pid and name.value=="OpenC.SH28.Workbench.v1":window=hwnd;return False
                return True
            user.EnumWindows(owned,0)
            return bool(window)
        wait(find,"native top-level window")
        wait(lambda:all(user.GetDlgItem(window,control) for control in (200,201,202)),"native child controls")
        editor=user.GetDlgItem(window,200)
        terminal=user.GetDlgItem(window,201)
        command=user.GetDlgItem(window,202)
        assert editor and terminal and command
        def text(hwnd):
            value=C.create_unicode_buffer(1048578);user.SendMessageW(hwnd,13,len(value),C.addressof(value))
            return value.value.replace("\r\n","\n")
        def set_text(hwnd,value):
            data=C.create_unicode_buffer(value)
            return user.SendMessageW(hwnd,12,0,C.addressof(data))
        def keypress_probe(label,count=50):
            samples=[]
            for index in range(count):
                previous=text(editor)
                user.SendMessageW(editor,177,len(previous.replace("\n","\r\n")),len(previous.replace("\n","\r\n")))
                started=time.monotonic();user.PostMessageW(editor,258,ord("k"),1)
                try:wait(lambda:text(editor)==previous+"k",label+" keypress")
                except AssertionError:
                    print("keypress previous",repr(previous),"current",repr(text(editor)),"selection",user.SendMessageW(editor,176,0,0));raise
                # WM_PAINT completes on the actual native control; no test
                # marker in the product serves as a timing oracle.
                user.SendMessageW(editor,15,0,0)
                samples.append(time.monotonic()-started)
                user.PostMessageW(editor,258,8,1)
                wait(lambda:text(editor)==previous,label+" backspace")
                wait(lambda:user.SendMessageW(editor,184,0,0)==0,label+" shared model sync")
            metrics.latency("keypress",samples,.050)
            observations["checks"][label]={"posted_WM_CHAR_samples":count,"paint_acknowledged":True}
        if not args.source_argument:set_text(command,":open "+str(source));user.PostMessageW(command,256,13,0)
        try: wait(lambda:text(editor)==original,"initial UTF-8 file")
        except AssertionError:
            print("Editor:",repr(text(editor)),"Status:",repr(text(user.GetDlgItem(window,204))))
            raise
        metrics.checkpoint("idle native window")
        keypress_probe("idle keypress")
        changed="edited 世界\nsecond line\n"
        set_text(editor,changed.replace("\n","\r\n"))
        user.SendMessageW(editor,185,1,0) # EM_SETMODIFY (programmatic test edit)
        time.sleep(.1)
        user.SendMessageW(window,273,102,0) # Save button's real WM_COMMAND
        try: wait(lambda:source.read_text(encoding="utf-8")==changed,"shared save")
        except AssertionError:
            print("Saved:",repr(source.read_text(encoding="utf-8")),"Editor:",repr(text(editor)),"Status:",repr(text(user.GetDlgItem(window,204))))
            raise
        user.SendMessageW(user.GetDlgItem(window,103),245,0,0) # BM_CLICK Undo
        wait(lambda:text(editor)==original,"shared undo")
        user.SendMessageW(user.GetDlgItem(window,104),245,0,0)
        wait(lambda:text(editor)==changed,"shared redo")
        set_text(command,":find 世界");user.PostMessageW(command,256,13,0)
        wait(lambda:"Match selected" in text(user.GetDlgItem(window,204)),"shared search")
        selection=user.SendMessageW(editor,176,0,0)
        assert (selection&65535,selection>>16)==(7,9),selection
        # Native mouse messages hit the button, exercising its real click path.
        new_button=user.GetDlgItem(window,100)
        user.SendMessageW(window,273,102,0)
        wait(lambda:text(user.GetDlgItem(window,204))=="Saved" and
             user.SendMessageW(editor,184,0,0)==0 and not text(window).endswith(" *"),"saved model before mouse New")
        mouse_record={};observations["checks"]["mouse"]=mouse_record
        owned_mouse_click(user,window,new_button,process.pid,wait,mouse_record)
        wait(lambda:text(editor)=="" and text(window).startswith("OpenC Editor - ") and
             user.SendMessageW(editor,184,0,0)==0,"mouse New action")
        mouse_record.update(document_cleared=True,new_document_title=text(window),model_clean=True)
        set_text(command,":open "+str(source));user.PostMessageW(command,256,13,0)
        wait(lambda:text(editor)==changed,"open after new")
        time.sleep(.05) # allow the native control's selection restoration to finish
        from verify_sh28_windows_integration import ClipboardBackup, Desktop
        clipboard_backup=ClipboardBackup(Desktop())
        clip="clipboard Ω 世界"
        try:
            assert clipboard_backup.supported, clipboard_backup.unsupported_reason
            encoded=(clip+"\0").encode("utf-16-le")
            allocation=kernel.GlobalAlloc(2,len(encoded)); locked=kernel.GlobalLock(allocation)
            C.memmove(locked,encoded,len(encoded));kernel.GlobalUnlock(allocation)
            assert user.OpenClipboard(window)
            try:
                clipboard_backup.mutated=True
                assert user.EmptyClipboard();assert user.SetClipboardData(13,allocation)
            finally:user.CloseClipboard()
            # Queue both in the UI event stream. Cross-thread SendMessage can
            # reenter EDIT during the host's document/selection restoration.
            user.PostMessageW(editor,177,0,0);user.PostMessageW(editor,770,0,0) # EM_SETSEL; WM_PASTE
            try:wait(lambda:text(editor).startswith(clip),"native clipboard paste")
            except AssertionError:
                print("Clipboard editor:",repr(text(editor)),"Selection:",user.SendMessageW(editor,176,0,0),"Status:",repr(text(user.GetDlgItem(window,204))))
                raise
            user.SendMessageW(window,273,102,0)
            try: wait(lambda:source.read_text(encoding="utf-8").startswith(clip),"clipboard through shared model")
            except AssertionError:
                print("Clipboard save:",repr(source.read_text(encoding="utf-8")),"Editor:",repr(text(editor)),"Status:",repr(text(user.GetDlgItem(window,204))))
                raise
            observations["checks"]["clipboard"]={"format":"CF_UNICODETEXT","text":clip,"native_paste_and_utf8_save_matched":True}
        finally:
            restored_clipboard=clipboard_backup.restore()
            observations["clipboard_cleanup"]=restored_clipboard
            assert restored_clipboard["status"]=="PASS", restored_clipboard
        for name,data in (("malformed.p",b"\xc0\xaf"),("oversized.p",b"x"*(1048576+1))):
            rejected=dest/name;rejected.write_bytes(data)
            set_text(command,":open "+str(rejected));user.PostMessageW(command,256,13,0)
            wait(lambda:text(command)=="" and "Open failed" in text(user.GetDlgItem(window,204)),"rejected "+name)
            assert text(editor).startswith(clip),"failed open changed the document"
        geometry=native_geometry_plan(user,window)
        observations["geometry_environment"]=geometry
        document_before_resize=text(editor)
        def window_bounds():
            bounds=W.RECT();assert user.GetWindowRect(window,C.byref(bounds))
            return tuple(getattr(bounds,field) for field in ("left","top","right","bottom"))
        def layout_snapshot():
            client=W.RECT();assert user.GetClientRect(window,C.byref(client))
            children={}
            for name,control in (("editor",200),("terminal",201),("command",202),("browser",203),
                                 ("status",204),("command_label",205)):
                bounds=W.RECT();assert user.GetWindowRect(user.GetDlgItem(window,control),C.byref(bounds))
                start=W.POINT(bounds.left,bounds.top);end=W.POINT(bounds.right,bounds.bottom)
                assert user.ScreenToClient(window,C.byref(start)) and user.ScreenToClient(window,C.byref(end))
                children[name]=(start.x,start.y,end.x,end.y)
            return {"window_client_size":(client.right,client.bottom),"children":children}
        def reflowed(record):
            data=layout_snapshot();width,height=data["window_client_size"];parts=data["children"]
            record["layout"]=data
            if not all(0<=a<c<=width and 0<=b<d<=height for a,b,c,d in parts.values()):return False
            e=parts["editor"];t=parts["terminal"];b=parts["browser"]
            c=parts["command"];label=parts["command_label"];s=parts["status"]
            return (b[0]==label[0]==s[0]==0 and e[0]==t[0]==c[0]==b[2]==label[2] and
                    e[2]==t[2]==c[2]==s[2]==width and b[1]==e[1] and e[3]==t[1] and
                    b[3]==t[3]==c[1]==label[1] and c[3]==label[3]==s[1] and s[3]==height)
        before_bounds=window_bounds()
        requested=geometry["resize_bounds"]
        resize_record={"requested_window_size":[requested[2]-requested[0],requested[3]-requested[1]],
            "before_window_bounds":before_bounds,"requested_window_bounds":requested}
        observations["checks"]["resize"]=resize_record
        def exact_bounds(record,target):
            record["observed_window_bounds"]=window_bounds()
            return record["observed_window_bounds"]==target
        assert requested!=before_bounds,"Resize must change the actual window geometry"
        assert user.MoveWindow(window,requested[0],requested[1],requested[2]-requested[0],requested[3]-requested[1],True)
        wait(lambda:exact_bounds(resize_record,requested),"exact viewport-aware resize geometry")
        wait(lambda:reflowed(resize_record),"native controls reflow after resize")
        rect=W.RECT();user.GetClientRect(editor,C.byref(rect));assert rect.right>700 and rect.bottom>300
        assert text(editor)==document_before_resize,"resize changed source text"
        resize_record.update(editor_client_size=[rect.right,rect.bottom],document_preserved=True)
        # A real WM_DPICHANGED callback applies a different exact rectangle,
        # selected inside the same monitor work area and native track limits.
        requested_dpi=geometry["dpi_bounds"]
        assert requested_dpi!=requested
        dpi_record={"injected_WM_DPICHANGED_dpi":144,"suggested_rectangle_applied":requested_dpi,
            "actual_monitor_dpi":user.GetDpiForWindow(window),"physical_monitor_transition_certified":False}
        observations["checks"]["dpi"]=dpi_record
        suggested=W.RECT(*requested_dpi)
        user.SendMessageW(window,736,(144<<16)|144,C.addressof(suggested))
        wait(lambda:exact_bounds(dpi_record,requested_dpi),"exact viewport-aware WM_DPICHANGED rectangle")
        wait(lambda:reflowed(dpi_record),"native controls reflow after DPI callback")
        rect=W.RECT();user.GetClientRect(editor,C.byref(rect));assert rect.right>700 and rect.bottom>300
        assert text(editor)==document_before_resize,"DPI callback changed source text"
        dpi_record["document_preserved"]=True
        # Trigger terminal help through the actual command field, then Enter.
        submit_gui_command(":help",lambda value:set_text(command,value),
            lambda:user.PostMessageW(command,256,13,0),lambda:text(command),wait,
            lambda:"OpenC workbench" in text(terminal))
        if args.integration:
            set_text(editor,"import system.io;\r\ni32 main() { return 0; }\r\n");user.SendMessageW(editor,185,1,0);user.SendMessageW(window,273,102,0)
            observations["commands"]=[]
            def submit(value,completion=True,expected=None):
                assert not completion or expected is not None,"Asynchronous command needs a new result"
                record={};observations["commands"].append(record)
                result=fresh_gui_result(expected,lambda:text(terminal),lambda:text(user.GetDlgItem(window,204))) if completion else None
                submit_gui_command(value,lambda value:set_text(command,value),
                    lambda:user.PostMessageW(command,256,13,0),lambda:text(command),wait,
                    result,record)
            submit("i32 workbench_counter=40; workbench_counter",expected="40")
            submit("workbench_counter+2",expected="42")
            wait(lambda:"42" in text(terminal),"persistent worker result")
            warm=[]
            for index in range(64):
                expected=str(1000+index)
                set_text(command,"workbench_counter+"+str(960+index))
                started=time.monotonic();user.PostMessageW(command,256,13,0)
                wait(lambda:text(command)=="" and any(line.strip()==expected for line in text(terminal).splitlines()) and "completed" in text(user.GetDlgItem(window,204)),"warm evaluation "+expected)
                warm.append(time.monotonic()-started)
            metrics.latency("warm_evaluation",warm,.100,percentile=100)
            observations["checks"]["long_session"]={"persistent_worker_cells":66,"unique_results_checked":64}
            metrics.checkpoint("idle GUI after long session")
            exported=dest/"exported-session.p"
            if exported.exists():exported.unlink()
            submit(":export "+str(exported),completion=False)
            export_record={};observations["checks"]["export"]=export_record
            exported_text=read_gui_export(exported,wait,export_record)
            wait(lambda:"completed" in text(user.GetDlgItem(window,204)),"export worker completion")
            assert "workbench_counter" in exported_text and ":export" not in exported_text and exported_text.rstrip().endswith(";")
            program=r'''import system.io;
i32 main() {
    io.print("\u{1b}[?1049h\u{1b}[2J\u{1b}[Halternate 世界\u{1b}[?1049l");
    i32 row=0;while row<600 {io.println("scrollback row");row=row+1;}
    io.println("\u{1b}[31mWORKBENCH-RUN 世界\u{1b}[0m");
    while true {} return 0;
}
'''
            set_text(editor,program.replace("\n","\r\n"));user.SendMessageW(editor,185,1,0)
            user.PostMessageW(editor,256,116,0) # F5: keyboard build/run
            try:wait(lambda:"WORKBENCH-RUN" in text(terminal),"native build/run in integrated terminal")
            except AssertionError:
                print("Run terminal:",repr(text(terminal)),"Status:",repr(text(user.GetDlgItem(window,204))))
                raise
            run_lines=[line.strip() for line in text(terminal).splitlines() if "WORKBENCH-RUN" in line]
            if run_lines!=["WORKBENCH-RUN 世界"]:findings.append("generated console output line differs: "+repr(run_lines))
            assert "alternate 世界" not in text(terminal),"alternate screen leaked into restored main grid"
            # Inspect the real rendered RichEdit character color at the red
            # generated-program marker, after ConPTY and the shared VT parser.
            vt_record={"scrollback_lines":600,"alternate_screen_restored":True}
            observations["checks"]["generated_vt"]=vt_record
            native_color=observe_marker_color(terminal,lambda:text(terminal),wait,vt_record)
            vt_record["red_marker_COLORREF"]=native_color["COLORREF"]
            keypress_probe("running program keypress")
            cancellation_deadline=time.monotonic()+45;seen_programs=set()
            for sample in range(20):
                assert time.monotonic()<cancellation_deadline,"GUI cancellation workload exceeded 45 seconds"
                if sample:user.PostMessageW(editor,256,116,0) # new F5 build/run
                target=None
                def new_program():
                    nonlocal target
                    target=metrics.running_program(Path(str(source)+".exe"),seen_programs)
                    return target is not None
                wait(new_program,"new owned running program for GUI cancellation "+str(sample))
                metrics.checkpoint("running GUI cancellation program "+str(sample))
                try:
                    with metrics.cancellation(target,sample):
                        assert user.PostMessageW(editor,256,119,0) # F8
                        wait(lambda:metrics.kernel.WaitForSingleObject(target["handle"],0)==0 and text(user.GetDlgItem(window,204))=="Stopped","owned native program cancellation "+str(sample))
                finally:metrics.kernel.CloseHandle(target["handle"])
            set_text(editor,"i32 main() {\r\n    return true;\r\n}\r\n");user.SendMessageW(editor,185,1,0)
            user.PostMessageW(editor,256,118,0) # F7
            wait(lambda:text(user.GetDlgItem(window,204)).startswith("Build failed"),"real build diagnostic")
            user.PostMessageW(editor,256,115,0)
            try:wait(lambda:"diagnostic selected" in text(user.GetDlgItem(window,204)) or "Navigated diagnostic" in text(user.GetDlgItem(window,204)),"diagnostic source navigation")
            except AssertionError:
                print("Diagnostic terminal:",repr(text(terminal)),"Status:",repr(text(user.GetDlgItem(window,204))))
                raise
            selection=user.SendMessageW(editor,176,0,0)
            native_error_start=len("i32 main() {\r\n")
            assert native_error_start<=(selection&65535)<=native_error_start+len("    return true;"),selection
            diagnostic_source=text(editor)
            decoy=dest/"wrong-file-世界.p";decoy.write_text("i32 decoy=73;\n",encoding="utf-8")
            submit(":open "+str(decoy),completion=False)
            wait(lambda:text(editor)=="i32 decoy=73;\n","open unrelated diagnostic decoy")
            user.PostMessageW(editor,256,115,0)
            try:wait(lambda:text(editor)==diagnostic_source and "diagnostic selected" in text(user.GetDlgItem(window,204)),"diagnostic reopens its recorded source")
            except AssertionError:
                print("Wrong-file navigation:",repr(text(editor)),"Expected:",repr(diagnostic_source),"Status:",repr(text(user.GetDlgItem(window,204))),"Terminal:",repr(text(terminal)))
                raise
            assert decoy.read_text(encoding="utf-8")=="i32 decoy=73;\n"
            set_text(editor,diagnostic_source+"// unsaved\r\n");user.SendMessageW(editor,185,1,0)
            time.sleep(.04);user.PostMessageW(editor,256,115,0)
            wait(lambda:"Rebuild after editing" in text(user.GetDlgItem(window,204)),"stale diagnostic refused for dirty source")
            assert "// unsaved" in text(editor)
            user.SendMessageW(window,273,102,0)
            project=dest/("new-project-"+str(time.time_ns()))
            submit(":newproject "+str(project),completion=False)
            wait(lambda:(project/"openc.project.json").exists(),"embedded template project creation")
            assert (project/"main.p").exists()
            if args.projects:
                # The source lives below the manifest, forcing selected-root
                # fallback in A. B has an adjacent manifest and must take
                # priority over the still-selected A browser directory.
                base=dest/("multi-"+str(time.time_ns()));project_a=base/"a";project_b=base/"b"
                (project_a/"src").mkdir(parents=True);project_b.mkdir()
                for directory,subfolder,value in ((project_a,"src/",42),(project_b,"",7)):
                    (directory/(subfolder+"main.p")).write_text('import system.io;\nimport project.math;\ni32 main() { io.print("MULTI:"); io.println(math.answer()); return 0; }\n',encoding="utf-8")
                    (directory/"math.p").write_text(f'export i32 answer() {{ return {value}; }}\n',encoding="utf-8")
                    manifest={"name":"multi-ui","edition":"OpenC 1.0","profile":"standard","target":"windows-x86_64",
                              "modules":{"project.math":["math.p"],"project.main":[subfolder+"main.p"]}}
                    (directory/"openc.project.json").write_text(json.dumps(manifest),encoding="utf-8")
                submit(":browse "+str(project_a),completion=False)
                submit(":open "+str(project_a/"src/main.p"),completion=False)
                wait(lambda:"MULTI:" in text(editor),"project A source open")
                # Context replacement is asynchronous by design.
                time.sleep(.3)
                user.SendMessageW(window,273,107,0)
                wait(lambda:"MULTI:42" in text(terminal),"selected-root multi-module build/run")
                submit("import project.math; math.answer()",expected="42")
                wait(lambda:any(line.strip()=="42" for line in text(terminal).splitlines()),"project A evaluator import")
                submit("i32 context_sticky=99; context_sticky",expected="99")
                submit(":open "+str(project_b/"main.p"),completion=False)
                wait(lambda:"context reset" in text(user.GetDlgItem(window,204)),"explicit project session reset")
                submit("import project.math; math.answer()",expected="7")
                wait(lambda:any(line.strip()=="7" for line in text(terminal).splitlines()),"project B evaluator import")
                user.SendMessageW(window,273,107,0)
                wait(lambda:"MULTI:7" in text(terminal),"adjacent manifest takes precedence")
                submit("context_sticky",completion=False)
                wait(lambda:"failed" in text(user.GetDlgItem(window,204)) or "exited" in text(user.GetDlgItem(window,204)),"old binding was not reused")
                # Source records retain manifest order after module sorting.
                # The dependency's numeric index must open that actual file.
                dependency_text="export i32 answer() { return true; }\n"
                (project_b/"math.p").write_text(dependency_text,encoding="utf-8")
                entry_before=text(editor)
                user.PostMessageW(editor,256,118,0)
                wait(lambda:text(user.GetDlgItem(window,204)).startswith("Build failed"),"dependency build diagnostic")
                user.PostMessageW(editor,256,115,0)
                wait(lambda:text(editor)==dependency_text and "diagnostic selected" in text(user.GetDlgItem(window,204)),"numeric project diagnostic opens actual dependency")
                selection=user.SendMessageW(editor,176,0,0)
                assert dependency_text.index("return") <= (selection&65535) <= dependency_text.index("true")+4,selection
                assert "math.p" in text(window),"dependency path identity absent from title"
                manifest_path=project_b/"openc.project.json"
                manifest_path.write_text(manifest_path.read_text(encoding="utf-8")+"\n",encoding="utf-8")
                user.PostMessageW(editor,256,115,0)
                wait(lambda:"Project manifest changed" in text(user.GetDlgItem(window,204)),"stale manifest snapshot refused")
                assert text(editor)==dependency_text
            metrics.checkpoint("idle GUI after projects")
        capture_owned_window(user,window,dest)
        user.PostMessageW(window,16,0,0)
        process.wait(timeout=5)
        assert process.returncode==0
        assert not findings,"\n".join(findings)
        observations["status"]="PASS"
        print("PASS native window: Unicode edit/undo/redo/save, clipboard, resize, DPI callback, terminal help, close")
        if args.integration:print("PASS native GUI integration: persistent worker, normalized export, embedded templates, Unicode native build/run/cancel, diagnostic navigation")
        if args.projects:print("PASS project GUI: selected-root/adjacent manifests, multi-module native/evaluator imports, explicit context reset")
    finally:
        if window and process.poll() is None:
            (dest/"last-controls.json").write_text(json.dumps({"editor":text(editor),"terminal":text(terminal),"status":text(user.GetDlgItem(window,204)),"title":text(window)},indent=2),encoding="utf-8")
        if window and process.poll() is None and not (dest/"native-window.png").exists():
            try:capture_owned_window(user,window,dest)
            except (OSError,AssertionError) as error:print("Owned-window failure capture:",error)
        if process.poll() is None: process.kill();process.wait(timeout=5)
        try:metrics.finish()
        finally:
            if metrics.report.get("status")!="PASS":observations["status"]="FAIL"
            observations["owned_window_capture"]=str(dest/"native-window.png")
            observations["full_keyboard_only_qualification"]=False
            observations["measured_gates"]=metrics.report.get("gates",{})
            (dest/"native-controls.json").write_text(json.dumps(observations,indent=2)+"\n",encoding="utf-8")

if __name__=="__main__": main()
