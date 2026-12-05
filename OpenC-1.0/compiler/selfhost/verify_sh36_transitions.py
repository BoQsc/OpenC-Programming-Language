"""Check synchronous native state/paint invariants; not compositor-frame proof."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
import struct
from pathlib import Path
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment


def selected(native, editor):
    kernel = native.owner.kernel
    kernel.VirtualAllocEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD, wintypes.DWORD]
    kernel.VirtualAllocEx.restype = ctypes.c_void_p
    kernel.VirtualFreeEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD]
    kernel.ReadProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
    remote = kernel.VirtualAllocEx(native.owner.handle, None, 8, 0x3000, 4)
    assert remote
    try:
        native.message(editor, 1076, 0, remote)
        data = ctypes.create_string_buffer(8)
        count = ctypes.c_size_t()
        assert kernel.ReadProcessMemory(native.owner.handle, remote, data, 8, ctypes.byref(count)) and count.value == 8
        return list(struct.unpack('<ii', data.raw))
    finally:
        assert kernel.VirtualFreeEx(native.owner.handle, remote, 0, 0x8000)


def verify(executable,output):
    output.mkdir(parents=True,exist_ok=False)
    source=output/'transition-世界.p'
    body='import system.io;\ni32 main() {io.println("Transition state");return 0;}\n'+'// preserve document\n'*300
    source.write_text(body,encoding='utf-8')
    report={'status':'FAIL','sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),'scope':'native window state, completed paint and document invariants, not physical frames','private_desktop':True,'desktop_switched':False,'cases':[]}
    try:
        for night in (False,True):
            for reader in (False,True):
                directory=output/(str(int(night))+'-'+('reader' if reader else 'editor'));directory.mkdir()
                environment=isolated_environment(directory/'state')
                ini=Path(environment['LOCALAPPDATA'])/'OpenC/workbench-v1.ini';ini.parent.mkdir(parents=True,exist_ok=True);ini.write_text('[DesignV1]\nnight='+str(int(night))+'\n')
                arguments=['docs','--gui'] if reader else ['edit','--new-window',source]
                with GuiDesktop() as desktop,desktop.process([executable,*arguments],directory,environment,directory/'owner') as owner:
                    native=desktop.windows(owner)
                    window=native.wait(lambda:next(iter(native.find(reader)),None),'transition window')['hwnd']
                    identity=native.identity(window)
                    native.user.IsZoomed.argtypes=[wintypes.HWND];native.user.IsZoomed.restype=wintypes.BOOL
                    native.user.GetUpdateRect.argtypes=[wintypes.HWND,ctypes.c_void_p,wintypes.BOOL];native.user.GetUpdateRect.restype=wintypes.BOOL
                    editor=native.control(window,200)
                    native.wait(lambda:bool(native.text(editor)),'document')
                    before=native.text(editor)
                    native.user.GetPropW.argtypes=[wintypes.HWND,wintypes.LPCWSTR];native.user.GetPropW.restype=ctypes.c_void_p
                    native.wait(lambda:bool(native.user.GetPropW(window,'OpenC.Presentation.Ready.v1')),'initialized presentation')
                    native.wait(lambda:bool(native.user.GetPropW(window,'OpenC.Transitions.Native.v1')),'native Windows transitions restored after first presentation')
                    if not reader:native.wait(lambda:native.text(native.control(window,204))=='Opened','loaded source')
                    native.wait(lambda:all(not native.user.GetUpdateRect(native.control(window,identifier),None,False) for identifier in (200,201,203)),'initial paint')
                    extended=native.user.GetWindowLongPtrW(window,-20)
                    assert extended&0x02000000,'The native frame must own the complete descendant buffer'
                    scene=native.user.GetDlgItem(window,299)
                    assert scene and native.owns(scene)
                    assert not native.user.GetWindowLongPtrW(scene,-20)&0x02080000,'The scene must not own a competing buffer or separate layered surface'
                    native.user.GetClassLongPtrW.argtypes=[wintypes.HWND,ctypes.c_int];native.user.GetClassLongPtrW.restype=ctypes.c_size_t
                    assert native.user.GetClassLongPtrW(window,-26)&3==3,'Resize must redraw the complete scene instead of preserving stale client pixels'
                    assert not extended&0x00080000,'The root must remain an ordinary native window'
                    native.user.SetWindowPos.argtypes=[wintypes.HWND,wintypes.HWND,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.UINT]
                    native.user.SetWindowPos.restype=wintypes.BOOL
                    assert native.user.SetWindowPos(window,None,-220,-160,1100,760,0x14)
                    bounds=wintypes.RECT();assert native.user.GetWindowRect(window,ctypes.byref(bounds))
                    assert bounds.left<0 and bounds.top<0,'Negative restore coordinates were not exercised'
                    report['negative_screen_coordinates_tested']=True
                    for attempt in range(12):
                        assert native.user.SetWindowPos(window,None,-220,-160,1100,760,0x14)
                        assert native.user.SetWindowPos(window,None,0,0,0,0,0x37)
                        native.wait(lambda:not native.user.GetPropW(window,'OpenC.Paint.Transaction.v1'),'no-op geometry releases paint transaction',timeout=.15)
                    report['no_op_geometry_tested']=True
                    time.sleep(.5)
                    native.post(editor,177,2,5)
                    native.wait(lambda:selected(native,editor)==[2,5],'posted selection after formatting')
                    selection=selected(native,editor)
                    assert selection==[2,5],selection
                    caption=wintypes.DWORD();assert native.dwm.DwmGetWindowAttribute(window,20,ctypes.byref(caption),4)>=0
                    assert caption.value==int(night)
                    steps=[]
                    report['cases'].append({'night':night,'reader':reader,'root_identity_preserved':True,'steps':steps})
                    for command,state in [(0xf030,'max'),(0xf120,'normal'),(0xf020,'min'),(0xf120,'normal'),(0xf030,'max'),(0xf020,'min'),(0xf120,'max'),(0xf120,'normal')]:
                        begin=time.perf_counter()
                        transactions=native.user.GetPropW(window,'OpenC.Paint.Geometry.Count.v1') or 0
                        try:native.message(window,274,command)
                        except BaseException:
                            report['failure']={'command':command,'stage':native.user.GetPropW(window,'OpenC.Transition.Stage.v1'),
                                'surface':native.user.GetDlgItem(window,300),'iconic':bool(native.user.IsIconic(window)),
                                'zoomed':bool(native.user.IsZoomed(window))}
                            raise
                        iconic=bool(native.user.IsIconic(window));zoomed=bool(native.user.IsZoomed(window))
                        assert iconic==(state=='min') and (iconic or zoomed==(state=='max')),(state,iconic,zoomed)
                        assert native.identity(window)==identity and native.user.IsWindowVisible(window),(state,identity,native.identity(window),native.user.IsWindowVisible(window))
                        assert not native.application_cloaked(window),'State transition must not cloak/re-show the root'
                        native.wait(lambda:not native.user.GetPropW(window,'OpenC.Paint.Transaction.v1') and not native.user.GetPropW(window,'OpenC.Geometry.Pending.v1') and native.user.GetWindowLongPtrW(window,-20)==extended,'completed native state/layout transition restores original extended style',timeout=.5)
                        if state in ('max','normal'):
                            assert (native.user.GetPropW(window,'OpenC.Paint.Geometry.Count.v1') or 0)>transactions,'State change bypassed the geometry transaction'
                            assert not native.user.GetDlgItem(window,300),'A snapshot overlay must not compete with native descendant painting'
                        pending=[]
                        if not iconic:
                            pending=[identifier for identifier in (200,201,203) if native.user.GetUpdateRect(native.control(window,identifier),None,False)]
                            native.wait(lambda:all(not native.user.GetUpdateRect(native.control(window,identifier),None,False) for identifier in (200,201,203)),'completed transition paint',timeout=.15)
                            assert native.text(editor)==before,'State transition changed document contents'
                            native.wait(lambda:selected(native,editor)==selection,'selection after transition formatting',timeout=.15)
                            assert native.dwm.DwmGetWindowAttribute(window,20,ctypes.byref(caption),4)>=0 and caption.value==int(night)
                        elapsed=(time.perf_counter()-begin)*1000
                        assert elapsed<=500,('Native state and complete layout exceeded the 500 ms animation allowance',elapsed)
                        steps.append({'state':state,'command':command,'callback_ms':elapsed,'paint_pending':pending,'geometry_max_ms':(native.user.GetPropW(window,'OpenC.Paint.Geometry.Max.v1') or 1)-1})
                    native.post(window,16);assert owner.wait(15)==0
        report['status']='PASS'
    finally:
        (output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    return report


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--executable',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
    arguments=parser.parse_args();print(json.dumps(verify(arguments.executable.resolve(strict=True),arguments.output.resolve()),indent=2))
