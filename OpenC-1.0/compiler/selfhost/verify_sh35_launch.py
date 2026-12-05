"""Unsuppressed Shell open/default-verb and actual console/CLI launch qualification."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import time
import uuid
import winreg

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh34_startup import StartupObserver
from verify_sh28_windows_integration import ShellExecuteInfo


def wait_file(path,timeout=15):
    deadline=time.perf_counter()+timeout
    while time.perf_counter()<deadline:
        if path.exists():
            return json.loads(path.read_text(encoding='utf-8'))
        time.sleep(.005)
    raise AssertionError('No launch receipt: '+str(path))


def write_json(path,value):
    temporary=path.with_suffix('.tmp')
    temporary.write_text(json.dumps(value,indent=2)+'\n',encoding='utf-8');temporary.replace(path)


def shell_child(executable,route,first,second,output):
    kernel=ctypes.WinDLL('kernel32',use_last_error=True);shell=ctypes.WinDLL('shell32',use_last_error=True);ole=ctypes.WinDLL('ole32')
    kernel.SetStdHandle.argtypes=[wintypes.DWORD,wintypes.HANDLE]
    kernel.GetProcessId.argtypes=[wintypes.HANDLE];kernel.GetProcessId.restype=wintypes.DWORD
    kernel.CloseHandle.argtypes=[wintypes.HANDLE]
    kernel.WaitForSingleObject.argtypes=[wintypes.HANDLE,wintypes.DWORD]
    kernel.GetExitCodeProcess.argtypes=[wintypes.HANDLE,ctypes.POINTER(wintypes.DWORD)]
    kernel.TerminateProcess.argtypes=[wintypes.HANDLE,wintypes.UINT]
    kernel.FreeConsole()
    kernel.GetConsoleProcessList.argtypes=[ctypes.POINTER(wintypes.DWORD),wintypes.DWORD]
    client=wintypes.DWORD();assert kernel.GetConsoleProcessList(ctypes.byref(client),1)==0
    for identifier in (-10,-11,-12):
        assert kernel.SetStdHandle(identifier&0xffffffff,None)
    ole.CoInitializeEx(None,2)
    shell.ShellExecuteExW.argtypes=[ctypes.POINTER(ShellExecuteInfo)];shell.ShellExecuteExW.restype=wintypes.BOOL
    private='Software\\OpenC\\LaunchTests\\'+uuid.uuid4().hex
    key=None;processes=[]
    def open_item(path,parameters=None,wait=False):
        info=ShellExecuteInfo();info.size=ctypes.sizeof(info);info.mask=0x40|0x100|0x400;info.verb='open';info.file=str(path);info.parameters=parameters;info.directory=str(output);info.show=1
        if path.suffix.lower()=='.p':
            info.mask|=3;info.class_key=int(key)
        assert shell.ShellExecuteExW(ctypes.byref(info)),ctypes.get_last_error()
        assert info.process
        processes.append(info.process)
        if wait:
            assert kernel.WaitForSingleObject(info.process,10000)==0,'Warm launch did not hand off and exit'
        code=wintypes.DWORD();assert kernel.GetExitCodeProcess(info.process,ctypes.byref(code))
        if wait:
            assert code.value==0,code.value
        return {'pid':kernel.GetProcessId(info.process),'exit_code_at_return':code.value,'mask':info.mask,'show':info.show,'route':'ShellExecuteExW open/default-verb','target':str(path),'console_suppression':False,'class_key_override':path.suffix.lower()=='.p'}
    try:
        key=winreg.CreateKeyEx(winreg.HKEY_CURRENT_USER,private,0,winreg.KEY_ALL_ACCESS)
        with winreg.CreateKeyEx(key,r'shell\open\command') as command:
            winreg.SetValueEx(command,'',0,winreg.REG_SZ,'"'+str(executable)+'" --open "%1"')
        parameters='docs --gui' if route=='reader' else ('gui' if route=='explicit' else None)
        initial=open_item(first if route=='file' else executable,parameters)
        write_json(output/'started.json',initial)
        deadline=time.perf_counter()+40
        again=False
        while time.perf_counter()<deadline and not (output/'finish').exists():
            if (output/'again').exists() and not again:
                result=open_item(second if route=='file' else executable,parameters,wait=True);again=True;write_json(output/'second.json',result)
            time.sleep(.005)
        assert (output/'finish').exists(),'Shell test owner did not finish'
    finally:
        for handle in processes:
            if kernel.WaitForSingleObject(handle,2000)==258:
                kernel.TerminateProcess(handle,99);kernel.WaitForSingleObject(handle,2000)
            kernel.CloseHandle(handle)
        if key:
            key.Close()
        for suffix in (r'\shell\open\command',r'\shell\open',r'\shell',''):
            try:winreg.DeleteKey(winreg.HKEY_CURRENT_USER,private+suffix)
            except FileNotFoundError:pass
        ole.CoUninitialize()


def shell_case(executable,output,night,route):
    output.mkdir(parents=True,exist_ok=False);environment=isolated_environment(output/'state')
    ini=Path(environment['LOCALAPPDATA'])/'OpenC/workbench-v1.ini';ini.parent.mkdir(parents=True,exist_ok=True);ini.write_text('[DesignV1]\nnight='+str(int(night))+'\n')
    first=output/'first 世界.p';second=output/'second 世界.p'
    first_body='import system.file;\nunsafe i32 main() {file.write_text("must-not-execute.txt","NO");return 0;}\n'
    second_body='import system.io;\ni32 main() {io.println("SECOND");return 0;}\n'
    first.write_text(first_body,encoding='utf-8');second.write_text(second_body,encoding='utf-8')
    report={'status':'FAIL','night':night,'route':route,'real_shell_open':True,'physical_explorer_click':False,'candidate_console_suppressed':False,'real_association_changed':False}
    with GuiDesktop() as desktop:
        observer=StartupObserver(desktop,night,'reader' if route=='reader' else 'editor')
        try:
            command=[sys.executable,Path(__file__).resolve(),'--shell-child',executable,route,first,second,output]
            with desktop.process(command,output,environment,output/'owner',before_resume=observer.install) as owner:
                receipt=wait_file(output/'started.json');native=desktop.windows(owner)
                assert receipt['pid'] in native.job_pids(),'Shell broker escaped the owned Job'
                deadline=time.perf_counter()+15
                while time.perf_counter()<deadline and not any(row['first_presented'] for row in observer.windows.values()):
                    assert not observer.errors,observer.errors;time.sleep(.005)
                assert len(observer.windows)==1
                window=next(iter(observer.windows));native.wait(lambda:native.user.IsWindowVisible(window) and not native.application_cloaked(window),'presented Shell window')
                identity=native.identity(window);assert identity['pid']==receipt['pid']
                editor=native.control(window,200)
                if route=='file':
                    native.wait(lambda:native.text(editor)==first_body,'cold .p edit without execution')
                if route!='reader':
                    (output/'again').touch();second_receipt=wait_file(output/'second.json');assert second_receipt['pid']!=identity['pid'] and second_receipt['exit_code_at_return']==0
                    if route=='file':
                        native.wait(lambda:native.text(editor)==second_body,'warm .p opens as existing editor tab')
                        assert native.message(native.control(window,207),4868)==2
                    time.sleep(.2)
                    assert native.identity(window)==identity
                time.sleep(2)
                observer.close()
                assert len(observer.windows)==1,'A transient or replacement editor was created'
                row=observer.windows[window]
                assert row['first_presented'] and not row['violations'],row['violations'][:2]
                assert not row['visibility_losses'],row['visibility_losses']
                assert not observer.console_windows,observer.console_windows
                assert not observer.errors,observer.errors
                assert not (output/'must-not-execute.txt').exists()
                report.update(status='PASS',first=receipt,identity=identity,window=row,events=observer.events,console_windows=observer.console_windows)
                if route!='reader':report['warm']=second_receipt
                native.post(window,16);native.wait(lambda:not native.user.IsWindow(window),'Shell editor closes once')
                (output/'finish').touch();assert owner.wait(15)==0
        finally:
            if hasattr(observer,'thread'):
                observer.close()
            report.update(observer_errors=observer.errors,windows=list(observer.windows.values()),console_windows=observer.console_windows)
            write_json(output/'report.json',report)
    return report


def console_child(executable,output):
    kernel=ctypes.WinDLL('kernel32',use_last_error=True)
    kernel.GetStdHandle.argtypes=[wintypes.DWORD];kernel.GetStdHandle.restype=wintypes.HANDLE
    kernel.GetConsoleProcessList.argtypes=[ctypes.POINTER(wintypes.DWORD),wintypes.DWORD]
    clients=wintypes.DWORD();assert kernel.GetConsoleProcessList(ctypes.byref(clients),1)>=1
    checks=[]
    for arguments,expected in [([],0),(['eval','1 + 2'],0),(['script',str(output/'exit.p')],0),(['edit','--unknown'],64)]:
        result=subprocess.run([str(executable),*arguments],timeout=15,cwd=output)
        assert result.returncode==expected,(arguments,result.returncode)
        checks.append({'args':arguments,'exit_code':result.returncode})
    kernel.ReadConsoleOutputCharacterW.argtypes=[wintypes.HANDLE,wintypes.LPWSTR,wintypes.DWORD,wintypes.DWORD,ctypes.POINTER(wintypes.DWORD)]
    text=ctypes.create_unicode_buffer(12000);read=wintypes.DWORD()
    assert kernel.ReadConsoleOutputCharacterW(kernel.GetStdHandle(-11&0xffffffff),text,len(text),0,ctypes.byref(read))
    assert 'OpenC' in text.value and 'CLI-π-世界' in text.value,text.value[:500]
    write_json(output/'console.json',{'status':'PASS','parent_console_attached':True,'checks':checks,'text':text.value.rstrip()})


def cli_cases(executable,output):
    output.mkdir(parents=True,exist_ok=False)
    script=output/'exit.p';script.write_text('import system.io;\nio.println("CLI-π-世界");\n',encoding='utf-8')
    rows=[]
    for name,args,data,expected,needle in [('help',[],b'',0,b'OpenC'),('version',['version'],b'',0,b'build-sha256:'),('eval',['eval','6 * 7'],b'',0,b'42'),('repl',['repl'],b'3 + 4\n:quit\n',0,b'7'),('script',['script',str(script)],b'',0,'CLI-π-世界'.encode()),('error',['edit','--unknown'],b'',64,b'usage:')]:
        result=subprocess.run([str(executable),*args],input=data,capture_output=True,timeout=20,cwd=output)
        assert result.returncode==expected,(name,result.returncode,result.stdout,result.stderr)
        assert needle in result.stdout+result.stderr,(name,result.stdout,result.stderr)
        rows.append({'name':name,'exit_code':result.returncode,'stdout':result.stdout.decode('utf-8'),'stderr':result.stderr.decode('utf-8')})
    batch=output/'check.cmd';batch.write_text('@echo off\r\n"'+str(executable)+'" eval "6 * 7" > answer.txt\r\nif errorlevel 1 exit /b 91\r\n"'+str(executable)+'" script "'+str(script)+'" > script.txt\r\nif errorlevel 1 exit /b 93\r\n"'+str(executable)+'" edit --unknown 2> error.txt\r\nexit /b %errorlevel%\r\n')
    waited=output/'wait.cmd';waited.write_text('@echo off\r\nstart "" /wait "'+str(executable)+'" edit --unknown\r\nexit /b %errorlevel%\r\n')
    powershell=output/'check.ps1';powershell.write_text('$ErrorActionPreference="Continue"\n[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new($false)\n$exe='+"'"+str(executable).replace("'","''")+"'\n"+'$answer=(& $exe eval "6 * 7" | Out-String).Trim()\nif($answer -ne "42"){exit 92}\n& $exe script '+"'"+str(script).replace("'","''")+"'"+' | Out-File -Encoding utf8 powershell.txt\nif($LASTEXITCODE -ne 0){exit 93}\n& $exe edit --unknown 2> powershell-error.txt | Out-Null\nexit $LASTEXITCODE\n')
    with GuiDesktop() as desktop:
        environment=isolated_environment(output/'state')
        for label,command in [('cmd',[os.environ['COMSPEC'],'/d','/c',batch]),('cmd-wait',[os.environ['COMSPEC'],'/d','/c',waited]),('powershell',['powershell.exe','-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',powershell]),('console',[sys.executable,Path(__file__).resolve(),'--console-child',executable,output])]:
            observer=StartupObserver(desktop,False,'editor') if label=='console' else None
            try:
                with desktop.process(command,output,environment,output/(label+'-owner'),real_console=True,before_resume=observer.install if observer else None) as owner:
                    assert owner.wait(30)==(0 if label=='console' else 64),(label,owner.poll())
                    if observer:
                        observer.close();assert observer.console_windows,'Console observer negative control did not detect a real visible console'
                        write_json(output/'console-observer-control.json',{'status':'PASS','detected':observer.console_windows})
            finally:
                if observer and hasattr(observer,'thread'):observer.close()
            rows.append({'name':label,'status':'PASS','real_parent_console':True})
    assert (output/'answer.txt').read_text().strip()=='42'
    assert 'CLI-π-世界' in (output/'script.txt').read_text(encoding='utf-8')
    assert 'CLI-π-世界' in (output/'powershell.txt').read_text(encoding='utf-8-sig')
    return rows


def verify(executable,output):
    output.mkdir(parents=True,exist_ok=False);data=executable.read_bytes();nt=struct.unpack_from('<I',data,60)[0]
    report={'status':'FAIL','sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data),'subsystem':struct.unpack_from('<H',data,nt+92)[0],'shell':[]}
    try:
        assert report['subsystem']==2,'Distributed binary must be GUI-subsystem; no hide-after-console-allocation workaround'
        assert len(data)<=12*1048576
        for night in (False,True):
            for route in ('exe','file','reader'):
                report['shell'].append(shell_case(executable,output/(str(int(night))+'-'+route),night,route))
        report['cli']=cli_cases(executable,output/'cli')
        report['project_subsystems']=project_cases(executable,output/'projects')
        report['snippet_console']=snippet_case(executable,output/'snippet')
        report['status']='PASS'
    finally:
        write_json(output/'report.json',report)
    return report


def project_cases(executable,output):
    output.mkdir(parents=True,exist_ok=False)
    root=Path(__file__).resolve().parents[2]
    source=output/'main.p';source.write_bytes(b'i32 main() { return value(); }\n'+b'\n'*100000)
    (output/'value.p').write_bytes(b'i32 value() { return 37; }\n'+b'\n'*100000)
    base={'name':'launch-subsystem','target':'windows-x86_64','modules':{'main':['main.p','value.p']},
          'runtime_directory':str(root/'runtime'),'standard_library_directory':str(root/'stdlib')}
    project=output/'openc.project.json';rows=[]
    for name,value,expected in [('default',None,3),('console','console',3),('windows','windows',2)]:
        data=dict(base)
        if value is not None:data['subsystem']=value
        project.write_text(json.dumps(data))
        target=output/(name+'.exe');hashes=[]
        for phase in ('cold','warm'):
            timings=output/(name+'-'+phase+'.json')
            result=subprocess.run([str(executable),'build','--project='+str(project),'--output='+str(target),'--timings='+str(timings)],capture_output=True,timeout=30)
            assert result.returncode==0,(name,phase,result.stdout,result.stderr)
            binary=target.read_bytes();nt=struct.unpack_from('<I',binary,60)[0]
            assert struct.unpack_from('<H',binary,nt+92)[0]==expected
            assert subprocess.run([str(target)],timeout=10).returncode==37
            hashes.append(hashlib.sha256(binary).hexdigest())
            metrics=json.loads(timings.read_text())
            assert metrics['object_cache']['publish_failures']==0,metrics
            assert metrics['object_cache']['hits' if phase=='warm' else 'misses']==2,metrics
            rows.append({'name':name,'phase':phase,'subsystem':expected,'sha256':hashes[-1],'timings':metrics})
        assert hashes[0]==hashes[1]
    project.write_text(json.dumps(base))
    for phase in ('cold','warm'):
        target=output/'artifact.exe'
        timings=output/('artifact-'+phase+'.json')
        result=subprocess.run([str(executable),'artifact','--project='+str(project),'--kind=cached-exe','--subsystem=windows','--cache-prefix='+str(output/'native-cache'),'--output='+str(target),'--timings='+str(timings)],capture_output=True,timeout=30)
        assert result.returncode==0,(phase,result.stdout,result.stderr)
        binary=target.read_bytes();nt=struct.unpack_from('<I',binary,60)[0]
        assert struct.unpack_from('<H',binary,nt+92)[0]==2
        assert subprocess.run([str(target)],timeout=10).returncode==37
        metrics=json.loads(timings.read_text())
        assert metrics['object_cache']['hits' if phase=='warm' else 'misses']==2,metrics
        rows.append({'name':'cached-artifact','phase':phase,'subsystem':2,'sha256':hashlib.sha256(binary).hexdigest(),'timings':metrics})
    for field in ('"subsystem":"invalid"','"subsystem":2','"subsystem":"windows","subsystem":"console"'):
        project.write_text(json.dumps(base)[:-1]+','+field+'}')
        target=output/'invalid.exe'
        result=subprocess.run([str(executable),'build','--project='+str(project),'--output='+str(target)],capture_output=True,timeout=30)
        assert result.returncode==64 and not target.exists(),(field,result.returncode,result.stdout,result.stderr)
        rows.append({'name':'invalid-subsystem','field':field,'exit_code':result.returncode})
    for label,content in [('missing',None),('malformed','{'),('malformed-subsystem','{"subsystem":"windows"')]:
        invalid=output/(label+'.json')
        if content is not None:invalid.write_text(content)
        target=output/(label+'.exe')
        result=subprocess.run([str(executable),'build','--project='+str(invalid),'--output='+str(target)],capture_output=True,timeout=30)
        assert result.returncode==1 and not target.exists(),(label,result.returncode,result.stdout,result.stderr)
        rows.append({'name':label,'exit_code':result.returncode,'preserved_build_failure':True})
    return rows


def snippet_case(executable,output):
    output.mkdir(parents=True,exist_ok=False)
    directory=output/'literal %OPENC_SH35_SENTINEL% !& (世界)';directory.mkdir()
    candidate=directory/'openc.exe';shutil.copyfile(executable,candidate)
    source=directory/'literal %OPENC_SH35_SENTINEL% !& (source).p'
    source.write_text('import system.io;\nio.println("BROKER-π-世界");\n',encoding='utf-8')
    environment=isolated_environment(output/'state')
    environment.update(OPENC_SH35_SENTINEL='WRONG',OPENC_INTERNAL_SNIPPET_EXE='invalid.exe',OPENC_INTERNAL_SNIPPET_FILE='invalid.p')
    with GuiDesktop() as desktop:
        observer=StartupObserver(desktop,False,'editor')
        try:
            with desktop.process([candidate,'edit','--new-window',source],output,environment,output/'owner',before_resume=observer.install) as owner:
                native=desktop.windows(owner)
                window=native.wait(lambda:next(iter(native.find(False)),None),'snippet editor')['hwnd']
                native.wait(lambda:native.text(native.control(window,204))=='Opened','source ready')
                native.action(window,107)
                native.wait(lambda:native.text(native.control(window,204))=='Run finished successfully','ConPTY GUI-subsystem snippet',timeout=30)
                transcript=native.text(native.control(window,201))
                assert 'BROKER-π-世界' in transcript,transcript
                time.sleep(.2);observer.close()
                assert not observer.console_windows,observer.console_windows
                assert len(observer.windows)==1 and not observer.windows[window]['visibility_losses']
                assert not observer.windows[window]['violations'],observer.windows[window]['violations']
                native.post(window,16);assert owner.wait(15)==0
        finally:
            if hasattr(observer,'thread'):observer.close()
    result={'status':'PASS','sha256':hashlib.sha256(candidate.read_bytes()).hexdigest(),'unicode_output':transcript,'literal_percent_bang_ampersand_parentheses':True,'hostile_reserved_environment_overridden':True,'console_windows':observer.console_windows,'window':observer.windows[window]}
    write_json(output/'report.json',result)
    return result


if __name__=='__main__':
    if len(sys.argv)>1 and sys.argv[1]=='--shell-child':
        shell_child(Path(sys.argv[2]),sys.argv[3],Path(sys.argv[4]),Path(sys.argv[5]),Path(sys.argv[6]))
    elif len(sys.argv)>1 and sys.argv[1]=='--console-child':
        console_child(Path(sys.argv[2]),Path(sys.argv[3]))
    else:
        parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--executable',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);arguments=parser.parse_args()
        print(json.dumps(verify(arguments.executable.resolve(strict=True),arguments.output.resolve()),indent=2))
