"""Measure owned UI transitions, settled native paint and ordered content on private desktops."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import statistics
import struct
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_typing import percentile
from verify_sh32_reference import choose_topic
from verify_sh31_night_chrome import bounds
from verify_sh32_reference_instance import gui_command, selected
from verify_sh31_ui import tab_rectangle

ROOT=Path(__file__).resolve().parents[2]


def wait_until(predicate,timeout=2,interval=.001):
    stop=time.perf_counter()+timeout
    while time.perf_counter()<stop:
        if predicate():
            return
        time.sleep(interval)
    raise AssertionError('UI transition did not settle')


def dark(native,window):
    library=ctypes.WinDLL('dwmapi')
    library.DwmGetWindowAttribute.argtypes=[wintypes.HWND,wintypes.DWORD,ctypes.c_void_p,wintypes.DWORD]
    value=wintypes.DWORD()
    assert library.DwmGetWindowAttribute(window,20,ctypes.byref(value),4)>=0
    return bool(value.value)


def reference_ipc(native,owner,window,reader,page,reference,foundations,samples):
    choose_topic(native,reader,'foundations',foundations)
    identity=native.identity(reader)
    assert native.owns(reader)
    kernel=owner.kernel
    kernel.OpenThread.argtypes=[wintypes.DWORD,wintypes.BOOL,wintypes.DWORD]
    kernel.OpenThread.restype=wintypes.HANDLE
    kernel.GetProcessIdOfThread.argtypes=[wintypes.HANDLE]
    kernel.GetProcessIdOfThread.restype=wintypes.DWORD
    kernel.SuspendThread.argtypes=[wintypes.HANDLE]
    kernel.SuspendThread.restype=wintypes.DWORD
    kernel.ResumeThread.argtypes=[wintypes.HANDLE]
    kernel.ResumeThread.restype=wintypes.DWORD
    thread=kernel.OpenThread(66,False,identity['thread'])
    assert thread
    suspended=False
    try:
        assert kernel.GetProcessIdOfThread(thread)==identity['pid'] and native.owns(reader)
        previous=kernel.SuspendThread(thread)
        assert previous!=0xffffffff
        suspended=True
        assert previous==0
        for topic in ('reference','foundations','reference'):
            gui_command(native,window,':docs '+topic)
            time.sleep(.04)
            begin=time.perf_counter()
            native.message(window,0)
            samples.setdefault('busy-reader-editor-feedback',[]).append((time.perf_counter()-begin)*1000)
    finally:
        if suspended:
            assert kernel.ResumeThread(thread)!=0xffffffff
        kernel.CloseHandle(thread)
    native.wait(lambda:native.text(page)==reference,'latest queued request after reader resumes')
    assert len(native.find(True))==1 and native.identity(reader)==identity
    class Packet(ctypes.Structure):
        _fields_=[('magic',ctypes.c_size_t),('count',wintypes.DWORD),('body',ctypes.c_void_p)]
    def request(sequence,topic):
        payload=ctypes.create_string_buffer(struct.pack('<Q',sequence)+topic.encode('utf-16-le')+b'\0\0')
        packet=Packet(1330861107,len(payload.raw)-1,ctypes.addressof(payload))
        assert native.message(reader,74,window,ctypes.addressof(packet))==1
    request(1000,'foundations')
    native.wait(lambda:native.text(page)==foundations,'new sequence')
    native.message(page,177,70,80)
    selection=selected(native,page)
    request(999,'reference');request(1000,'reference')
    time.sleep(.1)
    assert native.text(page)==foundations and selected(native,page)==selection
    request(1001,'reference')
    native.wait(lambda:native.text(page)==reference,'next sequence')


def verify(executable,output,baseline=False):
    output.mkdir(parents=True,exist_ok=False)
    report={'status':'FAIL','sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),
            'private_desktop':True,'desktop_switched':False,'cursor_moved':False,
            'scope':'native content, window geometry and completed native paint; not physical display/compositor timing',
            'budget':{'local_p95_ms':50,'document_or_shared_theme_p95_ms':100,'max_ms':150,'cold_reader_ms':1000,'queued_1503_characters_ms':2000},
            'ordering_violations':[],'metrics':{},'checks':[]}
    environment=isolated_environment(output/'state')
    source=output/'responsive.p'
    body='import system.io;\ni32 main() {io.println("CONSOLE-READY");return 0;}\n'
    source.write_text(body,encoding='utf-8')
    samples={}
    def timed(name,action,settled=lambda:True):
        begin=time.perf_counter()
        action();wait_until(settled)
        samples.setdefault(name,[]).append((time.perf_counter()-begin)*1000)
    try:
        with GuiDesktop() as desktop,desktop.process([executable,'edit','--new-window',source],output,environment,output/'owner') as owner:
            native=desktop.windows(owner)
            kernel=owner.kernel
            kernel.VirtualAllocEx.argtypes=[wintypes.HANDLE,ctypes.c_void_p,ctypes.c_size_t,wintypes.DWORD,wintypes.DWORD]
            kernel.VirtualAllocEx.restype=ctypes.c_void_p
            kernel.VirtualFreeEx.argtypes=[wintypes.HANDLE,ctypes.c_void_p,ctypes.c_size_t,wintypes.DWORD]
            kernel.ReadProcessMemory.argtypes=[wintypes.HANDLE,ctypes.c_void_p,ctypes.c_void_p,ctypes.c_size_t,ctypes.POINTER(ctypes.c_size_t)]
            window=native.wait(lambda:next(iter(native.find(False)),None),'responsive editor')['hwnd']
            editor=native.control(window,200);terminal=native.control(window,201);status=native.control(window,204)
            native.wait(lambda:native.text(status)=='Opened','source ready')
            native.user.GetUpdateRect.argtypes=[wintypes.HWND,ctypes.c_void_p,wintypes.BOOL]
            native.user.GetUpdateRect.restype=wintypes.BOOL
            def painted(control):
                return not native.presentation_pending(control) and not native.user.GetUpdateRect(control,None,False)
            native.action(window,107)
            native.wait(lambda:native.text(status)=='Run finished successfully' and 'CONSOLE-READY' in native.text(terminal),'Console marker',timeout=30)
            native.action(window,217)
            field=native.control(window,202);native.wait(lambda:native.user.IsWindowVisible(field),'session field')
            native.set_text(field,'111111');native.post(field,256,13)
            native.wait(lambda:'111111' in native.text(terminal) and 'completed' in native.text(status),'Session marker')
            for index in range(40):
                control=216 if index%2==0 else 217;marker='CONSOLE-READY' if control==216 else '111111'
                def switch():
                    native.message(window,273,control)
                    actual=native.text(terminal)
                    if marker not in actual:
                        report['ordering_violations'].append({'phase':'pane-switch','index':index,'expected':marker,'actual':actual[:160]})
                timed('pane-switch',switch,lambda:marker in native.text(terminal) and painted(terminal))
                assert bool(native.user.IsWindowVisible(field))==(control==217)
            for index in range(24):
                def resize():
                    native.user.SetWindowPos.argtypes=[wintypes.HWND,wintypes.HWND,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.UINT]
                    assert native.user.SetWindowPos(window,None,0,0,940+(index%5)*23,640+(index%4)*19,20)
                    left,top,right,bottom=bounds(native,editor);panel=bounds(native,terminal)
                    assert left<right and top<bottom<=panel[1]
                timed('resize',resize,lambda:painted(editor) and painted(terminal))
            for identifier,key in ((224,39),(225,38),(224,37),(225,40))*5:
                previous=bounds(native,editor)
                timed('splitter',lambda:native.post(native.control(window,identifier),256,key),
                      lambda:bounds(native,editor)!=previous and painted(editor) and painted(terminal))
            native.action(window,221)
            native.wait(lambda:native.text(editor)=='','second tab')
            second='import system.io;\ni32 main() {io.println("SECOND-TAB");return 0;}\n'
            native.set_text(editor,second);native.message(editor,185,1)
            native.action(window,216)
            native.wait(lambda:native.text(native.control(window,107))=='Run (F5)' and native.user.IsWindowVisible(field)==False,'idle Console before second Run')
            native.action(window,107)
            try:
                native.wait(lambda:native.text(status)=='Run finished successfully' and 'SECOND-TAB' in native.text(terminal),'second tab autosaved and run',timeout=30)
            except BaseException:
                report['second_run_failure']={'status':native.text(status),'console':native.text(terminal),'source':native.text(editor)}
                raise
            tabs=native.control(window,207)
            assert native.owns(tabs)
            for index in range(16):
                target=index%2
                rectangle=tab_rectangle(native,tabs,target)
                point=(((rectangle[1]+rectangle[3])//2)<<16)|(rectangle[0]+25)
                def select_tab():
                    native.post(tabs,513,1,point);native.post(tabs,514,0,point)
                expected=body if target==0 else second
                try:
                    timed('file-tab',select_tab,lambda:native.text(editor)==expected and native.message(tabs,4875)==target and painted(editor))
                except BaseException:
                    report['tab_failure']={'target':target,'actual':native.text(editor),'selected':native.message(tabs,4875),'count':native.message(tabs,4868),'title':native.text(window),'tabs':native.tab_items(tabs),'point':point}
                    raise
            rectangle=tab_rectangle(native,tabs,0)
            point=(((rectangle[1]+rectangle[3])//2)<<16)|(rectangle[0]+25)
            native.post(tabs,513,1,point);native.post(tabs,514,0,point)
            native.wait(lambda:native.text(editor)==body,'original tab restored')
            native.action(window,216)
            cold=time.perf_counter();native.post(editor,256,112)
            reader=native.wait(lambda:next(iter(native.find(True)),None),'cold F1 reader')['hwnd']
            page=native.control(reader,200)
            native.wait(lambda:native.text(page).startswith('Full reference'),'reader content')
            report['cold_reader_ms']=(time.perf_counter()-cold)*1000
            reference=(ROOT/'docs/reference/sh29/resources/topics/reference.txt').read_text(encoding='utf-8')
            foundations=(ROOT/'docs/reference/sh29/resources/topics/foundations.txt').read_text(encoding='utf-8')
            for index in range(8):
                native.message(reader,274,61472)
                wait_until(lambda:native.user.IsIconic(reader))
                timed('warm-F1-restore',lambda:native.post(editor,256,112),lambda:not native.user.IsIconic(reader) and painted(page))
            for index in range(10):
                night=index%2==0
                timed('shared-Night',lambda:native.message(reader,273,7302),lambda:dark(native,window)==night and dark(native,reader)==night and painted(editor) and painted(page))
            for topic,expected in [('foundations',foundations),('reference',reference)]*6:
                search=native.control(reader,202)
                native.set_text(search,topic)
                timed('reference-topic',lambda:native.message(reader,273,105),lambda:native.text(page)==expected and painted(page))
            native.message(editor,177,len(body),len(body))
            text='// '+''.join(str(index%10) for index in range(1500))
            burst_buffer=ctypes.create_unicode_buffer(2*len(body+text)+16)
            def burst_ready():
                native.message(editor,13,len(burst_buffer),ctypes.addressof(burst_buffer))
                return burst_buffer.value.replace('\r\n','\n')==body+text and painted(editor)
            begin=time.perf_counter()
            assert native.owns(editor)
            for character in text:
                assert native.user.PostMessageW(editor,258,ord(character),0)
            try:
                wait_until(burst_ready,timeout=3,interval=.005)
            except BaseException:
                report['burst_actual']=native.text(editor)
                report['burst_expected']=body+text
                raise
            report['ordered_burst_ms']=(time.perf_counter()-begin)*1000
            assert native.owns(editor)
            native.action(window,102)
            try:
                native.wait(lambda:native.text(status)=='Saved','ordered burst save acknowledgement')
                assert source.read_text(encoding='utf-8')==body+text,'ordered burst saved bytes differ'
            except BaseException:
                report['burst_save_failure']={'status':native.text(status),'title':native.text(window),'editor':native.text(editor),
                    'modified':native.message(editor,184),'disk':source.read_text(encoding='utf-8'),
                    'tabs':native.tab_items(tabs),'selected':native.message(tabs,4875),
                    'extended_style':native.user.GetWindowLongPtrW(window,-20)}
                raise
            report['checks'].append('1503 queued characters preserve exact order and UTF-8 save; native paint settles')
            native.set_text(editor,'import system.io;\ni32 main() {io.println("RUN-READY");while true {}return 0;}\n');native.message(editor,185,1)
            for index in range(6):
                timed('Run-feedback',lambda:native.action(window,107),lambda:native.text(native.control(window,107))=='Stop (F8)')
                native.wait(lambda:'RUN-READY' in native.text(terminal),'running marker',timeout=30)
                timed('Stop-feedback',lambda:native.action(window,107),lambda:native.text(status) in ('Cancellation requested','Stopped'))
                native.wait(lambda:native.text(native.control(window,107))=='Run (F5)' and native.text(status)=='Stopped','owned process stopped')
            native.message(window,274,61488);native.message(window,274,61728)
            native.message(reader,274,61488);native.message(reader,274,61728)
            native.layout(reader)
            desktop.capture(native,window,output/'editor.png');desktop.capture(native,reader,output/'reference.png')
            report['checks'].append('pane content/controls agree; synchronous resize and splitter geometry; F1 reuse; shared Night; reference topics; Run/Stop; maximize/restore')
            if not baseline:
                reference_ipc(native,owner,window,reader,page,reference,foundations,samples)
                report['checks'].append('owned reader UI thread stall does not block editor; latest query wins; stale/duplicate IPC sequences preserve page and selection')
            native.post(reader,16);native.wait(lambda:not native.user.IsWindow(reader),'reader close')
            native.post(window,16);assert owner.wait(15)==0
        for name,values in samples.items():
            summary={'samples':len(values),'median_ms':statistics.median(values),'p95_ms':percentile(values,.95),'max_ms':max(values),'values_ms':values}
            report['metrics'][name]=summary
        if not baseline:
            for name,summary in report['metrics'].items():
                budget=100 if name in ('shared-Night','reference-topic') else 50
                assert summary['p95_ms']<=budget and summary['max_ms']<=150,(name,summary)
            assert not report['ordering_violations'],report['ordering_violations'][:5]
            assert report['cold_reader_ms']<=1000
            assert report['ordered_burst_ms']<=2000
        report['status']='OBSERVED' if baseline else 'PASS'
    finally:
        (output/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    return report


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--baseline',action='store_true')
    args=parser.parse_args()
    print(json.dumps(verify(args.executable.resolve(strict=True),args.output.resolve(),args.baseline),indent=2))


if __name__=='__main__':
    main()
