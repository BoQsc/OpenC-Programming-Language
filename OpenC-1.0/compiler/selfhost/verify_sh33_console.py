"""Verify a single Console and optional persistent Interactive Session privately."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_night import settings

ROOT=Path(__file__).resolve().parents[2]


def tools(native,window,command):
    native.action(window,108)
    popup=native.wait(lambda:next((row['hwnd'] for row in native.windows() if row['class']=='#32768'),None),'Tools popup')
    menu=native.message(popup,481)
    native.user.GetMenuItemCount.argtypes=[wintypes.HMENU]
    native.user.GetMenuItemID.argtypes=[wintypes.HMENU,ctypes.c_int]
    native.user.GetMenuItemID.restype=wintypes.UINT
    commands=[native.user.GetMenuItemID(menu,index) for index in range(native.user.GetMenuItemCount(menu))]
    assert commands==[7400,7401,7402,7403]
    for key in [40]*(commands.index(command)+1)+[13]:
        native.post(window,256,key)
    native.wait(lambda:not any(row['class']=='#32768' for row in native.windows()),'Tools selection')


def cell(native,window,value,success=True):
    field=native.control(window,202);status=native.control(window,204)
    native.wait(lambda:native.user.IsWindowVisible(field),'Interactive Session field visible')
    native.set_text(field,value);native.post(field,256,13)
    expected='Cell completed; session retained' if success else 'Cell failed; see diagnostics'
    native.wait(lambda:native.text(field)=='' and native.text(status)==expected,'session cell '+value,timeout=20)


def verify(executable,output):
    output.mkdir(parents=True,exist_ok=False)
    report={'status':'FAIL','sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),
            'private_desktop':True,'desktop_switched':False,'cursor_moved':False,'checks':[]}
    environment=isolated_environment(output/'state')
    source=output/'console.p'
    body='import system.io;\ni32 count = 0;\ncount = count + 1;\nio.print(count);io.println("");\nio.println("FRESH-RUN");\n// 40 + 2\n'
    source.write_text(body,encoding='utf-8')
    try:
        with GuiDesktop() as desktop,desktop.process([executable,'edit','--new-window',source],output,environment,output/'owner') as owner:
            native=desktop.windows(owner)
            window=native.wait(lambda:next(iter(native.find(False)),None),'editor')['hwnd']
            editor=native.control(window,200);console=native.control(window,201);status=native.control(window,204)
            native.wait(lambda:native.text(status)=='Opened','source ready')
            assert native.text(native.control(window,108))=='Tools'
            assert native.text(native.control(window,216))=='Console'
            assert all(not native.user.IsWindowVisible(native.control(window,identifier)) for identifier in (217,218,229,202,205))
            for attempt in range(2):
                native.action(window,107)
                native.wait(lambda:native.text(status)=='Run finished successfully' and 'FRESH-RUN' in native.text(console),'fresh Run '+str(attempt),timeout=30)
                assert '1\n' in native.text(console).replace('\r','')
                assert not native.user.IsWindowVisible(native.control(window,202))
                assert not native.user.IsWindowVisible(native.control(window,218))
            transcript=native.text(console)
            for letter in 'not program input':
                native.post(console,258,ord(letter))
            time.sleep(.1)
            assert native.text(console)==transcript
            desktop.capture(native,window,output/'console-light.png')
            report['checks'].append('one default Console; two fresh Run launches; no session controls or idle terminal editing')
            native.post(editor,256,117)
            native.wait(lambda:native.user.IsWindowVisible(native.control(window,202)),'F6 opens Interactive Session')
            native.wait(lambda:not native.text(console).strip(),'new session starts without executing the file')
            cell(native,window,'i32 count = 100;')
            cell(native,window,'count + 1')
            native.wait(lambda:'101' in native.text(console),'persistent value result')
            native.action(window,219)
            native.wait(lambda:not native.text(console).strip(),'clear session transcript')
            cell(native,window,'count')
            native.wait(lambda:'100' in native.text(console),'Clear did not reset values')
            session_before=native.text(console)
            native.action(window,216)
            native.wait(lambda:'FRESH-RUN' in native.text(console),'Console retained separately')
            assert not native.user.IsWindowVisible(native.control(window,202))
            native.action(window,107)
            native.wait(lambda:native.text(status)=='Run finished successfully' and 'FRESH-RUN' in native.text(console),'Run after session is still fresh',timeout=30)
            native.action(window,217)
            native.wait(lambda:native.text(console)==session_before,'Run did not replace Interactive Session transcript')
            cell(native,window,'count')
            native.wait(lambda:'100' in native.text(console),'Run did not use session variable')
            selected=body.index('40 + 2')
            native.message(editor,177,selected,selected+6)
            native.action(window,7011)
            native.wait(lambda:native.text(status)=='Cell completed; session retained' and '42' in native.text(console),'selection-only evaluation')
            assert 'FRESH-RUN' not in native.text(console)
            assert native.text(editor)==body
            desktop.capture(native,window,output/'interactive-light.png')
            report['checks'].append('F6 opens without running file; values persist; Clear is transcript-only; Run stays fresh; context menu evaluates selection only')
            native.action(window,218)
            native.wait(lambda:'Interactive Session reset' in native.text(console) and native.text(status)=='Cell completed; session retained','explicit Reset completed')
            cell(native,window,'count',False)
            native.action(window,229)
            native.wait(lambda:not native.user.IsWindowVisible(native.control(window,217)),'close optional session')
            native.wait(lambda:'FRESH-RUN' in native.text(console),'Console after closing session')
            tools(native,window,7400)
            cell(native,window,'40 + 2')
            native.wait(lambda:'42' in native.text(console),'Tools opens working session')
            native.action(window,229)
            report['checks'].append('Reset drops bindings; closing Session removes its controls; actual Tools menu reopens it')
            input_source=(ROOT/'docs/sh29_examples/input/task.p').read_text(encoding='utf-8')
            native.set_text(editor,input_source)
            native.message(editor,185,1)
            for answer,expected in (('Ada 世界🙂','Hello, Ada 世界🙂!'),('','Hello, stranger!')):
                native.action(window,107)
                native.wait(lambda:'What is your name?' in native.text(console) and native.text(status).startswith('Running your code'),'Console input prompt',timeout=30)
                assert not native.user.IsWindowVisible(native.control(window,202))
                encoded=(answer+'\r').encode('utf-16-le')
                for offset in range(0,len(encoded),2):
                    native.post(console,258,int.from_bytes(encoded[offset:offset+2],'little'))
                native.wait(lambda:native.text(status)=='Run finished successfully' and expected in native.text(console),'Console answer and retained greeting',timeout=30)
                assert not native.user.IsWindowVisible(native.control(window,202))
            native.action(window,107)
            native.wait(lambda:'What is your name?' in native.text(console) and native.text(native.control(window,107))=='Stop (F8)','waiting program Stop state',timeout=30)
            native.post(editor,256,117)
            field=native.control(window,202)
            native.wait(lambda:native.user.IsWindowVisible(field),'session beside waiting program')
            native.set_text(field,'while true {}');native.post(field,256,13)
            native.wait(lambda:native.text(status).startswith('Evaluating'),'busy session beside waiting program')
            native.action(window,218)
            native.wait(lambda:native.text(status)=='Interactive Session reset','Reset cancels only busy session')
            native.action(window,216)
            native.wait(lambda:'What is your name?' in native.text(console),'program input still waiting after session reset')
            assert native.text(native.control(window,107))=='Stop (F8)'
            for letter in 'After reset\r':
                native.post(console,258,ord(letter))
            native.wait(lambda:native.text(status)=='Run finished successfully' and 'Hello, After reset!' in native.text(console),'Reset left program alive',timeout=30)
            native.action(window,107)
            native.wait(lambda:'What is your name?' in native.text(console) and native.text(native.control(window,107))=='Stop (F8)','waiting program before Stop',timeout=30)
            native.action(window,107)
            native.wait(lambda:native.text(status)=='Stopped','Stop waiting program')
            report['checks'].append('same Console handles Unicode input and empty answers, retains completion; resetting busy Session leaves program alive; Stop cancels a waiting program')
            native.set_text(editor,'i32 main() { return missing_console_name; }\n');native.message(editor,185,1)
            native.action(window,107)
            native.wait(lambda:native.text(status).startswith('Build failed') and bool(native.text(console).strip()),'compiler errors in same Console',timeout=30)
            assert not native.user.IsWindowVisible(native.control(window,202))
            native.action(window,219)
            native.wait(lambda:not native.text(console).strip(),'clear diagnostics Console')
            settings(native,window,True)
            tools(native,window,7400)
            cell(native,window,'6 * 7')
            native.wait(lambda:'42' in native.text(console),'Night session result')
            desktop.capture(native,window,output/'interactive-night.png')
            native.action(window,229)
            desktop.capture(native,window,output/'console-night.png')
            report['checks'].append('compiler failures and scoped Clear use Console; Tools and Interactive Session work in shared Night mode')
            native.post(window,16);assert owner.wait(15)==0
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
