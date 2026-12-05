"""Exercise per-editor Reference process reuse without switching the active desktop."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_night_chrome import scroll_info
from verify_sh32_reference import choose_topic

ROOT=Path(__file__).resolve().parents[2]


def f1(native,editor,count=1):
    for index in range(count):
        native.post(native.control(editor,200),256,112)


def reader(native):
    return native.wait(lambda:next(iter(native.find(True)),None),'owned reference')['hwnd']


def editor(native):
    window=native.wait(lambda:next(iter(native.find(False)),None),'owned editor')['hwnd']
    native.wait(lambda:native.text(native.control(window,204))=='Opened','editor ready')
    return window


def gui_command(native,window,command):
    native.action(window,217)
    field=native.control(window,202)
    native.set_text(field,command)
    native.post(field,256,13)


def selected(native,page):
    begin=wintypes.DWORD();end=wintypes.DWORD()
    native.message(page,176,ctypes.addressof(begin),ctypes.addressof(end))
    return [begin.value,end.value]


def active(native,window):
    native.user.GetGUIThreadInfo.argtypes=[wintypes.DWORD,ctypes.c_void_p]
    data=ctypes.create_string_buffer(72)
    ctypes.c_uint32.from_buffer(data).value=72
    assert native.user.GetGUIThreadInfo(native.identity(window)['thread'],data)
    return ctypes.c_size_t.from_buffer(data,8).value


def verify(executable,output):
    output.mkdir(parents=True,exist_ok=False)
    report={'status':'FAIL','sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),
            'private_desktop':True,'desktop_switched':False,'cursor_moved':False,
            'activation_scope':'native private-desktop thread activation, not physical foreground compositor capture','checks':[]}
    environment=isolated_environment(output/'state')
    source=output/'instance.p';body='import system.io;\ni32 main() {io.println("INSTANCE-OWNER");return 0;}\n'
    source.write_text(body,encoding='utf-8')
    foundations=(ROOT/'docs/reference/sh29/resources/topics/foundations.txt').read_text(encoding='utf-8')
    reference=(ROOT/'docs/reference/sh29/resources/topics/reference.txt').read_text(encoding='utf-8')
    try:
        with GuiDesktop() as desktop,desktop.process([executable,'docs','--gui'],output,environment,output/'standalone') as standalone:
            independent=desktop.windows(standalone)
            standalone_window=reader(independent)
            with desktop.process([executable,'edit','--new-window',source],output,environment,output/'first') as first:
                native=desktop.windows(first);first_window=editor(native)
                f1(native,first_window,20)
                for index in range(10):
                    native.action(first_window,116)
                first_reader=reader(native)
                page=native.control(first_reader,200)
                native.wait(lambda:native.text(page)==reference,'first reader ready')
                time.sleep(.25)
                assert len(native.find(True))==1
                assert first_reader!=standalone_window
                original_pid=native.identity(first_reader)['pid']
                report['checks'].append('30 queued F1/toolbar requests during startup create exactly one reader, not the standalone reader')
                choose_topic(native,first_reader,'foundations',foundations)
                native.message(page,177,70,80)
                native.message(page,277,7)
                selection=selected(native,page);position=scroll_info(native,page,1).position
                native.message(first_reader,274,61472)
                native.wait(lambda:native.user.IsIconic(first_reader),'reference minimized')
                f1(native,first_window)
                native.wait(lambda:not native.user.IsIconic(first_reader),'F1 restores existing reference')
                native.wait(lambda:active(native,first_reader)==first_reader,'existing reader activated')
                assert len(native.find(True))==1 and reader(native)==first_reader
                assert native.identity(first_reader)['pid']==original_pid
                assert native.text(page)==foundations and selected(native,page)==selection
                assert scroll_info(native,page,1).position==position
                native.message(first_reader,274,61488)
                assert native.user.GetWindowLongPtrW(first_reader,-16)&0x1000000
                native.action(first_window,116)
                time.sleep(.2)
                assert native.user.GetWindowLongPtrW(first_reader,-16)&0x1000000
                native.message(first_reader,274,61728)
                gui_command(native,first_window,':docs reference')
                native.wait(lambda:native.text(page)==reference,'existing reader receives topic request')
                assert reader(native)==first_reader
                native.action(first_reader,101)
                native.wait(lambda:native.text(page)==foundations,'reuse retains navigation history')
                gui_command(native,first_window,':search no-reference-matches-947235')
                native.wait(lambda:'No matching topics.' in native.text(page),'existing reader receives search request')
                gui_command(native,first_window,':docs reference')
                native.wait(lambda:native.text(page)==reference,'reference restored')
                assert reader(native)==first_reader and len(native.find(True))==1
                report['checks'].append('same HWND/PID restored and activated; plain F1 preserves page, selection, scroll and maximized state; topic/search requests reuse history')
                with desktop.process([executable,'edit','--new-window',source],output,environment,output/'second') as second:
                    other=desktop.windows(second);second_window=editor(other)
                    f1(other,second_window,12)
                    second_reader=reader(other)
                    other.wait(lambda:other.text(other.control(second_reader,200))==reference,'second reader ready')
                    assert second_reader not in (first_reader,standalone_window)
                    other_pid=other.identity(second_reader)['pid']
                    f1(native,first_window,12);f1(other,second_window,12)
                    time.sleep(.25)
                    assert reader(native)==first_reader and reader(other)==second_reader
                    assert len(native.find(True))==len(other.find(True))==1
                    report['checks'].append('two editors in the same profile have distinct readers; requests never steal the other editor or standalone reader')
                    native.post(first_reader,16)
                    native.wait(lambda:not native.user.IsWindow(first_reader),'first reader closed')
                    f1(native,first_window,10)
                    first_reader=reader(native)
                    page=native.control(first_reader,200)
                    native.wait(lambda:native.text(page)==reference,'normal reopen ready')
                    assert native.identity(first_reader)['pid']!=original_pid
                    assert other.identity(second_reader)['pid']==other_pid
                    victim=native.identity(first_reader)['pid']
                    assert native.owns(first_reader)
                    kernel=first.kernel
                    process=kernel.OpenProcess(1,False,victim)
                    assert process
                    kernel.TerminateProcess.argtypes=[wintypes.HANDLE,wintypes.UINT]
                    assert kernel.TerminateProcess(process,99)
                    kernel.CloseHandle(process)
                    native.wait(lambda:not native.user.IsWindow(first_reader),'owned reader terminated')
                    f1(native,first_window,10)
                    first_reader=reader(native);page=native.control(first_reader,200)
                    native.wait(lambda:native.text(page)==reference,'crash recovery ready')
                    assert native.identity(first_reader)['pid']!=victim
                    assert len(native.find(True))==1 and reader(other)==second_reader
                    report['checks'].append('closed and forcibly terminated owned readers are recreated once; other editor reader remains unchanged')
                    native.post(first_window,16)
                    assert first.wait(15)==0
                    time.sleep(.15)
                    assert native.user.IsWindow(first_reader) and native.owns(first_reader)
                    assert native.text(page)==reference
                    assert reader(other)==second_reader and independent.user.IsWindow(standalone_window)
                    native.post(first_reader,16)
                    other.post(second_reader,16)
                    other.wait(lambda:not other.user.IsWindow(second_reader),'second reader closed')
                    other.post(second_window,16);assert second.wait(15)==0
                    report['checks'].append('reader remains usable after originating editor closes; no cross-session shutdown')
            independent.post(standalone_window,16);assert standalone.wait(15)==0
        assert source.read_text(encoding='utf-8')==body
        report['status']='PASS'
    finally:
        (output/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    return report


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    arguments=parser.parse_args()
    print(json.dumps(verify(arguments.executable.resolve(strict=True),arguments.output.resolve()),indent=2))


if __name__=='__main__':
    main()
