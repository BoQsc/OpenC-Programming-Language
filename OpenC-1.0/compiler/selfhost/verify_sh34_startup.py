"""Observe first-visible startup surfaces before execution on an owned private desktop."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import sys
import threading
import time
import traceback

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh28_workbench_gui import install_scene_lookup

READY='OpenC.Presentation.Ready.v1'
CLASS='OpenC.SH28.Workbench.v1'
PROBE='OpenC.Startup.Probe.v1'


def passive_frame_pixels(user,graphics,window,points):
    bounds=wintypes.RECT();assert user.GetWindowRect(window,ctypes.byref(bounds))
    width=bounds.right-bounds.left;height=bounds.bottom-bounds.top
    source=user.GetDCEx(window,None,3);assert source,'Frame readback DC unavailable'
    target=graphics.CreateCompatibleDC(source);bitmap=0;previous=0
    try:
        assert target
        bitmap=graphics.CreateCompatibleBitmap(source,width,height);assert bitmap
        previous=graphics.SelectObject(target,bitmap);assert previous
        assert graphics.BitBlt(target,0,0,width,height,source,0,0,0x00cc0020),'Passive frame copy failed'
        return {identifier:graphics.GetPixel(target,point[0]-bounds.left,point[1]-bounds.top) for identifier,point in points.items()}
    finally:
        if previous:graphics.SelectObject(target,previous)
        if bitmap:graphics.DeleteObject(bitmap)
        if target:graphics.DeleteDC(target)
        user.ReleaseDC(window,source)


class StartupObserver:
    def __init__(self,desktop,night,kind):
        self.desktop=desktop
        self.night=night
        self.kind=kind
        self.armed=threading.Event()
        self.stop=threading.Event()
        self.errors=[]
        self.windows={}
        self.events=[]
        self.console_windows=[]
        self.started=time.perf_counter()

    def install(self,owner):
        self.owner=owner
        self.thread=threading.Thread(target=self.observe,daemon=True)
        self.thread.start()
        assert self.armed.wait(5),'Startup observer was not installed before execution'
        assert not self.errors,self.errors

    def observe(self):
        user=ctypes.WinDLL('user32',use_last_error=True)
        graphics=ctypes.WinDLL('gdi32',use_last_error=True)
        dwm=ctypes.WinDLL('dwmapi',use_last_error=True)
        previous=self.desktop.user.GetThreadDesktop(self.desktop.kernel.GetCurrentThreadId())
        hook=None
        try:
            assert self.desktop.user.SetThreadDesktop(self.desktop.handle)
            self.desktop.user.SetThreadDpiAwarenessContext(ctypes.c_void_p(-4))
            native=self.desktop.windows(self.owner)
            for name in ('IsWindow','GetClassNameW','IsWindowVisible','GetDlgItem','GetClientRect','EnumDesktopWindows'):
                function=getattr(user,name);original=getattr(native.user,name);function.argtypes=original.argtypes;function.restype=original.restype
            install_scene_lookup(user)
            user.GetPropW.argtypes=[wintypes.HWND,wintypes.LPCWSTR];user.GetPropW.restype=ctypes.c_void_p
            user.GetDC.argtypes=[wintypes.HWND];user.GetDC.restype=wintypes.HDC
            user.GetDCEx.argtypes=[wintypes.HWND,wintypes.HRGN,wintypes.DWORD];user.GetDCEx.restype=wintypes.HDC
            user.MapWindowPoints.argtypes=[wintypes.HWND,wintypes.HWND,ctypes.POINTER(wintypes.POINT),wintypes.UINT];user.MapWindowPoints.restype=ctypes.c_int
            user.GetWindowRect.argtypes=[wintypes.HWND,ctypes.POINTER(wintypes.RECT)];user.GetWindowRect.restype=wintypes.BOOL
            user.ReleaseDC.argtypes=[wintypes.HWND,wintypes.HDC]
            user.PeekMessageW.argtypes=[ctypes.c_void_p,wintypes.HWND,wintypes.UINT,wintypes.UINT,wintypes.UINT]
            user.TranslateMessage.argtypes=[ctypes.c_void_p];user.DispatchMessageW.argtypes=[ctypes.c_void_p];user.DispatchMessageW.restype=ctypes.c_ssize_t
            graphics.GetPixel.argtypes=[wintypes.HDC,ctypes.c_int,ctypes.c_int];graphics.GetPixel.restype=wintypes.DWORD
            graphics.GetClipBox.argtypes=[wintypes.HDC,ctypes.POINTER(wintypes.RECT)];graphics.GetClipBox.restype=ctypes.c_int
            graphics.CreateCompatibleDC.argtypes=[wintypes.HDC];graphics.CreateCompatibleDC.restype=wintypes.HDC
            graphics.CreateCompatibleBitmap.argtypes=[wintypes.HDC,ctypes.c_int,ctypes.c_int];graphics.CreateCompatibleBitmap.restype=wintypes.HBITMAP
            graphics.SelectObject.argtypes=[wintypes.HDC,wintypes.HGDIOBJ];graphics.SelectObject.restype=wintypes.HGDIOBJ
            graphics.BitBlt.argtypes=[wintypes.HDC,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.HDC,ctypes.c_int,ctypes.c_int,wintypes.DWORD];graphics.BitBlt.restype=wintypes.BOOL
            graphics.DeleteObject.argtypes=[wintypes.HGDIOBJ];graphics.DeleteDC.argtypes=[wintypes.HDC]
            dwm.DwmGetWindowAttribute.argtypes=[wintypes.HWND,wintypes.DWORD,ctypes.c_void_p,wintypes.DWORD]
            dwm.DwmGetWindowAttribute.restype=ctypes.c_long
            callback_type=ctypes.WINFUNCTYPE(None,wintypes.HANDLE,wintypes.DWORD,wintypes.HWND,ctypes.c_long,ctypes.c_long,wintypes.DWORD,wintypes.DWORD)
            def attribute(window,key):
                value=wintypes.DWORD()
                assert dwm.DwmGetWindowAttribute(window,key,ctypes.byref(value),4)>=0
                return value.value
            def inspect(window,event=None):
                if not window or not user.IsWindow(window):
                    return
                name=ctypes.create_unicode_buffer(128)
                user.GetClassNameW(window,name,len(name))
                if name.value=='ConsoleWindowClass' and user.IsWindowVisible(window):
                    record={'hwnd':window,'pid':native.identity(window)['pid']}
                    if record not in self.console_windows:
                        self.console_windows.append(record)
                if name.value not in (CLASS,PROBE):
                    return
                if window not in self.windows:
                    if not native.owns(window):
                        return
                    self.windows[window]={'hwnd':window,'pid':native.identity(window)['pid'],'visible_samples':0,'presented_samples':0,'cloaked_samples':0,'ready_samples':0,'first_visible':None,'first_presented':None,'early_white_samples':0,'visibility_losses':[],'violations':[]}
                row=self.windows[window]
                if event is not None:
                    self.events.append({'window':window,'event':event,'ms':(time.perf_counter()-self.started)*1000})
                if not user.IsWindowVisible(window):
                    if row['first_presented'] is not None:
                        row['visibility_losses'].append({'event':event,'ms':(time.perf_counter()-self.started)*1000,'kind':'hidden'})
                    return
                row['visible_samples']+=1
                cloak=attribute(window,14)
                if row['first_visible'] is None:
                    row['first_visible']={'ms':(time.perf_counter()-self.started)*1000,'cloak':cloak,'ready':bool(user.GetPropW(window,READY))}
                if cloak&1:
                    if row['first_presented'] is not None:
                        row['visibility_losses'].append({'event':event,'ms':(time.perf_counter()-self.started)*1000,'kind':'recloaked'})
                    row['cloaked_samples']+=1
                    return
                row['presented_samples']+=1
                frame={'ms':(time.perf_counter()-self.started)*1000,'ready':bool(user.GetPropW(window,READY)),'cloak':cloak,'dark':attribute(window,20) if self.kind!='probe' else 1,'pixels':{}}
                if frame['ready']:
                    row['ready_samples']+=1
                chrome=0x20242c if self.night else 0xf6f7fb
                paper=0x151922 if self.night else 0xffffff
                targets=[(0,chrome)] if self.kind=='probe' else [(0,chrome),(200,paper),(201,0x10172a if self.kind=='editor' else paper),(203,paper),(214,chrome)]
                problems=[]
                if not frame['ready']:
                    problems.append('presented-before-ready')
                if self.kind!='probe' and frame['dark']!=int(self.night):
                    problems.append('wrong-caption-theme')
                points={}
                for identifier,expected in targets:
                    control=(user.GetDlgItem(window,299) or window) if identifier==0 else user.GetDlgItem(window,identifier)
                    if control and row['first_presented'] is not None and user.GetPropW(control,'SysSetRedraw'):
                        frame['pixels'][str(identifier)]={'redraw_suspended':True}
                        continue
                    if not control or not user.IsWindowVisible(control):
                        problems.append('missing-control-'+str(identifier));continue
                    rectangle=wintypes.RECT();assert user.GetClientRect(control,ctypes.byref(rectangle))
                    horizontal=1 if identifier==0 else max(1,rectangle.right-3)
                    vertical=1 if identifier==0 else 2
                    if identifier==203:
                        horizontal=2;vertical=max(2,rectangle.bottom-3)
                    point=wintypes.POINT(horizontal,vertical);user.MapWindowPoints(control,None,ctypes.byref(point),1)
                    points[identifier]=(point.x,point.y)
                colors=passive_frame_pixels(user,graphics,window,points)
                for identifier,expected in targets:
                    if identifier not in points:continue
                    color=colors[identifier]
                    rgb=((color&255)<<16)|(color&65280)|((color>>16)&255)
                    frame['pixels'][str(identifier)]={'actual':hex(rgb),'expected':hex(expected),'available':color!=0xffffffff}
                    if not frame['ready'] and color==0xffffff:
                        row['early_white_samples']+=1
                    if color==0xffffffff:
                        problems.append('unavailable-first-surface-'+str(identifier))
                    elif rgb!=expected:
                        problems.append('wrong-color-'+str(identifier))
                if row['first_presented'] is None:
                    row['first_presented']=frame
                if problems and len(row['violations'])<20:
                    row['violations'].append({'problems':problems,'frame':frame})
            def event_callback(hook,event,window,object_id,child_id,thread,milliseconds):
                try:
                    if object_id==0 and child_id==0:
                        inspect(window,event)
                except BaseException as error:
                    self.errors.append(traceback.format_exc())
            callback=callback_type(event_callback)
            user.SetWinEventHook.argtypes=[wintypes.DWORD,wintypes.DWORD,wintypes.HMODULE,callback_type,wintypes.DWORD,wintypes.DWORD,wintypes.DWORD]
            user.SetWinEventHook.restype=wintypes.HANDLE
            user.UnhookWinEvent.argtypes=[wintypes.HANDLE]
            hook=user.SetWinEventHook(0x8000,0x8018,None,callback,0,0,2)
            assert hook
            self.armed.set()
            message=ctypes.create_string_buffer(48)
            enumeration=native.callback(lambda window,parameter:(inspect(window),True)[1])
            while not self.stop.is_set():
                while user.PeekMessageW(message,None,0,0,1):
                    user.TranslateMessage(message);user.DispatchMessageW(message)
                ctypes.set_last_error(0)
                result=user.EnumDesktopWindows(self.desktop.handle,enumeration,0)
                if not result and ctypes.get_last_error():
                    raise ctypes.WinError(ctypes.get_last_error())
                time.sleep(.001)
        except BaseException as error:
            self.errors.append(traceback.format_exc());self.armed.set()
        finally:
            if hook:
                user.UnhookWinEvent(hook)
            assert self.desktop.user.SetThreadDesktop(previous)

    def close(self):
        self.stop.set();self.thread.join(5)
        assert not self.thread.is_alive() and not self.errors,self.errors


def probe_child():
    user=ctypes.WinDLL('user32');graphics=ctypes.WinDLL('gdi32');kernel=ctypes.WinDLL('kernel32')
    callback_type=ctypes.WINFUNCTYPE(ctypes.c_ssize_t,wintypes.HWND,wintypes.UINT,wintypes.WPARAM,wintypes.LPARAM)
    class WindowClass(ctypes.Structure):
        _fields_=[('size',wintypes.UINT),('style',wintypes.UINT),('procedure',callback_type),('class_extra',ctypes.c_int),('window_extra',ctypes.c_int),('instance',wintypes.HINSTANCE),('icon',wintypes.HICON),('cursor',wintypes.HANDLE),('brush',wintypes.HBRUSH),('menu',wintypes.LPCWSTR),('name',wintypes.LPCWSTR),('small_icon',wintypes.HICON)]
    user.DefWindowProcW.argtypes=[wintypes.HWND,wintypes.UINT,wintypes.WPARAM,wintypes.LPARAM];user.DefWindowProcW.restype=ctypes.c_ssize_t
    callback=callback_type(lambda window,message,first,second:user.DefWindowProcW(window,message,first,second))
    graphics.CreateSolidBrush.argtypes=[wintypes.DWORD];graphics.CreateSolidBrush.restype=wintypes.HBRUSH
    kernel.GetModuleHandleW.restype=wintypes.HINSTANCE
    white=graphics.CreateSolidBrush(0xffffff);dark=graphics.CreateSolidBrush(0x2c2420)
    entry=WindowClass();entry.size=ctypes.sizeof(entry);entry.procedure=callback;entry.instance=kernel.GetModuleHandleW(None);entry.brush=white;entry.name=PROBE
    user.RegisterClassExW.argtypes=[ctypes.POINTER(WindowClass)];assert user.RegisterClassExW(ctypes.byref(entry))
    user.CreateWindowExW.argtypes=[wintypes.DWORD,wintypes.LPCWSTR,wintypes.LPCWSTR,wintypes.DWORD,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.HWND,wintypes.HMENU,wintypes.HINSTANCE,ctypes.c_void_p];user.CreateWindowExW.restype=wintypes.HWND
    window=user.CreateWindowExW(0,PROBE,'Owned startup negative control',0x00cf0000,40,40,700,400,None,None,entry.instance,None);assert window
    dwm=ctypes.WinDLL('dwmapi');dwm.DwmSetWindowAttribute.argtypes=[wintypes.HWND,wintypes.DWORD,ctypes.c_void_p,wintypes.DWORD]
    enabled=wintypes.DWORD(1);assert dwm.DwmSetWindowAttribute(window,3,ctypes.byref(enabled),4)>=0
    assert dwm.DwmSetWindowAttribute(window,13,ctypes.byref(enabled),4)>=0
    user.ShowWindow.argtypes=[wintypes.HWND,ctypes.c_int];user.ShowWindow(window,5)
    user.RedrawWindow.argtypes=[wintypes.HWND,ctypes.c_void_p,wintypes.HANDLE,wintypes.UINT];user.RedrawWindow(window,None,None,1413)
    graphics.GdiFlush()
    user.GetDC.argtypes=[wintypes.HWND];user.GetDC.restype=wintypes.HDC;user.ReleaseDC.argtypes=[wintypes.HWND,wintypes.HDC]
    user.PeekMessageW.argtypes=[ctypes.c_void_p,wintypes.HWND,wintypes.UINT,wintypes.UINT,wintypes.UINT]
    user.FillRect.argtypes=[wintypes.HDC,ctypes.POINTER(wintypes.RECT),wintypes.HBRUSH]
    user.GetClientRect.argtypes=[wintypes.HWND,ctypes.POINTER(wintypes.RECT)]
    user.SetPropW.argtypes=[wintypes.HWND,wintypes.LPCWSTR,wintypes.HANDLE]
    rectangle=wintypes.RECT();user.GetClientRect(window,ctypes.byref(rectangle));dc=user.GetDC(window);user.FillRect(dc,ctypes.byref(rectangle),white);graphics.GdiFlush();user.ReleaseDC(window,dc)
    disabled=wintypes.DWORD(0);assert dwm.DwmSetWindowAttribute(window,13,ctypes.byref(disabled),4)>=0
    message=ctypes.create_string_buffer(48);begin=time.perf_counter();changed=False
    while time.perf_counter()-begin<.5:
        while user.PeekMessageW(message,None,0,0,1):
            user.TranslateMessage(message);user.DispatchMessageW(message)
        if not changed and time.perf_counter()-begin>.15:
            rectangle=wintypes.RECT();user.GetClientRect(window,ctypes.byref(rectangle));dc=user.GetDC(window);user.FillRect(dc,ctypes.byref(rectangle),dark);graphics.GdiFlush();user.ReleaseDC(window,dc);user.SetPropW(window,READY,1);changed=True
        time.sleep(.001)
    user.DestroyWindow.argtypes=[wintypes.HWND];user.DestroyWindow(window)
    graphics.DeleteObject.argtypes=[wintypes.HANDLE];graphics.DeleteObject(white);graphics.DeleteObject(dark)


def scenario(executable,output,night,kind,source=None,baseline=False):
    output.mkdir(parents=True,exist_ok=False)
    environment=isolated_environment(output/'state')
    ini=Path(environment['LOCALAPPDATA'])/'OpenC/workbench-v1.ini';ini.parent.mkdir(parents=True,exist_ok=True);ini.write_text('[DesignV1]\nnight='+str(int(night))+'\n')
    if kind=='probe':
        command=[sys.executable,Path(__file__).resolve(),'--probe-child']
    elif kind=='reader':
        command=[executable,'docs','--gui']
    else:
        command=[executable,'edit','--new-window']+([source] if source else [])
    with GuiDesktop() as desktop:
        observer=StartupObserver(desktop,night,kind)
        try:
            with desktop.process(command,output,environment,output/'owner',before_resume=observer.install) as owner:
                assert owner.record.get('observer_installed_before_execution') and owner.record.get('job_assigned_before_execution')
                if kind=='probe':
                    deadline=time.perf_counter()+10
                    while time.perf_counter()<deadline and not any(row['ready_samples'] for row in observer.windows.values()):
                        assert not observer.errors,observer.errors
                        time.sleep(.001)
                    observer.close()
                    assert owner.wait(10)==0
                else:
                    deadline=time.perf_counter()+(30 if source and source.stat().st_size>65536 else 10)
                    while time.perf_counter()<deadline and not any(row['first_presented'] for row in observer.windows.values()):
                        assert not observer.errors,observer.errors
                        assert owner.poll() is None,owner.poll()
                        time.sleep(.005)
                    assert any(row['first_presented'] for row in observer.windows.values()),'No first presentation observed'
                    time.sleep(2)
                    observer.close()
                    native=desktop.windows(owner)
                    for window,row in observer.windows.items():
                        assert native.owns(window)
                        native.message(window,0)
                        desktop.capture(native,window,output/'settled.png')
                        native.post(window,16)
                    assert owner.wait(15)==0
        finally:
            if hasattr(observer,'thread'):
                observer.close()
            report={'status':'FAIL','night':night,'kind':kind,'source_bytes':source.stat().st_size if source else 0,'observer_before_resume':observer.armed.is_set(),'scope':'pre-execution WinEvent SHOW hooks and passive frame-DC backing pixels at mapped control coordinates from first application-uncloaked visibility; not physical compositor capture','private_desktop':True,'desktop_switched':False,'cursor_moved':False,'windows':list(observer.windows.values()),'events':observer.events,'errors':observer.errors}
            (output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    assert observer.windows and not observer.errors
    rows=list(observer.windows.values());violations=[item for row in rows for item in row['violations']]
    if kind=='probe':
        assert any('wrong-color-0' in item['problems'] for item in violations),'Observer failed to catch deliberate early white frame'
        assert any(row['early_white_samples'] for row in rows),'Observer did not sample the deliberate pre-ready white surface'
    elif not baseline:
        assert len(rows)==1,'Transient or recreated OpenC top-level window during launch'
        assert not violations,violations[:2]
        assert not any(row['visibility_losses'] for row in rows),'OpenC disappeared or recloaked after first presentation'
        assert all(row['first_presented'] and row['presented_samples']>=10 for row in rows)
        assert any(event['event']==0x8002 for event in observer.events),'No initial SHOW event observed'
    report['status']='OBSERVED' if baseline else 'PASS'
    (output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    return report


def verify(executable,output,baseline=False):
    output.mkdir(parents=True,exist_ok=False)
    report={'status':'FAIL','sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),'cases':[]}
    try:
        report['negative_control']=scenario(executable,output/'negative-control',True,'probe')
        source=output/'startup.p';source.write_text('import system.io;\ni32 main() {io.println("STARTUP");return 0;}\n'+('// startup scroll surface\n'*300),encoding='utf-8')
        large=output/'large.p';large.write_text('// startup Unicode π 世界 🙂 and ordinary identifier_names 0123456789\n'*12000,encoding='utf-8')
        for night in (False,True):
            for attempt,(kind,path) in enumerate((('editor',None),('editor',source),('editor',large),('reader',None))):
                result=scenario(executable,output/(str(int(night))+'-'+str(attempt)),night,kind,path,baseline)
                report['cases'].append(result)
        report['status']='OBSERVED' if baseline else 'PASS'
    finally:
        (output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    return report


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable',type=Path)
    parser.add_argument('--output',type=Path)
    parser.add_argument('--baseline',action='store_true')
    parser.add_argument('--probe-child',action='store_true')
    arguments=parser.parse_args()
    if arguments.probe_child:
        probe_child()
    else:
        assert arguments.executable and arguments.output
        print(json.dumps(verify(arguments.executable.resolve(strict=True),arguments.output.resolve(),arguments.baseline),indent=2))
