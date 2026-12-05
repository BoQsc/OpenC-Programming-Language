"""Opt-in active-monitor capture; only test windows and a neutral backdrop are shown."""
import ctypes
import argparse
from ctypes import wintypes
from contextlib import ExitStack
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import sys
import threading
import time
import uuid

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'compiler/selfhost'))
from verify_sh29_reference import OwnedProcess,isolated_environment
from verify_sh29_gui import Windows

parser=argparse.ArgumentParser();parser.add_argument('--executable',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);parser.add_argument('--kind',choices=['editor','reader'],default='editor');parser.add_argument('--capture',choices=['ddagrab','wgc'],default='ddagrab');arguments=parser.parse_args()
OUTPUT=arguments.output.resolve()
OUTPUT.mkdir(exist_ok=False)
EXE=arguments.executable.resolve(strict=True)
FFMPEG=shutil.which('ffmpeg');assert FFMPEG
USER=ctypes.WinDLL('user32',use_last_error=True)
USER.SetThreadDpiAwarenessContext.argtypes=[ctypes.c_void_p];USER.SetThreadDpiAwarenessContext.restype=ctypes.c_void_p
USER.SetThreadDpiAwarenessContext(ctypes.c_void_p(-4))
USER.SetWindowPos.argtypes=[wintypes.HWND,wintypes.HWND,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.UINT]
WIDTH,HEIGHT=USER.GetSystemMetrics(0),USER.GetSystemMetrics(1)
assert USER.GetSystemMetrics(80)==1,'Capture requires an explicitly selected monitor'


def input_stamp():
    state=(wintypes.DWORD*2)(8,0)
    assert USER.GetLastInputInfo(state)
    return state[1]


class Backdrop:
    def __init__(self):
        self.ready=threading.Event();self.window=0;self.marker=0;self.errors=[];self.stage=0;self.label='Light: initial normal window'
        self.thread=threading.Thread(target=self.run,daemon=True);self.thread.start()
        assert self.ready.wait(5) and self.window and not self.errors,self.errors

    def run(self):
        user=ctypes.WinDLL('user32',use_last_error=True);graphics=ctypes.WinDLL('gdi32');kernel=ctypes.WinDLL('kernel32');dwm=ctypes.WinDLL('dwmapi')
        callback_type=ctypes.WINFUNCTYPE(ctypes.c_ssize_t,wintypes.HWND,wintypes.UINT,wintypes.WPARAM,wintypes.LPARAM)
        class WindowClass(ctypes.Structure):
            _fields_=[('size',wintypes.UINT),('style',wintypes.UINT),('procedure',callback_type),('class_extra',ctypes.c_int),('window_extra',ctypes.c_int),('instance',wintypes.HINSTANCE),('icon',wintypes.HICON),('cursor',wintypes.HANDLE),('brush',wintypes.HBRUSH),('menu',wintypes.LPCWSTR),('name',wintypes.LPCWSTR),('small_icon',wintypes.HICON)]
        user.SetThreadDpiAwarenessContext.argtypes=[ctypes.c_void_p];user.SetThreadDpiAwarenessContext(ctypes.c_void_p(-4))
        user.DefWindowProcW.argtypes=[wintypes.HWND,wintypes.UINT,wintypes.WPARAM,wintypes.LPARAM];user.DefWindowProcW.restype=ctypes.c_ssize_t
        user.CreateWindowExW.argtypes=[wintypes.DWORD,wintypes.LPCWSTR,wintypes.LPCWSTR,wintypes.DWORD,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.HWND,wintypes.HMENU,wintypes.HINSTANCE,ctypes.c_void_p];user.CreateWindowExW.restype=wintypes.HWND
        user.RegisterClassExW.argtypes=[ctypes.POINTER(WindowClass)]
        user.BeginPaint.argtypes=[wintypes.HWND,ctypes.c_void_p];user.BeginPaint.restype=wintypes.HDC
        user.EndPaint.argtypes=[wintypes.HWND,ctypes.c_void_p]
        user.FillRect.argtypes=[wintypes.HDC,ctypes.POINTER(wintypes.RECT),wintypes.HBRUSH]
        user.DrawTextW.argtypes=[wintypes.HDC,wintypes.LPCWSTR,ctypes.c_int,ctypes.POINTER(wintypes.RECT),wintypes.UINT]
        user.RedrawWindow.argtypes=[wintypes.HWND,ctypes.c_void_p,wintypes.HANDLE,wintypes.UINT]
        user.DestroyWindow.argtypes=[wintypes.HWND];user.ShowWindow.argtypes=[wintypes.HWND,ctypes.c_int]
        user.SetLayeredWindowAttributes.argtypes=[wintypes.HWND,wintypes.DWORD,ctypes.c_ubyte,wintypes.DWORD];user.SetLayeredWindowAttributes.restype=wintypes.BOOL
        graphics.CreateSolidBrush.argtypes=[wintypes.DWORD];graphics.CreateSolidBrush.restype=wintypes.HBRUSH
        graphics.DeleteObject.argtypes=[wintypes.HANDLE];graphics.SetTextColor.argtypes=[wintypes.HDC,wintypes.DWORD];graphics.SetBkMode.argtypes=[wintypes.HDC,ctypes.c_int]
        kernel.GetModuleHandleW.restype=wintypes.HINSTANCE
        brush=graphics.CreateSolidBrush(0x4c4038)
        def procedure(window,message,first,second):
            if message==15:
                paint=ctypes.create_string_buffer(80);dc=user.BeginPaint(window,paint)
                if window==self.marker:
                    marker=graphics.CreateSolidBrush((32+self.stage*17)|(160<<8)|(91<<16));rectangle=wintypes.RECT(0,0,32,24)
                    user.FillRect(dc,ctypes.byref(rectangle),marker);graphics.DeleteObject(marker);user.EndPaint(window,paint);return 0
                rectangle=wintypes.RECT(0,0,WIDTH,HEIGHT);user.FillRect(dc,ctypes.byref(rectangle),brush)
                marker=graphics.CreateSolidBrush((32+self.stage*17)|(160<<8)|(91<<16))
                rectangle=wintypes.RECT(12,HEIGHT-30,44,HEIGHT-6);user.FillRect(dc,ctypes.byref(rectangle),marker);graphics.DeleteObject(marker)
                rectangle=wintypes.RECT(58,HEIGHT-34,WIDTH-12,HEIGHT-2)
                graphics.SetTextColor(dc,0xffffff);graphics.SetBkMode(dc,1)
                text='OpenC actual desktop-frame audit | '+self.label+' | Esc aborts'
                user.DrawTextW(dc,text,-1,ctypes.byref(rectangle),0x24)
                user.EndPaint(window,paint);return 0
            if message==0x8001:
                user.RedrawWindow(window,None,None,0x101);return 0
            if message==16:user.DestroyWindow(window);return 0
            if message==2:user.PostQuitMessage(0);return 0
            return user.DefWindowProcW(window,message,first,second)
        callback=callback_type(procedure)
        entry=WindowClass();entry.size=ctypes.sizeof(entry);entry.procedure=callback;entry.instance=kernel.GetModuleHandleW(None);entry.brush=brush;entry.name='OpenC.FrameAudit.Backdrop.'+uuid.uuid4().hex
        try:
            assert user.RegisterClassExW(ctypes.byref(entry))
            self.window=user.CreateWindowExW(0x08080088,entry.name,'OpenC neutral recording backdrop',0x80000000,0,0,WIDTH,HEIGHT,None,None,entry.instance,None)
            assert self.window
            assert user.SetLayeredWindowAttributes(self.window,0,255,2)
            self.marker=user.CreateWindowExW(0x08000088,entry.name,'OpenC capture stage marker',0x80000000,12,HEIGHT-30,32,24,None,None,entry.instance,None)
            assert self.marker
            user.ShowWindow(self.window,4);user.RedrawWindow(self.window,None,None,0x101);dwm.DwmFlush()
            user.ShowWindow(self.marker,4);user.RedrawWindow(self.marker,None,None,0x101)
            self.ready.set()
            message=ctypes.create_string_buffer(48)
            while user.GetMessageW(message,None,0,0)>0:user.TranslateMessage(message);user.DispatchMessageW(message)
        except BaseException as error:self.errors.append(repr(error));self.ready.set()
        finally:graphics.DeleteObject(brush)

    def mark(self,native,stage,label,window):
        iconic=bool(native.user.IsIconic(window))
        if not native.user.IsIconic(window):
            assert native.user.SetWindowPos(self.window,window,0,0,0,0,0x13)
        self.stage=stage;self.label=label
        assert native.user.GetWindowLongPtrW(self.marker,-8)==0,'Capture marker must not join the application animation group'
        native.user.ShowWindow(self.marker,4)
        native.user.SendMessageTimeoutW(self.window,0x8001,0,0,2,1000,ctypes.byref(ctypes.c_size_t()))
        assert native.user.SetWindowPos(self.marker,wintypes.HWND(-1),0,0,0,0,0x13)
        native.user.SendMessageTimeoutW(self.marker,0x8001,0,0,2,1000,ctypes.byref(ctypes.c_size_t()))
        ctypes.WinDLL('dwmapi').DwmFlush()
        assert bool(native.user.IsIconic(window))==iconic,'The stage marker must not change application state'

    def close(self):
        USER.PostMessageW.argtypes=[wintypes.HWND,wintypes.UINT,wintypes.WPARAM,wintypes.LPARAM]
        if self.window:USER.PostMessageW(self.window,16,0,0)
        self.thread.join(3)
        assert not self.thread.is_alive() and not self.errors,self.errors


report={'status':'FAIL','sha256':hashlib.sha256(EXE.read_bytes()).hexdigest(),'capture':arguments.capture+' of actual active monitor; lossless RGB master','physical_size':[WIDTH,HEIGHT],'requested_fps':60,'neutral_backdrop':True,'mouse_recorded':False,'topmost_test_windows':True,'peek_excluded_for_test_windows':True,'hover_tooltips_disabled_for_test_windows':True,'kind':arguments.kind,'stage_shapes':{},'events':[]}
report['recorder_sha256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
animation=(wintypes.DWORD*2)(8,0);assert USER.SystemParametersInfoW(0x48,8,animation,0)
report['system_minimize_animations']=bool(animation[1])
report['stage_marker_owned']=False
backdrop=None;recorder=None;windows=[]
try:
    with ExitStack() as stack:
        for theme,night in [('Light',False),('Night',True)]:
            directory=OUTPUT/theme.lower();directory.mkdir()
            environment=isolated_environment(directory/'state')
            ini=Path(environment['LOCALAPPDATA'])/'OpenC/workbench-v1.ini';ini.parent.mkdir(parents=True,exist_ok=True);ini.write_text('[DesignV1]\nnight='+str(int(night))+'\n')
            source=directory/'frame-demo.p';source.write_text('import system.io;\n\ni32 main() {\n    io.println("Transition frame audit");\n    return 0;\n}\n')
            command=[EXE,'docs','--gui'] if arguments.kind=='reader' else [EXE,'edit','--new-window',source]
            owner=stack.enter_context(OwnedProcess(command,directory,environment,directory/'owner'))
            native=Windows(owner)
            window=native.wait(lambda:next(iter(native.find(arguments.kind=='reader')),None),'minimized test editor')['hwnd']
            native.wait(lambda:bool(native.text(native.control(window,200))),'ready')
            native.user.GetPropW.argtypes=[wintypes.HWND,wintypes.LPCWSTR];native.user.GetPropW.restype=ctypes.c_void_p
            native_transitions=bool(native.user.GetPropW(window,'OpenC.Transitions.Native.v1'))
            report.setdefault('native_transition_windows',[]).append(native_transitions)
            native.dwm.DwmSetWindowAttribute.argtypes=[wintypes.HWND,wintypes.DWORD,ctypes.c_void_p,wintypes.DWORD]
            excluded=wintypes.DWORD(1);assert native.dwm.DwmSetWindowAttribute(window,12,ctypes.byref(excluded),4)>=0
            native.message(native.control(window,200),207,1)
            for popup in native.windows():
                if popup['class'].lower()=='tooltips_class32':native.message(popup['hwnd'],1025,0)
            native.user.SetWindowPos.argtypes=[wintypes.HWND,wintypes.HWND,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.UINT]
            native.user.ShowWindow.argtypes=[wintypes.HWND,ctypes.c_int];native.user.SetForegroundWindow.argtypes=[wintypes.HWND]
            native.user.IsZoomed.argtypes=[wintypes.HWND];native.user.IsZoomed.restype=wintypes.BOOL
            windows.append((theme,owner,native,window))
        deadline=time.monotonic()+60
        stamp=input_stamp();idle_since=time.monotonic()
        while time.monotonic()-idle_since<2:
            if time.monotonic()>deadline:raise RuntimeError('No idle capture interval; test windows stayed minimized')
            current=input_stamp()
            if current!=stamp:stamp=current;idle_since=time.monotonic()
            time.sleep(.02)
        backdrop=Backdrop()
        def wait(seconds):
            deadline=time.perf_counter()+seconds
            while time.perf_counter()<deadline:
                if USER.GetAsyncKeyState(27)&0x8000:raise RuntimeError('Aborted by Escape')
                if input_stamp()!=stamp:raise RuntimeError('Capture interrupted by real user input; recording is not valid evidence')
                if backdrop is not None and backdrop.marker:assert USER.SetWindowPos(backdrop.marker,wintypes.HWND(-1),0,0,0,0,0x213)
                time.sleep(.005)
        def show(item):
            theme,owner,native,window=item
            assert native.user.SetWindowPos(window,wintypes.HWND(-1),90,70,min(1160,WIDTH-140),min(800,HEIGHT-120),0x10)
            native.user.ShowWindow(window,9);native.user.SetForegroundWindow(window)
            assert native.user.SetWindowPos(window,wintypes.HWND(-1),90,70,min(1160,WIDTH-140),min(800,HEIGHT-120),0x10)
            wait(.2)
            assert native.user.GetWindowLongPtrW(window,-20)&8,'Test window must be above the privacy backdrop'
            assert not native.user.IsIconic(window) and not native.application_cloaked(window)
        def shape(native,window):
            if native.user.IsIconic(window):return {'minimized':True,'bounds':None,'client_origin':None}
            native.user.ClientToScreen.argtypes=[wintypes.HWND,ctypes.POINTER(wintypes.POINT)]
            bounds=wintypes.RECT();assert native.user.GetWindowRect(window,ctypes.byref(bounds))
            origin=wintypes.POINT(0,0);assert native.user.ClientToScreen(window,ctypes.byref(origin))
            client=wintypes.RECT();assert native.user.GetClientRect(window,ctypes.byref(client))
            return {'minimized':False,'bounds':[bounds.left,bounds.top,bounds.right,bounds.bottom],'client_origin':[origin.x,origin.y],'client_size':[client.right,client.bottom],
                    'geometry_transactions':native.user.GetPropW(window,'OpenC.Paint.Geometry.Count.v1') or 0,
                    'geometry_max_ms':(native.user.GetPropW(window,'OpenC.Paint.Geometry.Max.v1') or 1)-1,
                    'geometry_open':bool(native.user.GetPropW(window,'OpenC.Paint.Transaction.v1'))}
        show(windows[0])
        backdrop.mark(windows[0][2],0,'Light: initial normal window',windows[0][3])
        report['stage_shapes']['0']=shape(windows[0][2],windows[0][3])
        graph=f'ddagrab=output_idx=0:framerate=60:draw_mouse=0:video_size={WIDTH}x{HEIGHT},hwdownload,format=bgra'
        if arguments.capture=='wgc':graph='gfxcapture=monitor_idx=0:max_framerate=60:capture_cursor=0:display_border=0,hwdownload,format=bgra'
        command=[FFMPEG,'-hide_banner','-nostdin','-loglevel','info','-stats_period','0.05','-progress',str(OUTPUT/'progress.txt'),'-f','lavfi','-i',graph,'-t','10','-an','-vf','format=bgr0','-c:v','libx264rgb','-crf','0','-preset','ultrafast','-tune','zerolatency','-threads','2','-fps_mode','passthrough',str(OUTPUT/'desktop-lossless.mkv')]
        recorder=OwnedProcess(command,OUTPUT,dict(os.environ),OUTPUT/'recorder');recorder.__enter__()
        deadline=time.perf_counter()+5
        while time.perf_counter()<deadline:
            if recorder.poll() is not None:raise RuntimeError('Desktop recorder exited: '+(OUTPUT/'recorder/stderr.bin').read_text(errors='replace')[-2500:])
            progress=OUTPUT/'progress.txt'
            if progress.exists() and 'frame=' in progress.read_text(errors='replace'):break
            wait(.02)
        else:raise RuntimeError('Desktop capture did not start promptly')
        wait(.25)
        stage=0
        for theme_index,item in enumerate(windows):
            theme,owner,native,window=item
            if theme_index:
                stage+=1;backdrop.mark(native,stage,theme+': initial normal window',window)
                previous=windows[theme_index-1];previous[2].user.ShowWindow(previous[3],0)
                show(item);report['stage_shapes'][str(stage)]=shape(native,window);wait(.3)
            for name,command_id in [('maximize',0xf030),('restore from maximize',0xf120),('minimize',0xf020),('restore from minimize',0xf120)]:
                stage+=1;backdrop.mark(native,stage,theme+': '+name,window)
                before=time.perf_counter();native.post(window,274,command_id)
                report['events'].append({'theme':theme,'action':name,'stage':stage,'post_perf_counter':before,'marker_rgb':[32+stage*17,160,91]})
                wait(.65);report['stage_shapes'][str(stage)]=shape(native,window)
        assert recorder.wait(10)==0,(OUTPUT/'recorder/stderr.bin').read_text(errors='replace')[-2000:]
        recorder.__exit__(None,None,None);recorder=None
        with (OUTPUT/'desktop-lossless.mkv').open('rb') as movie:report['recording_sha256']=hashlib.file_digest(movie,'sha256').hexdigest()
        report['status']='RECORDED'
finally:
    if recorder is not None:recorder.close()
    for theme,owner,native,window in windows:
        if owner.handle is not None and owner.poll() is None:
            try:native.post(window,16);owner.wait(2)
            except BaseException:pass
    if backdrop is not None:backdrop.close()
    (OUTPUT/'recording.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2))
