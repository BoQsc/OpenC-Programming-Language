"""Hosted end-to-end file tabs; all messages/memory target verifier-owned Jobs."""
from __future__ import annotations

import ctypes as C
from ctypes import wintypes as W
import json
import os
from pathlib import Path
import sys
import time

from verify_sh29_reference import OwnedProcess,write_json


def select_tab(native,window,index,source=None):
    tabs=native.control(window,207);native.message(tabs,4876,index)
    native.wait(lambda:native.message(tabs,4875)==index and
                (source is None or native.text(native.control(window,200))==source),'tab selection')


def verify_startup_race(executable,cwd,environment,output):
    from verify_sh29_gui import Windows
    output=Path(output);output.mkdir();files=[];expected={}
    for index in range(6):
        path=output/('race-'+str(index)+'-世界.p');body='io.println("RACE-'+str(index)+'-MUST-NOT-RUN");\n'
        path.write_text(body,encoding='utf-8');files.append(path);expected[str(path)]=body
    profile=output/'private profile';profile.mkdir();env={**environment,'LOCALAPPDATA':str(profile)}
    driver='''import json,subprocess,sys,time
from pathlib import Path
exe,output,*paths=sys.argv[1:]
startup=subprocess.STARTUPINFO();startup.dwFlags=1;startup.wShowWindow=4
children=[subprocess.Popen([exe,'--open',p],cwd=output,startupinfo=startup,creationflags=0x08000000,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL) for p in paths]
deadline=time.monotonic()+20
while time.monotonic()<deadline:
 states=[p.poll() for p in children]
 if states.count(None)==1 and states.count(0)==len(children)-1:break
 time.sleep(.02)
states=[p.poll() for p in children]
Path(output,'launchers.json').write_text(json.dumps([{'pid':p.pid,'exit':code} for p,code in zip(children,states)]))
sys.exit(0 if states.count(None)==1 and states.count(0)==len(children)-1 else 1)
'''
    with OwnedProcess([sys.executable,'-c',driver,executable,output,*files],cwd,env,output/'driver') as owner:
        assert owner.wait(25)==0,'concurrent file launchers did not converge to one GUI'
        native=Windows(owner);rows=native.wait(lambda:native.find(False),'single cold-start editor')
        assert len(rows)==1,rows
        window=rows[0]['hwnd'];tabs=native.control(window,207);editor=native.control(window,200)
        native.wait(lambda:native.message(tabs,4868)==6,'all concurrent files acknowledged and opened')
        labels=native.tab_items(tabs);assert sorted(labels)==sorted(p.name for p in files)
        seen=set()
        for index in range(6):
            select_tab(native,window,index)
            native.wait(lambda:native.text(native.control(window,115)).startswith('File: '),'race tab location')
            # Selection is polled by the GUI; require the label and buffer to
            # agree with this particular native tab before accepting it.
            native.wait(lambda:any(labels[index]==Path(path).name and native.text(editor)==body and
                        native.text(native.control(window,115))=='File: '+path for path,body in expected.items()),'exact concurrent file buffer')
            seen.add(native.text(native.control(window,115))[6:])
        assert seen==set(expected) and not any('MUST-NOT-RUN' in line for line in native.text(native.control(window,201)).splitlines())
        process=owner.kernel.OpenProcess(0x101000,False,rows[0]['pid']);assert process
        try:
            native.post(window,16);assert owner.kernel.WaitForSingleObject(process,5000)==0
            code=W.DWORD();assert owner.kernel.GetExitCodeProcess(process,C.byref(code)) and code.value==0
        finally:owner.kernel.CloseHandle(process)
        return {'status':'PASS','files':6,'gui_processes':1,'normal_close':True,'labels':labels,
                'launchers':json.loads((output/'launchers.json').read_text())}


def verify_tabs(executable,cwd,environment,output):
    if os.environ.get('GITHUB_ACTIONS')!='true' and os.environ.get('OPENC_PRIVATE_TEST_DESKTOP')!='1':
        raise RuntimeError('Visible/IPC tab qualification runs on hosted Windows')
    from verify_sh29_gui import Windows
    output=Path(output);output.mkdir(parents=True,exist_ok=False)
    report={'status':'FAIL','checks':[],'input':'owned control messages; pointer-based tab inspection uses owned Job memory only'}
    def check(name,**evidence):report['checks'].append({'name':name,'status':'PASS',**evidence});write_json(output/'tabs.json',report)
    fixtures=output/'files 世界 & tabs';fixtures.mkdir()
    a='// UNSAVED A 世界🙂\n'+''.join('// long line '+str(i)+' '+('x'*180)+'\n' for i in range(90))
    witness=fixtures/'MUST-NOT-EXECUTE.txt'
    b='import system.file;\nfile.write_text('+json.dumps(witness.as_posix(),ensure_ascii=False)+',"EXECUTED");\nio.println("TAB-B-RAN");\n'
    first=fixtures/'main 世界.p';first.write_text(b,encoding='utf-8');initial_bytes=first.read_bytes();initial_time=first.stat().st_mtime_ns
    nested=fixtures/'other';nested.mkdir();second=nested/first.name;c='io.println("TAB-C-RAN");\n';second.write_text(c,encoding='utf-8')
    try:
        with OwnedProcess([executable,'gui','--new-window'],cwd,environment,output/'editor') as owner:
            native=Windows(owner);window=native.wait(lambda:next(iter(native.find(False)),None),'tabbed workbench')['hwnd']
            editor=native.control(window,200);tabs=native.control(window,207);status=native.control(window,204)
            native.wait(lambda:'Ready' in native.text(status),'tabbed workbench ready')
            initial_name=native.tab_items(tabs)[0]
            assert initial_name.startswith('untitled-1-') and initial_name.endswith('.p'),initial_name
            native.set_text(editor,a.replace('\n','\r\n'));native.message(editor,185,1,0)
            native.wait(lambda:native.text(window).endswith(' *'),'unsaved first tab')
            native.message(editor,177,200,220);native.message(editor,182,30,18)
            selection=(W.DWORD(),W.DWORD());native.message(editor,176,C.addressof(selection[0]),C.addressof(selection[1]))
            position=[selection[0].value,selection[1].value,native.message(editor,206),native.user.GetScrollPos(editor,0)]
            def open_file(path,label):
                with OwnedProcess([executable,'--open',path],fixtures,environment,output/label) as launcher:
                    assert launcher.wait(10)==0,'file launcher did not hand off and exit'
                assert [row['hwnd'] for row in native.find(False)]==[window],'file opening created another editor process'
            open_file(first,'open-first')
            native.wait(lambda:native.message(tabs,4868)==2 and native.text(editor)==b,'file opened in second tab')
            labels=native.tab_items(tabs);assert labels[0]==initial_name+' *' and labels[1]==first.name,labels
            assert not witness.exists() and first.read_bytes()==initial_bytes and first.stat().st_mtime_ns==initial_time
            check('same-process-open-without-execution',pid=owner.pid,hwnd=window,labels=labels)
            select_tab(native,window,0,a)
            restored=(W.DWORD(),W.DWORD());native.message(editor,176,C.addressof(restored[0]),C.addressof(restored[1]))
            restored_position=[restored[0].value,restored[1].value,native.message(editor,206),native.user.GetScrollPos(editor,0)]
            assert restored_position==position,(position,restored_position)
            native.action(window,103);native.wait(lambda:native.text(editor)=='','per-tab Undo')
            native.action(window,104);native.wait(lambda:native.text(editor)==a,'per-tab Redo')
            check('dirty-text-undo-caret-scroll-preserved',position=position)
            select_tab(native,window,1,b)
            native.set_text(editor,(b+'// retained dirty B\n').replace('\n','\r\n'));native.message(editor,185,1,0)
            dirty_b=b+'// retained dirty B\n';native.wait(lambda:native.text(window).endswith(' *'),'dirty file tab')
            open_file(Path(str(first).upper()),'open-case-alias')
            native.wait(lambda:native.text(editor)==dirty_b,'case alias selected existing dirty tab');assert native.message(tabs,4868)==2
            alias=fixtures/'hardlink alias.p';os.link(first,alias);open_file(alias,'open-hardlink')
            native.wait(lambda:native.text(editor)==dirty_b,'hardlink selected existing dirty tab');assert native.message(tabs,4868)==2
            assert first.read_bytes()==initial_bytes
            check('duplicate-case-and-hardlink-select-without-reload',tabs=2,dirty_source_preserved=True)
            open_file(second,'open-second')
            native.wait(lambda:native.message(tabs,4868)==3 and native.text(editor)==c,'same basename different file')
            assert str(second) in native.text(native.control(window,115))
            check('same-name-distinct-files',labels=native.tab_items(tabs))
            bad=fixtures/'invalid.p';bad.write_bytes(b'\xff')
            for path,label in ((bad,'open-invalid'),(fixtures/'missing.p','open-missing')):
                open_file(path,label);native.wait(lambda:native.text(status).startswith('Open failed'),'invalid open reported')
                assert native.message(tabs,4868)==3 and native.text(editor)==c
            check('failed-opens-preserve-tabs')
            native.action(window,100);native.wait(lambda:native.message(tabs,4868)==4 and native.text(editor)=='','New tab button')
            native.set_text(editor,'io.println("NEW-TAB");\r\n');native.message(editor,185,1,0)
            native.wait(lambda:native.text(window).endswith(' *'),'new dirty tab')
            native.post(native.control(window,208),245)
            dialog=native.wait(lambda:next((row for row in native.windows() if row['class']=='#32770' and native.user.IsWindowVisible(row['hwnd'])),None),'dirty tab confirmation',allow_dialog=True)
            native.post(dialog['hwnd'],273,2)
            native.wait(lambda:not native.user.IsWindow(dialog['hwnd']),'cancel dirty close',allow_dialog=True)
            assert native.message(tabs,4868)==4 and 'NEW-TAB' in native.text(editor)
            native.post(native.control(window,208),245)
            dialog=native.wait(lambda:next((row for row in native.windows() if row['class']=='#32770' and native.user.IsWindowVisible(row['hwnd'])),None),'dirty tab discard confirmation',allow_dialog=True)
            native.post(dialog['hwnd'],273,7)
            native.wait(lambda:native.message(tabs,4868)==3,'discard closes only current tab',allow_dialog=True)
            select_tab(native,window,0,a);select_tab(native,window,1,dirty_b)
            check('close-tab-cancel-and-discard-preserve-other-documents')
            native.action(window,102);native.wait(lambda:not native.text(window).endswith(' *'),'Save current tab')
            assert first.read_text(encoding='utf-8')==dirty_b and native.tab_items(tabs)[1]==first.name
            native.action(window,100);native.wait(lambda:native.message(tabs,4868)==4 and native.text(editor)=='','new tab for Save As')
            saved='io.println("SAVED-NEW-TAB");\n';native.set_text(editor,saved.replace('\n','\r\n'));native.message(editor,185,1,0)
            renamed=fixtures/'saved tab.p';command=native.control(window,202)
            native.set_text(command,':write '+str(renamed));native.post(command,256,13)
            native.wait(lambda:renamed.exists() and not native.text(window).endswith(' *'),'save named copy of untitled tab')
            assert renamed.read_text(encoding='utf-8')==saved and native.tab_items(tabs)[3]=='saved tab.p'
            open_file(renamed,'open-saved-tab');assert native.message(tabs,4868)==4
            select_tab(native,window,0,a);native.set_text(command,':write '+str(first));native.post(command,256,13)
            native.wait(lambda:'open in another tab' in native.text(status),'refuse Save As over another open tab')
            assert first.read_text(encoding='utf-8')==dirty_b and native.text(editor)==a
            check('save-label-identity-and-save-collision',labels=native.tab_items(tabs))
            busy=fixtures/'busy.p';busy.write_text('i32 main() { while true {} return 0; }\n',encoding='utf-8')
            open_file(busy,'open-busy');native.wait(lambda:'while true' in native.text(editor),'busy source selected')
            native.action(window,107);native.wait(lambda:native.text(native.control(window,206)).startswith('Running -'),'program running',timeout=15)
            open_file(second,'open-while-running');native.wait(lambda:native.text(editor)==c,'different tab while program runs')
            assert str(busy) in native.text(native.control(window,209))
            native.action(window,109);native.wait(lambda:native.text(status)=='Stopped','Stop owner program from another tab')
            check('program-owner-kept-across-tab-switch',output_label=native.text(native.control(window,209)))
            # Closing the whole window must notice the inactive unsaved A tab.
            native.post(window,16)
            dialog=native.wait(lambda:next((row for row in native.windows() if row['class']=='#32770' and native.user.IsWindowVisible(row['hwnd'])),None),'inactive dirty tab on window close',allow_dialog=True)
            native.post(dialog['hwnd'],273,2);native.wait(lambda:not native.user.IsWindow(dialog['hwnd']),'cancel whole-window close',allow_dialog=True)
            assert native.user.IsWindow(window) and native.message(tabs,4868)==5
            select_tab(native,window,0,a)
            native.set_text(command,':discard');native.post(command,256,13)
            native.wait(lambda:native.text(editor)=='' and not native.text(window).endswith(' *'),'discard only owned test draft')
            native.post(window,16);assert owner.wait(5)==0
            check('window-close-checks-inactive-drafts',normal_exit=True)
        report['startup_race']=verify_startup_race(executable,cwd,environment,output/'startup-race')
        check('simultaneous-cold-open-converges',files=6,gui_processes=1,normal_close=True)
        report['status']='PASS'
    except BaseException as error:
        report['error']=repr(error);raise
    finally:write_json(output/'tabs.json',report)
    return report
