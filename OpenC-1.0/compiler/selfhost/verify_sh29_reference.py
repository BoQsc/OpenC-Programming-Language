"""Verify one exact SH-29 binary from a copy-only, optionally offline directory.

No compiler bootstrap or generated-inventory writes are performed here.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager, nullcontext
import ctypes as C
from ctypes import wintypes as W
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import stat
import time

from sh28_offline import offline_copied_executable
from sh28_size_budget import inspect
from verify_sh28_workbench_metrics import configure_utf8_output

ROOT=Path(__file__).resolve().parents[2]
MIB=1024*1024


def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write_json(path,value):
    Path(path).parent.mkdir(parents=True,exist_ok=True)
    Path(path).write_text(json.dumps(value,ensure_ascii=True,indent=2)+'\n',encoding='utf-8')


def contained(directory,relative):
    """Manifest paths are portable relative paths, including on Windows."""
    if not isinstance(relative,str) or not relative or '\\' in relative or ':' in relative:
        raise ValueError('Nonportable manifest path: '+repr(relative))
    parts=PurePosixPath(relative)
    if parts.is_absolute() or any(piece in ('..','.','') for piece in relative.split('/')):
        raise ValueError('Escaping manifest path: '+relative)
    target=(Path(directory)/relative).resolve()
    if not target.is_relative_to(Path(directory).resolve()):raise ValueError(relative)
    return target


def isolated_environment(state):
    state=Path(state);state.mkdir(parents=True,exist_ok=True)
    result=os.environ.copy();system=Path(result.get('SystemRoot',r'C:\Windows'))
    result['PATH']=str(system/'System32')
    for key in list(result):
        if key.upper().startswith(('OPENC_','SH29_')) or key.upper() in ('PYTHONHOME','PYTHONPATH'):result.pop(key)
    for key,folder in [('LOCALAPPDATA','appdata-世界'),('APPDATA','roaming'),('TEMP','temp'),('TMP','temp')]:
        target=state/folder;target.mkdir(exist_ok=True);result[key]=str(target)
    return result


class OwnedProcess:
    """A pre-resume Job owns every child; every exit closes the whole tree."""
    def __init__(self,command,cwd,environment,evidence,stdin_data=None):
        self.command=list(map(str,command));self.cwd=Path(cwd);self.environment=environment
        self.evidence=Path(evidence);self.evidence.mkdir(parents=True,exist_ok=False)
        self.record={'command':self.command,'cwd':str(self.cwd),'status':'FAIL'}
        self.kernel=None;self.job=None;self.handle=None;self.pid=0;self.streams=[]
        self.stdin_data=stdin_data

    def __enter__(self):
        if os.name!='nt':raise RuntimeError('SH-29 native verification requires Windows')
        import _winapi,msvcrt
        from windows_process_measure import _job_api,_create_job
        self.kernel=_job_api();self.native_build=len(self.command)>1 and self.command[1]=='build'
        self.job=_create_job(self.kernel,(256 if self.native_build else 512)*MIB)
        inherited=[];thread=None
        try:
            input_path=os.devnull
            if self.stdin_data is not None:
                input_path=self.evidence/'stdin.bin';input_path.write_bytes(self.stdin_data)
                self.record.update(stdin_bytes=len(self.stdin_data),stdin_sha256=hashlib.sha256(self.stdin_data).hexdigest())
            self.streams=[open(input_path,'rb'),(self.evidence/'stdout.bin').open('wb'),(self.evidence/'stderr.bin').open('wb')]
            current=_winapi.GetCurrentProcess()
            for stream in self.streams:
                inherited.append(_winapi.DuplicateHandle(current,msvcrt.get_osfhandle(stream.fileno()),current,0,True,_winapi.DUPLICATE_SAME_ACCESS))
            startup=subprocess.STARTUPINFO()
            startup.dwFlags=subprocess.STARTF_USESTDHANDLES|subprocess.STARTF_USESHOWWINDOW
            # Keep development checks off the user's desktop. Hosted runners
            # have no interactive user; layout/dialog qualification runs there.
            startup.wShowWindow=4 if os.environ.get('GITHUB_ACTIONS')=='true' or os.environ.get('OPENC_PRIVATE_TEST_DESKTOP')=='1' else 7
            # SW_SHOWNOACTIVATE / SW_SHOWMINNOACTIVE; no activation/cursor API.
            startup.hStdInput,startup.hStdOutput,startup.hStdError=inherited
            startup.lpAttributeList={'handle_list':inherited}
            self.handle,thread,self.pid,_=_winapi.CreateProcess(None,subprocess.list2cmdline(self.command),
                    None,None,True,4|0x08000000,self.environment,str(self.cwd),startup)
            if not self.kernel.AssignProcessToJobObject(self.job,self.handle):raise C.WinError(C.get_last_error())
            if self.kernel.ResumeThread(thread)!=1:raise RuntimeError('Failed to resume owned primary thread')
            self.record.update(pid=self.pid,job_assigned_before_execution=True)
            return self
        except BaseException:
            if self.handle is not None:_winapi.TerminateProcess(self.handle,1)
            self.close();raise
        finally:
            if thread is not None:_winapi.CloseHandle(thread)
            for handle in inherited:_winapi.CloseHandle(handle)

    def poll(self):
        import _winapi
        return _winapi.GetExitCodeProcess(self.handle) if _winapi.WaitForSingleObject(self.handle,0)==0 else None

    def wait(self,timeout=30):
        from windows_process_measure import _process_memory
        def sample_build():
            if self.native_build:
                counters=_process_memory(self.handle)
                peak=counters.PeakWorkingSetSize
                self.record['build_peak_working_set_bytes']=max(self.record.get('build_peak_working_set_bytes',0),peak)
                self.record['build_budgets']={'job_private_bytes':256*MIB,'working_set_bytes':64*MIB}
                assert peak<=64*MIB,'Native example compiler exceeds frozen 64 MiB working-set budget'
        deadline=time.monotonic()+timeout
        while self.poll() is None:
            if time.monotonic()>=deadline:
                self.record['timed_out']=True;raise TimeoutError(self.command)
            if any(path.stat().st_size>8*MIB for path in (self.evidence/'stdout.bin',self.evidence/'stderr.bin')):
                raise RuntimeError('Owned output exceeded 8 MiB')
            sample_build()
            self.kernel.WaitForSingleObject(self.handle,10)
        sample_build()
        return self.poll()

    def close(self):
        if self.job is not None:
            self.kernel.TerminateJobObject(self.job,1)
            if self.handle is not None:self.kernel.WaitForSingleObject(self.handle,5000)
            self.kernel.CloseHandle(self.job);self.job=None
        if self.handle is not None:
            self.kernel.CloseHandle(self.handle);self.handle=None
        for stream in self.streams:stream.close()
        self.streams=[]

    def __exit__(self,kind,error,trace):
        try:
            self.record['exit_code']=self.poll() if self.handle is not None else None
            self.record['status']='PASS' if kind is None else 'FAIL'
            if error is not None:self.record['error']=repr(error)
        finally:
            self.close();self.record['owned_job_closed']=True
            write_json(self.evidence/'process.json',self.record)


class Session:
    def __init__(self,executable,output,report_filename='reference.json'):
        self.report_filename=report_filename
        self.output=Path(output).resolve();self.output.mkdir(parents=True,exist_ok=False)
        self.product=self.output/'copy alone 世界';self.product.mkdir()
        self.exe=self.product/'openc.exe';shutil.copyfile(Path(executable).resolve(strict=True),self.exe)
        self.identity=sha(executable);assert sha(self.exe)==self.identity
        assert [p.name for p in self.product.iterdir()]==['openc.exe']
        self.cwd=self.output/'foreign working directory';self.cwd.mkdir()
        self.env=isolated_environment(self.output/'private state')
        self.report={'schema':'openc.sh29.reference.v1','status':'FAIL','compiler_sha256':self.identity,
            'initial_product_files':['openc.exe'],'cases':[],'size':inspect(self.exe)}
        self.save()
        assert self.report['size']['status']=='PASS',self.report['size']

    def save(self):write_json(self.output/self.report_filename,self.report)

    def command(self,name,arguments,expected_exit=0,cwd=None,executable=None,timeout=30,stdin=None):
        index=len(self.report['cases']);slug=re.sub(r'[^A-Za-z0-9._-]','_',name)[:56]
        if index%50==0:print('SH29 command',index,name,flush=True)
        dest=self.output/'commands'/f'{index:04d}-{slug}-{hashlib.sha256(name.encode()).hexdigest()[:8]}'
        row={'name':name,'status':'FAIL'};self.report['cases'].append(row)
        try:
            with OwnedProcess([executable or self.exe,*arguments],cwd or self.cwd,self.env,dest,
                    stdin_data=None if stdin is None else stdin.encode('utf-8')) as process:
                code=process.wait(timeout);row['process']=process.record
                row['exit_code']=code
                for stream in ('stdout','stderr'):
                    raw=(dest/(stream+'.bin')).read_bytes()
                    assert len(raw)<=8*MIB
                    row[stream+'_sha256']=hashlib.sha256(raw).hexdigest()
                    row[stream]=raw.decode('utf-8',errors='strict').replace('\r\n','\n')
                assert code==expected_exit,(name,code,row)
            row['status']='PASS';return row
        except BaseException as error:
            row['error']=repr(error);raise
        finally:self.save()


def canonical_resources(root,manifest):
    document=json.loads(Path(manifest).read_text(encoding='utf-8'))
    assert document['schema']=='openc.sh29.reference_manifest.v1'
    resources={};outputs={}
    for section in ('inputs','outputs'):
        seen=set()
        for row in document[section]:
            path=contained(root,row['path']);assert row['path'] not in seen;seen.add(row['path'])
            raw=path.read_bytes()
            assert len(raw)==row['bytes'] and hashlib.sha256(raw).hexdigest()==row['sha256'],row
            if section=='outputs':outputs[row['path']]=raw
    for row in document['resources']:
        assert row['virtual_path'] not in resources
        raw=outputs[row['path']]
        assert len(raw)==row['decoded_bytes'] and hashlib.sha256(raw).hexdigest()==row['sha256']
        resources[row['virtual_path']]=raw
    return document,resources


def parse_tsv(raw,fields):
    rows=[];seen=set()
    for line in raw.decode('utf-8',errors='strict').splitlines():
        if not line:continue
        values=line.split('\t');assert len(values) in ((fields,) if isinstance(fields,int) else fields),repr(line)
        assert re.fullmatch(r'[A-Za-z0-9._-]+',values[0]) and values[0] not in seen,values
        seen.add(values[0]);rows.append(values)
    assert rows,'Empty reference index';return rows


class Topic(list):
    def __init__(self,values):
        super().__init__(values[:4]);self.offset=int(values[4]) if len(values)>=6 else 0;self.length=int(values[5]) if len(values)>=6 else 0
        if self[3]=='alias':assert len(values)==6,values
        assert self.offset>=0 and self.length>=0,values


def reference_index(resources):
    rows=[Topic(row) for row in parse_tsv(resources['@openc/docs/index.tsv'],(4,6))]
    for row in rows:
        raw=resources[row[2]]
        assert row.offset+row.length<=len(raw),row
        raw[:row.offset].decode('utf-8',errors='strict')
        raw[row.offset:row.offset+row.length].decode('utf-8',errors='strict')
        if row[3]=='alias':assert row.length>0,row
    return rows


def verify_cli(session,resources):
    index=reference_index(resources)
    # Exact output framing is filled from the runtime contract, never guessed.
    default=session.command('docs-index',['docs'])
    listed=session.command('docs-list',['docs','--list'])
    assert default['stdout']==listed['stdout'],'Default redirected docs differs from --list'
    primary=[row for row in index if row[3]!='alias']
    def listing_ids(value):
        return [line.split('\t',1)[0] for line in value.splitlines() if '\t' in line]
    assert listing_ids(listed['stdout'])==[row[0] for row in primary], 'List must contain primary topics once, without aliases'
    for indexed in index:
        identifier,title,virtual,kind=indexed
        expected=resources[virtual].decode('utf-8',errors='strict')
        topic=session.command('topic-'+identifier,['docs',identifier])
        if kind=='alias':
            section=resources[virtual][indexed.offset:indexed.offset+indexed.length].decode('utf-8')
            assert section in topic['stdout'],(identifier,'canonical section absent')
            context=next(row for row in primary if row[2]==virtual)
            assert context[0] in topic['stdout'] or context[1] in topic['stdout'] or (
                'Reference entry: '+identifier in topic['stdout'] and 'full module/chapter topic' in topic['stdout']), (identifier,'lookup context absent')
            if identifier.startswith('OPENC-'):assert identifier in topic['stdout']
            topic.update(section_byte_offset=indexed.offset,section_byte_length=indexed.length,
                         section_sha256=hashlib.sha256(section.encode('utf-8')).hexdigest())
        else:assert topic['stdout']==expected,(identifier,'canonical topic differs')
        topic['canonical_resource']=virtual;topic['canonical_sha256']=hashlib.sha256(resources[virtual]).hexdigest()
        topic.pop('stdout');topic.pop('stderr');session.save()
    diagnostic=next(row[0] for row in index if row[0].startswith('OPENC-'))
    for query in ('memory','return','diagnostic','system.io.print',diagnostic,'sh29-no-match-6a6cfecb'):
        expected=[row[0] for row in index if (query.lower() in row[0].lower() if row[3]=='alias' else
            any(query.lower() in value.lower() for value in (row[0],row[1],resources[row[2]].decode('utf-8'))))]
        for variant in (query.lower(),query.upper()):
            found=session.command('search-'+variant,['docs','--search',variant])
            assert listing_ids(found['stdout'])==expected,(variant,expected,found['stdout'])
    for name,args,code in [('unknown-topic',['docs','sh29-no-such-topic'],1),
                           ('missing-search',['docs','--search'],64),
                           ('oversize-search',['docs','--search','q'*1025],64),
                           ('unknown-option',['docs','--sh29-no-option'],64),
                           ('unknown-example',['docs','--export-example','sh29-no-example',str(session.output/'must-not-exist')],1)]:
        failed=session.command(name,args,code)
        if code==1:assert 'OPENC-DOCS' in failed['stderr'],failed
    assert not (session.output/'must-not-exist').exists()
    session.report['topic_count']=len(index)
    session.report['alias_count']=sum(row[3]=='alias' for row in index)
    return index


def exported_files(directory):
    return {path.relative_to(directory).as_posix():path.read_bytes() for path in Path(directory).rglob('*') if path.is_file()}


def verify_export(session,resources,identifier,destination):
    rows=[]
    for line in resources['@openc/docs/examples/files.tsv'].decode('utf-8').splitlines():
        values=line.split('\t');assert len(values)==3,line
        if values[0]==identifier:rows.append(values)
    assert rows,identifier
    expected={relative:resources[virtual] for _,relative,virtual in rows}
    assert len(expected)==len(rows),'Duplicate export path'
    for relative in expected:contained(destination,relative)
    result=session.command('export-'+identifier,['docs','--export-example',identifier,str(destination)])
    assert exported_files(destination)==expected,identifier
    entry=next(row[3] for row in parse_tsv(resources['@openc/docs/examples/index.tsv'],4) if row[0]==identifier)
    assert Path(result['stdout'].strip()).resolve()==contained(destination,entry),result
    sentinel=destination/'sh29-preserve-existing.txt';sentinel.write_bytes(b'owned sentinel\x00\xff')
    before=exported_files(destination)
    session.command('reject-overwrite-'+identifier,['docs','--export-example',identifier,str(destination)],1)
    assert exported_files(destination)==before,'Rejected export modified existing destination'
    sentinel.unlink()
    return expected


def verify_examples(session,root,manifest,resources):
    document=json.loads(Path(manifest).read_text(encoding='utf-8'))
    assert document['schema']=='openc.sh29.examples.v1'
    examples=document['examples'];assert examples
    embedded=parse_tsv(resources['@openc/docs/examples/index.tsv'],4)
    assert {row[0] for row in embedded}=={row['id'] for row in examples}
    listed=session.command('examples-list',['docs','--examples'])
    assert listed['stdout']==resources['@openc/docs/examples/index.tsv'].decode('utf-8')
    identifier=examples[0]['id']
    empty=session.output/'existing empty export';empty.mkdir()
    session.command('reject-existing-empty',['docs','--export-example',identifier,str(empty)],1)
    assert not list(empty.iterdir())
    blocked=session.output/'readonly-destination';blocked.write_bytes(b'owned read-only sentinel')
    blocked.chmod(stat.S_IREAD)
    try:
        session.command('reject-readonly-destination',['docs','--export-example',identifier,str(blocked)],1)
        assert blocked.read_bytes()==b'owned read-only sentinel'
    finally:blocked.chmod(stat.S_IREAD|stat.S_IWRITE)
    count=0
    for example in examples:
        identifier=example['id'];directory=session.output/'exported examples'/identifier
        directory.parent.mkdir(exist_ok=True)
        source_root=contained(Path(manifest).parent,example['directory'])
        expected=verify_export(session,resources,identifier,directory)
        assert set(expected)==set(example['resource_files'])
        for relative in example['resource_files']:
            assert expected[relative]==contained(source_root,relative).read_bytes(),(identifier,relative)
        executable=directory/'sh29-example.exe'
        if example['mode']=='native':
            project=contained(directory,example['project'])
            session.command('build-'+identifier,['build','--project='+str(project),'--output='+str(executable)],cwd=directory,timeout=120)
            assert executable.is_file()
        for case in example['cases']:
            working=session.output/'example runs'/identifier/case['id'];working.mkdir(parents=True)
            for fixture in case.get('fixture_files',[]):
                target=contained(working,fixture['path']);target.parent.mkdir(parents=True,exist_ok=True)
                target.write_bytes(fixture['text'].encode('utf-8') if 'text' in fixture else contained(directory,fixture['source']).read_bytes())
            arguments=list(case.get('args',example.get('args',[])))
            source=contained(directory,example['source'])
            if example['mode']=='native':command=arguments;program=executable
            elif example['mode']=='script':command=['script',str(source),'--',*arguments];program=None
            elif example['mode']=='eval':command=['eval',source.read_text(encoding='utf-8').rstrip('\n')];program=None
            else:raise ValueError('Unknown example mode '+example['mode'])
            result=session.command('run-'+identifier+'-'+case['id'],command,case.get('expected_exit',0),cwd=working,
                executable=program,timeout=example.get('run_timeout_seconds',5),stdin=case.get('stdin'))
            assert result['stdout']==case['expected_stdout'] and result['stderr']==case.get('expected_stderr',''),result
            for file in case.get('expected_files',[]):assert contained(working,file['path']).read_bytes()==file['text'].encode('utf-8'),file
            for file in case.get('absent_files',[]):assert not contained(working,file).exists(),file
            count+=1
    session.report['example_count']=len(examples);session.report['example_case_count']=count
    return document


def main():
    configure_utf8_output();parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--root',type=Path,default=ROOT)
    parser.add_argument('--manifest',type=Path,default=ROOT/'docs/reference/sh29_manifest.json')
    parser.add_argument('--examples-manifest',type=Path,default=ROOT/'docs/sh29_examples/manifest.json')
    parser.add_argument('--offline',action='store_true')
    args=parser.parse_args();session=None
    try:
        session=Session(args.executable,args.output)
        publication,resources=canonical_resources(args.root,args.manifest)
        session.report.update(reference_manifest_sha256=sha(args.manifest),examples_manifest_sha256=sha(args.examples_manifest),
            source_inputs=publication['inputs'],source_input_fingerprint=hashlib.sha256(json.dumps(publication['inputs'],sort_keys=True,separators=(',',':')).encode()).hexdigest(),
            verifier_sha256={path.name:sha(path) for path in [Path(__file__),Path(__file__).with_name('verify_sh29_gui.py')]})
        isolation={'status':'NOT_REQUESTED','network_isolation_asserted':False,'cleanup_verified':False}
        with (offline_copied_executable(session.exe,session.output/'offline') if args.offline else nullcontext(isolation)) as isolation:
            session.report['offline']=isolation
            session.report['qualification_mode']='OFFLINE' if args.offline else 'DIAGNOSTIC_WITHOUT_OFFLINE'
            index=verify_cli(session,resources)
            examples=verify_examples(session,args.root,args.examples_manifest,resources)
            from verify_sh29_gui import verify_tui
            session.report['tui']=verify_tui(session.exe,session.cwd,session.env,session.output/'tui',index,resources,examples)
        assert sha(session.exe)==session.identity,'Copied executable changed'
        assert sha(args.manifest)==session.report['reference_manifest_sha256'],'Reference manifest changed during verification'
        assert sha(args.examples_manifest)==session.report['examples_manifest_sha256'],'Examples manifest changed during verification'
        canonical_resources(args.root,args.manifest)
        if args.offline:assert isolation['status']=='PASS' and isolation['cleanup_verified']
        session.report['status']='PASS';session.save();return 0
    except BaseException as error:
        if session is not None:session.report['error']=repr(error);session.save()
        print(str(error));return 1
    finally:
        if session is not None:
            if args.offline and (session.output/'offline/report.json').is_file():
                session.report['offline']=json.loads((session.output/'offline/report.json').read_text(encoding='utf-8'))
            session.report['copied_sha256_after']=sha(session.exe);session.save()


if __name__=='__main__':raise SystemExit(main())
