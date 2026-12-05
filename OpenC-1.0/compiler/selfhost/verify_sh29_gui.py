"""SH-29 reader checks through owned Win32 messages, without foreground APIs."""
from __future__ import annotations

import ctypes as C
from ctypes import wintypes as W
from pathlib import Path
import time
import json
import re
import struct
import subprocess
import sys
import threading
import traceback
import os

from verify_sh29_reference import OwnedProcess,write_json,exported_files
from verify_sh28_workbench_gui import install_scene_lookup


class Windows:
    def __init__(self,owner):
        self.owner=owner;self.user=C.WinDLL('user32',use_last_error=True)
        self.dwm=C.WinDLL('dwmapi')
        self.dwm.DwmGetWindowAttribute.argtypes=[W.HWND,W.DWORD,C.c_void_p,W.DWORD]
        self.dwm.DwmGetWindowAttribute.restype=C.c_long
        self.callback=C.WINFUNCTYPE(W.BOOL,W.HWND,W.LPARAM)
        signatures={
            'EnumWindows':([self.callback,W.LPARAM],W.BOOL),
            'GetWindowThreadProcessId':([W.HWND,C.POINTER(W.DWORD)],W.DWORD),
            'GetClassNameW':([W.HWND,W.LPWSTR,C.c_int],C.c_int),
            'GetWindowTextW':([W.HWND,W.LPWSTR,C.c_int],C.c_int),
            'GetDlgItem':([W.HWND,C.c_int],W.HWND),
            'IsWindowVisible':([W.HWND],W.BOOL),
            'IsWindow':([W.HWND],W.BOOL),
            'IsIconic':([W.HWND],W.BOOL),
            'IsWindowEnabled':([W.HWND],W.BOOL),
            'GetAncestor':([W.HWND,W.UINT],W.HWND),
            'GetScrollPos':([W.HWND,C.c_int],C.c_int),
            'GetWindowLongPtrW':([W.HWND,C.c_int],C.c_ssize_t),
            'GetClientRect':([W.HWND,C.POINTER(W.RECT)],W.BOOL),
            'GetWindowRect':([W.HWND,C.POINTER(W.RECT)],W.BOOL),
            'ScreenToClient':([W.HWND,C.POINTER(W.POINT)],W.BOOL),
            'GetDpiForWindow':([W.HWND],W.UINT),
            'GetSystemMetrics':([C.c_int],C.c_int),
            'SendMessageTimeoutW':([W.HWND,W.UINT,W.WPARAM,W.LPARAM,W.UINT,W.UINT,C.POINTER(C.c_size_t)],W.LPARAM),
            'PostMessageW':([W.HWND,W.UINT,W.WPARAM,W.LPARAM],W.BOOL),
        }
        for name,(arguments,result) in signatures.items():
            function=getattr(self.user,name);function.argtypes=arguments;function.restype=result
        install_scene_lookup(self.user)
        if os.environ.get('OPENC_PRIVATE_TEST_DESKTOP')=='1':
            self.user.GetThreadDesktop.argtypes=[W.DWORD];self.user.GetThreadDesktop.restype=W.HANDLE
            self.owner.kernel.GetCurrentThreadId.restype=W.DWORD
            desktop=self.user.GetThreadDesktop(self.owner.kernel.GetCurrentThreadId())
            self.user.EnumDesktopWindows.argtypes=[W.HANDLE,self.callback,W.LPARAM];self.user.EnumDesktopWindows.restype=W.BOOL
            def enumerate_private(callback,parameter):
                C.set_last_error(0)
                result=self.user.EnumDesktopWindows(desktop,callback,parameter)
                if not result and C.get_last_error():raise C.WinError(C.get_last_error())
                return True
            self.user.EnumWindows=enumerate_private
        self.owner.kernel.OpenProcess.argtypes=[W.DWORD,W.BOOL,W.DWORD]
        self.owner.kernel.OpenProcess.restype=W.HANDLE
        self.owner.kernel.IsProcessInJob.argtypes=[W.HANDLE,W.HANDLE,C.POINTER(W.BOOL)]
        self.owner.kernel.IsProcessInJob.restype=W.BOOL
        self.owner.kernel.QueryInformationJobObject.argtypes=[W.HANDLE,C.c_int,C.c_void_p,W.DWORD,C.POINTER(W.DWORD)]
        self.owner.kernel.QueryInformationJobObject.restype=W.BOOL
        self.owner.kernel.GetExitCodeProcess.argtypes=[W.HANDLE,C.POINTER(W.DWORD)]
        self.owner.kernel.GetExitCodeProcess.restype=W.BOOL

    def job_pids(self):
        capacity=32
        while capacity<=4096:
            buffer=C.create_string_buffer(8+capacity*C.sizeof(C.c_size_t));returned=W.DWORD()
            if self.owner.kernel.QueryInformationJobObject(self.owner.job,3,buffer,len(buffer),C.byref(returned)):
                count=C.c_uint32.from_buffer(buffer,4).value
                assert count<=capacity
                return list((C.c_size_t*count).from_buffer(buffer,8))
            error=C.get_last_error()
            if error!=234:raise C.WinError(error)
            capacity*=2
        raise AssertionError('Owned Job PID list exceeded 4096 processes')

    def identity(self,window):
        pid=W.DWORD();thread=self.user.GetWindowThreadProcessId(window,C.byref(pid))
        return {'hwnd':window,'pid':pid.value,'thread':thread,'is_window':bool(self.user.IsWindow(window))}

    def job_memory(self):
        from windows_process_measure import JobObjectExtendedLimitInformation
        limits=JobObjectExtendedLimitInformation()
        assert self.owner.kernel.QueryInformationJobObject(self.owner.job,9,C.byref(limits),C.sizeof(limits),None)
        return {'job_limit_bytes':limits.JobMemoryLimit,'process_limit_bytes':limits.ProcessMemoryLimit,
                'peak_job_private_bytes':limits.PeakJobMemoryUsed,'peak_process_private_bytes':limits.PeakProcessMemoryUsed,
                'limit_flags':limits.BasicLimitInformation.LimitFlags,
                'violation_notifications':'not configured; peak/limit observations only'}

    def owns(self,window):
        pid=W.DWORD();self.user.GetWindowThreadProcessId(window,C.byref(pid))
        handle=self.owner.kernel.OpenProcess(0x1000,False,pid.value)
        if not handle:return False
        try:
            inside=W.BOOL()
            return bool(self.owner.kernel.IsProcessInJob(handle,self.owner.job,C.byref(inside)) and inside.value)
        finally:self.owner.kernel.CloseHandle(handle)

    def message(self,window,message,wparam=0,lparam=0):
        self.owner.record['last_native_message']={'window':window,'message':message}
        assert self.owns(window),('Unowned HWND',window)
        result=C.c_size_t()
        assert self.user.SendMessageTimeoutW(window,message,wparam,lparam,2,1000,C.byref(result)),(window,message,C.get_last_error())
        return result.value

    def post(self,window,message,wparam=0,lparam=0):
        self.owner.record['last_native_post']={'window':window,'message':message,'wparam':wparam}
        assert self.owns(window)
        assert self.user.PostMessageW(window,message,wparam,lparam)

    def text(self,window):
        data=C.create_unicode_buffer(1048578)
        self.message(window,13,len(data),C.addressof(data))
        return data.value.replace('\r\n','\n')

    def set_text(self,window,value):
        data=C.create_unicode_buffer(value)
        self.message(window,12,0,C.addressof(data))

    def control(self,window,number):
        assert self.owns(window)
        child=self.user.GetDlgItem(window,number)
        assert child and self.owns(child),(number,window)
        return child

    def windows(self):
        found=[];pids=self.job_pids();errors=[]
        @self.callback
        def visit(window,_):
            identity=self.identity(window)
            if identity['pid'] in pids and self.owns(window):
                try:
                    name=C.create_unicode_buffer(128);self.user.GetClassNameW(window,name,128)
                    # Root captions are maintained by Windows. Do not send
                    # WM_GETTEXT to every owned thread's auxiliary/IME window:
                    # those can exist without servicing application messages.
                    # Control contents still use the strict message route.
                    title=C.create_unicode_buffer(4096)
                    self.user.GetWindowTextW(window,title,len(title))
                    found.append({**identity,'class':name.value,'title':title.value})
                except BaseException as error:
                    # A discovered owned window may disappear during discovery.
                    # An owned, live window's API failures remain fatal.
                    if self.owns(window):errors.append(error)
            return True
        assert self.user.EnumWindows(visit,0)
        if errors:raise errors[0]
        self.owner.record['last_discovery']={'job_pids':pids,'windows':found,'caption_method':'GetWindowTextW'}
        return found

    def wait(self,predicate,description,timeout=5,allow_dialog=False):
        deadline=time.monotonic()+timeout
        while time.monotonic()<deadline:
            result=predicate()
            if result:return result
            dialogs=[row for row in self.windows() if row['class']=='#32770' and self.user.IsWindowVisible(row['hwnd'])]
            assert allow_dialog or not dialogs,('Unexpected owned modal',description,dialogs)
            time.sleep(.005)
        raise AssertionError('Timed out: '+description)

    def find(self,reader):
        return [row for row in self.windows() if row['class']=='OpenC.SH28.Workbench.v1' and
            self.user.IsWindowVisible(row['hwnd']) and
            not self.application_cloaked(row['hwnd']) and
            (row['title'].startswith('OpenC reference') if reader else row['title'].startswith('OpenC Editor - '))]

    def application_cloaked(self,window):
        value=W.DWORD()
        result=self.dwm.DwmGetWindowAttribute(window,14,C.byref(value),4)
        return result>=0 and bool(value.value&1)

    def action(self,window,number):self.post(window,273,number,0)

    def list_items(self,browser):
        count=self.message(browser,395);assert count<=4096
        result=[]
        for index in range(count):
            length=self.message(browser,394,index);assert length<65536
            data=C.create_unicode_buffer(length+1);self.message(browser,393,index,C.addressof(data))
            result.append(data.value)
        return result

    def tab_items(self,tabs):
        # TCM_* messages do not marshal pointers across processes. Allocate a
        # temporary TCITEMW only inside a verified member of this owned Job.
        assert self.owns(tabs)
        k=self.owner.kernel
        k.VirtualAllocEx.argtypes=[W.HANDLE,C.c_void_p,C.c_size_t,W.DWORD,W.DWORD];k.VirtualAllocEx.restype=C.c_void_p
        k.VirtualFreeEx.argtypes=[W.HANDLE,C.c_void_p,C.c_size_t,W.DWORD];k.VirtualFreeEx.restype=W.BOOL
        k.WriteProcessMemory.argtypes=[W.HANDLE,C.c_void_p,C.c_void_p,C.c_size_t,C.POINTER(C.c_size_t)];k.WriteProcessMemory.restype=W.BOOL
        k.ReadProcessMemory.argtypes=[W.HANDLE,C.c_void_p,C.c_void_p,C.c_size_t,C.POINTER(C.c_size_t)];k.ReadProcessMemory.restype=W.BOOL
        process=k.OpenProcess(0x38,False,self.identity(tabs)['pid']);assert process
        remote=k.VirtualAllocEx(process,None,16384,0x3000,4);assert remote
        try:
            count=self.message(tabs,4868);assert 0<count<=32
            names=[];rectangles=[]
            for index in range(count):
                raw=struct.pack('<III4xQiiq',1,0,0,remote+48,4096,0,0)
                data=C.create_string_buffer(raw);written=C.c_size_t()
                assert k.WriteProcessMemory(process,remote,data,len(raw),C.byref(written)) and written.value==len(raw)
                assert self.message(tabs,4924,index,remote)
                result=C.create_string_buffer(8192);read=C.c_size_t()
                assert k.ReadProcessMemory(process,remote+48,result,len(result),C.byref(read)) and read.value==len(result)
                names.append(result.raw.decode('utf-16-le').split('\0',1)[0])
                assert self.message(tabs,4874,index,remote)
                rectangle=C.create_string_buffer(16)
                assert k.ReadProcessMemory(process,remote,rectangle,16,C.byref(read)) and read.value==16
                rectangles.append(list(struct.unpack('<iiii',rectangle.raw)))
            assert len({rectangle[1] for rectangle in rectangles})==1,('tabs are not horizontal',rectangles)
            return names
        finally:
            assert k.VirtualFreeEx(process,remote,0,0x8000);k.CloseHandle(process)

    def presentation_pending(self,window):
        self.user.GetAncestor.argtypes=[W.HWND,W.UINT];self.user.GetAncestor.restype=W.HWND
        self.user.GetPropW.argtypes=[W.HWND,W.LPCWSTR];self.user.GetPropW.restype=C.c_void_p
        root=self.user.GetAncestor(window,2) or window
        return bool(self.user.GetPropW(root,'OpenC.Geometry.Pending.v1') or self.user.GetPropW(root,'OpenC.Paint.Transaction.v1'))

    def layout(self,window):
        self.wait(lambda:not self.presentation_pending(window),'committed layout',timeout=.5)
        client=W.RECT();assert self.user.GetClientRect(window,C.byref(client))
        result={'dpi':self.user.GetDpiForWindow(window),'client':[client.left,client.top,client.right,client.bottom],
                'monitor_count':self.user.GetSystemMetrics(80),'controls':{}}
        for number in (100,101,102,105,107,200,201,202,203,204,205,206):
            bounds=W.RECT();assert self.user.GetWindowRect(self.control(window,number),C.byref(bounds))
            first=W.POINT(bounds.left,bounds.top);last=W.POINT(bounds.right,bounds.bottom)
            assert self.user.ScreenToClient(window,C.byref(first)) and self.user.ScreenToClient(window,C.byref(last))
            rectangle=[first.x,first.y,last.x,last.y];result['controls'][number]=rectangle
            assert 0<=first.x<last.x<=client.right and 0<=first.y<last.y<=client.bottom,(number,rectangle,result)
        page=result['controls'][200];links=result['controls'][201];topics=result['controls'][203]
        assert topics[2]<=page[0] and page[3]<=links[1],result
        return result


def visible_example_window(native):
    rows=[row for row in native.windows() if row['class'].casefold()=='static'
          and row['title']=='Ready 世界🙂' and native.user.IsWindowVisible(row['hwnd'])]
    assert len(rows)<=1,('Ambiguous owned example windows',rows)
    return next(iter(rows),None)


def hold_example_window(native, window, seconds=2):
    """The old demo self-closed after 1.2s; require a live visible window past it."""
    start=time.monotonic();observations=0
    while time.monotonic()-start<seconds:
        assert native.identity(window['hwnd'])=={key:window[key] for key in ('hwnd','pid','thread','is_window')}, 'Example window owner/lifetime changed'
        assert native.owns(window['hwnd']) and native.user.IsWindowVisible(window['hwnd']), 'Example window closed itself'
        assert not native.user.IsIconic(window['hwnd']), 'Interactive example opened minimized'
        observations+=1;time.sleep(.05)
    return {'visible_seconds_before_close':time.monotonic()-start,'live_visible_observations':observations,
            'window':window,'past_old_1_2_second_deadline':True}


def verify_window_example(native, target, report):
    # This gate intentionally observes a visible user workflow. Keep local
    # development off the user's desktop; full qualification runs on Actions.
    if os.environ.get('GITHUB_ACTIONS')!='true' and os.environ.get('OPENC_PRIVATE_TEST_DESKTOP')!='1':
        raise RuntimeError('Visible window example qualification requires the hosted Windows desktop')
    from verify_sh28_workbench_gui import post_owned_button
    result={'status':'FAIL','runs':[],'input':'owned control messages; no activation/cursor API'}
    report['window_example']=result
    editor=native.control(target,200);terminal=native.control(target,201);status=native.control(target,204)
    original=native.text(editor);editor_pid=native.identity(target)['pid']
    def button(number):
        record={};post_owned_button(native.user,target,number,editor_pid,record);return record
    for mode in ('Run button','F5'):
        record={'start':mode};result['runs'].append(record)
        assert visible_example_window(native) is None
        if mode=='Run button':record['action']=button(107)
        else:native.post(editor,256,116,0) # VK_F5, handled by the real editor route
        window=native.wait(lambda:visible_example_window(native),'visible default window from '+mode)
        assert window['pid']!=editor_pid,'Example window replaced its editor'
        record.update(hold_example_window(native,window))
        assert native.text(status)!='Run finished successfully','Run finished before the window was closed'
        native.post(window['hwnd'],16) # WM_CLOSE, normal title-bar Close route
        native.wait(lambda:not native.user.IsWindow(window['hwnd']),'example normal Close')
        native.wait(lambda:native.text(status)=='Run finished successfully' and
                    'window_result=0' in native.text(terminal).splitlines(),'example successful normal completion')
        assert native.text(editor)==original,'Running example changed its source'
        assert visible_example_window(native) is None
        record.update(status='PASS',normal_close=True,output=native.text(terminal))
    stop={'start':'Run button','action':button(107)};result['stop']=stop
    window=native.wait(lambda:visible_example_window(native),'visible window before Stop')
    native.wait(lambda:native.text(native.control(target,107))=='Stop (F8)','combined Stop state')
    stop['window']=window;stop['action_stop']=button(107)
    native.wait(lambda:native.text(status)=='Stopped' and not native.user.IsWindow(window['hwnd']),'Stop closes example window')
    assert visible_example_window(native) is None and native.text(editor)==original
    stop.update(status='PASS',window_closed=True,editor_preserved=True)
    result['status']='PASS'


def verify_input_example(native, target, report):
    terminal=native.control(target,201);status=native.control(target,204);editor=native.control(target,200)
    original=native.text(editor);result={'status':'FAIL','runs':[]};report['input_example']=result
    for mode,name,greeting in [('Run button','Ada 世界🙂','Hello, Ada 世界🙂!'),('F5','','Hello, stranger!')]:
        if mode=='Run button':native.action(target,107)
        else:native.post(editor,256,116)
        native.wait(lambda:native.text(status).startswith('Running your code') and
                    'What is your name?' in native.text(terminal),'input example prompt',timeout=30)
        encoded=(name+'\r').encode('utf-16-le')
        for offset in range(0,len(encoded),2):native.post(terminal,258,int.from_bytes(encoded[offset:offset+2],'little'))
        native.wait(lambda:native.text(status)=='Run finished successfully' and greeting in native.text(terminal),
                    'input example greeting',timeout=20)
        assert native.text(editor)==original
        result['runs'].append({'start':mode,'answer':name,'expected_greeting':greeting,'output':native.text(terminal),'status':'PASS'})
    native.action(target,107)
    native.wait(lambda:native.text(status).startswith('Running your code') and
                'What is your name?' in native.text(terminal),'waiting input before Stop',timeout=30)
    native.wait(lambda:native.text(native.control(target,107))=='Stop (F8)','combined Stop state')
    native.action(target,107)
    native.wait(lambda:native.text(status)=='Stopped','Stop cancels waiting input')
    assert native.text(editor)==original
    result.update(status='PASS',stop_while_waiting=True,source_preserved=True)


def verify_reader(executable,cwd,environment,output,index,resources,examples):
    """Direct reader, then workbench F1, using the same copied binary."""
    output=Path(output);report={'status':'FAIL','foreground_calls':False,'clipboard_or_registry_changes':False,'checks':[]}
    workbench=reader=None;watched=[]
    try:
        primary=[row for row in index if row[3]!='alias']
        topic=next(row for row in reversed(primary) if row[2]!=primary[0][2] and row[3]=='topic')
        with OwnedProcess([executable,'docs','--gui',topic[0]],cwd,environment,output/'reader-process') as owner:
            native=Windows(owner)
            reader=native.wait(lambda:next(iter(native.find(True)),None),'native reference reader')['hwnd']
            page=native.control(reader,200);search=native.control(reader,202);browser=native.control(reader,203)
            expected=resources[topic[2]].decode('utf-8').replace('\r\n','\n')
            native.wait(lambda:native.text(page)==expected,'exact canonical reader page')
            assert native.user.GetWindowLongPtrW(page,-16)&0x800,'Reader page is not ES_READONLY'
            report['checks'].append({'name':'direct-topic','topic':topic[0],'page':native.text(page)})
            native.user.SetThreadDpiAwarenessContext.argtypes=[C.c_void_p]
            native.user.SetThreadDpiAwarenessContext.restype=C.c_void_p
            old_dpi=native.user.SetThreadDpiAwarenessContext(C.c_void_p(-4))
            try:
                report['layout']=native.layout(reader)
                report['dpi_coverage']={str(report['layout']['dpi']):'PASS'}
                if report['layout']['monitor_count']==1:
                    for dpi in (96,144):
                        if report['layout']['dpi']!=dpi:report['dpi_coverage'][str(dpi)]='UNAVAILABLE: single host monitor uses a different DPI'
                from verify_sh28_workbench_gui import capture_owned_window
                try:
                    capture_owned_window(native.user,reader,output)
                    report['owned_reader_screenshot']=str(output/'native-window.png')
                except ImportError as error:report['screenshot_unavailable']=str(error)
            finally:
                if old_dpi:native.user.SetThreadDpiAwarenessContext(old_dpi)
            alias=max((row for row in index if row[3]=='alias'),key=lambda row:row.offset)
            native.set_text(search,alias[0]);native.action(reader,105)
            alias_page=resources[alias[2]].decode('utf-8').replace('\r\n','\n')
            native.wait(lambda:native.text(page)==alias_page,'alias retains full canonical GUI page')
            byte_prefix=resources[alias[2]][:alias.offset].decode('utf-8')
            byte_section=resources[alias[2]][alias.offset:alias.offset+alias.length].decode('utf-8')
            page_class=C.create_unicode_buffer(128);native.user.GetClassNameW(page,page_class,len(page_class))
            rich=page_class.value.upper().startswith('RICHEDIT')
            first=len((byte_prefix if rich else byte_prefix.replace('\n','\r\n')).encode('utf-16-le'))//2
            last=first+len((byte_section if rich else byte_section.replace('\n','\r\n')).encode('utf-16-le'))//2
            begin=W.DWORD();end=W.DWORD()
            native.message(page,176,C.addressof(begin),C.addressof(end))
            native.wait(lambda:(native.message(page,176,C.addressof(begin),C.addressof(end)) is not None) and
                begin.value==first and first<=end.value<=last,'alias jumps to canonical UTF-16 range')
            report['checks'].append({'name':'alias-anchor-jump','alias':alias[0],
                'canonical_byte_range':[alias.offset,alias.offset+alias.length],
                'selection':[begin.value,end.value]})
            native.set_text(search,topic[0]);native.action(reader,105)
            native.wait(lambda:native.text(page)==expected,'restore canonical topic before history test')
            # Navigation and search assertions are wired against the generated
            # index, never hard-coded row numbers from an unrelated build.
            native.action(reader,100)
            index_page=resources[primary[0][2]].decode('utf-8').replace('\r\n','\n')
            native.wait(lambda:native.text(page)==index_page,'Index navigation')
            native.action(reader,101);native.wait(lambda:native.text(page)==expected,'Back navigation')
            native.wait(lambda:native.message(browser,392)==primary.index(topic),'Back restores highlighted topic')
            native.action(reader,102);native.wait(lambda:native.text(page)==index_page,'Forward navigation')
            report['checks'].append({'name':'index-back-forward'})
            native.wait(lambda:[value.split('  ',1)[0] for value in native.list_items(browser)]==[row[0] for row in primary],'complete primary topic list')
            query='memory'
            native.set_text(search,query);native.action(reader,105)
            expected_ids=[row[0] for row in index if (query in row[0].lower() if row[3]=='alias' else
                any(query in value.lower() for value in (row[0],row[1],resources[row[2]].decode('utf-8'))))]
            native.wait(lambda:[value.split('  ',1)[0] for value in native.list_items(browser)]==expected_ids,'exact reader search results')
            report['checks'].append({'name':'reader-search','query':query,'expected_ids':expected_ids})
            by_id={row[0]:row for row in index}
            linked=next(row for row in primary if any(by_id[target][2]!=row[2]
                for target in re.findall(r'\[\[([A-Za-z0-9._-]+)\]\]',resources[row[2]].decode('utf-8'))))
            linked_body=resources[linked[2]].decode('utf-8').replace('\r\n','\n')
            native.set_text(search,linked[0]);native.action(reader,105)
            native.wait(lambda:native.text(page)==linked_body,'linked canonical page')
            related=native.control(reader,201)
            links=list(dict.fromkeys(re.findall(r'\[\[([A-Za-z0-9._-]+)\]\]',linked_body)))[:512]
            assert links
            native.wait(lambda:native.message(related,395)==len(links),'deduplicated related topic list')
            selected_link=next(i for i,target in enumerate(links) if by_id[target][2]!=linked[2])
            destination=by_id[links[selected_link]]
            native.message(related,390,selected_link) # LB_SETCURSEL; reader polls actual selection
            native.wait(lambda:native.text(page)==resources[destination[2]].decode('utf-8').replace('\r\n','\n'),'related-page navigation')
            native.action(reader,101);native.wait(lambda:native.text(page)==linked_body,'Back after related link')
            report['checks'].append({'name':'related-topic-navigation','from':linked[0],'to':links[selected_link],'related_count':len(links)})
            native.set_text(search,'SH29-NO-MATCH-6a6cfecb');native.action(reader,105)
            native.wait(lambda:native.message(browser,395)==0 and 'No matching topics' in native.text(page),'empty search results')
            assert native.message(related,395)==0,'No-result search left stale related links'
            native.post(reader,16)
            owner.wait(5)

        with OwnedProcess([executable,'gui'],cwd,environment,output/'workbench-process') as owner:
            native=Windows(owner)
            workbench=native.wait(lambda:next(iter(native.find(False)),None),'owned workbench')['hwnd']
            editor=native.control(workbench,200)
            reference_button=native.control(workbench,116)
            assert native.user.IsWindowVisible(reference_button),'Reference entry point is not visible'
            report['checks'].append({'name':'visible-reference-button','control':116,'caption':native.text(reference_button)})
            sentinel='// SH29 dirty buffer 世界🙂\n'
            native.set_text(editor,sentinel.replace('\n','\r\n'));native.message(editor,185,1,0)
            native.wait(lambda:native.text(workbench).endswith(' *'),'dirty workbench model')
            before_title=native.text(workbench)
            native.post(editor,256,112,0) # F1
            row=native.wait(lambda:next(iter(native.find(True)),None),'F1 separate reference reader')
            reader=row['hwnd'];pid=W.DWORD();native.user.GetWindowThreadProcessId(reader,C.byref(pid))
            assert pid.value!=owner.pid,'F1 replaced the workbench process'
            assert native.text(editor)==sentinel and native.text(workbench)==before_title
            report['checks'].append({'name':'F1-buffer-preserved','title':before_title,'reader_pid':pid.value})
            native.post(reader,16)
            native.wait(lambda:not native.find(True),'F1 reader closed')
            native.action(workbench,116)
            reader=native.wait(lambda:next(iter(native.find(True)),None),'visible Reference button reader')['hwnd']
            search=native.control(reader,202);page=native.control(reader,200)
            reader_identity=native.identity(reader)
            reader_handle=owner.kernel.OpenProcess(0x1000,False,reader_identity['pid'])
            assert reader_handle;watched.append((owner.kernel,reader_handle))
            report['example_lifecycle']=[]
            def lifecycle(phase,example,target=None):
                exit_code=W.DWORD();assert owner.kernel.GetExitCodeProcess(reader_handle,C.byref(exit_code))
                record={'phase':phase,'example':example,'reader':native.identity(reader),'expected_reader':reader_identity,
                        'reader_exit_code':exit_code.value,'workbench':native.identity(workbench),
                        'workbench_exit_code':owner.poll(),'search':native.identity(search),'job_pids':native.job_pids(),
                        'job_memory':native.job_memory()}
                if target is not None:record['example_editor']=native.identity(target)
                report['example_lifecycle'].append(record);write_json(output/'gui.json',report)
                return record
            scratch=Path(environment['LOCALAPPDATA'])/'OpenC/Scratch'
            for example in examples['examples']:
                lifecycle('before-search',example['id'])
                topic_id='example.'+example['id']
                selected=next(row for row in index if row[0]==topic_id)
                native.set_text(search,topic_id);native.action(reader,105)
                native.wait(lambda:native.text(page)==resources[selected[2]].decode('utf-8').replace('\r\n','\n'),'example reference page')
                before=set(scratch.iterdir()) if scratch.exists() else set()
                from verify_sh30_tabs import select_tab
                tab_control=native.control(workbench,207);before_tabs=native.message(tab_control,4868)
                before_output=native.text(native.control(workbench,201))
                native.action(reader,107)
                native.wait(lambda:native.message(tab_control,4868)==before_tabs+1,'example opened as a tab')
                assert [row['hwnd'] for row in native.find(False)]==[workbench],'example created another editor process'
                target=workbench
                after=set(scratch.iterdir());created=after-before
                assert len(created)==1,created
                folder=next(iter(created));assert folder.is_dir() and folder.name.startswith('example-'),folder
                expected_files={}
                for line in resources['@openc/docs/examples/files.tsv'].decode('utf-8').splitlines():
                    identifier,relative,virtual=line.split('\t')
                    if identifier==example['id']:expected_files[relative]=resources[virtual]
                assert exported_files(folder)==expected_files,'Opening example changed the allowlisted project'
                expected_source=expected_files[example['source']].decode('utf-8').replace('\r\n','\n')
                native.wait(lambda:native.text(native.control(target,200))==expected_source,'canonical example source in new tab')
                assert native.text(native.control(target,201))==before_output,'Opening example changed shared program output'
                select_tab(native,workbench,0,sentinel)
                assert native.text(workbench)==before_title,'Opening example overwrote original dirty tab'
                select_tab(native,workbench,before_tabs,expected_source)
                report['checks'].append({'name':'open-example-buffer-preserved','example':example['id'],
                    'directory':str(folder),'files':sorted(expected_files),'no_auto_execution_output':True,'same_process_tab':True})
                if example['id']=='window':verify_window_example(native,target,report)
                if example['id']=='input':verify_input_example(native,target,report)
                closing=lifecycle('before-tab-close',example['id'],target)
                assert closing['example_editor']['pid']==owner.pid,closing
                assert closing['reader_exit_code']==259 and closing['reader']['is_window'],('Reader exited while opening example',closing)
                native.post(native.control(workbench,208),245)
                native.wait(lambda:native.message(tab_control,4868)==before_tabs and native.text(editor)==sentinel,'example tab closed normally')
                assert native.text(workbench)==before_title
                lifecycle('after-tab-close',example['id'],target)
            native.post(reader,16)
            native.wait(lambda:not native.find(True),'reader closed after examples')
            assert native.text(editor)==sentinel
            report['checks'].append({'name':'original-dirty-buffer-survives-reader-close'})
            cli_example=examples['examples'][0]
            with OwnedProcess([executable,'docs','--open-example',cli_example['id']],cwd,environment,output/'open-example-cli') as opening:
                assert opening.wait(5)==0
                entry=Path((opening.evidence/'stdout.bin').read_text(encoding='utf-8').strip())
                assert entry.is_file() and entry.parent.parent==scratch and entry.parent.name.startswith('example-'),entry
                expected=resources['@openc/docs/examples/'+cli_example['id']+'/'+cli_example['source']].decode('utf-8').replace('\r\n','\n')
                native.wait(lambda:native.message(tab_control,4868)==2 and native.text(editor)==expected,'CLI open-example exact source in existing editor tab')
                assert [row['hwnd'] for row in native.find(False)]==[workbench]
                select_tab(native,workbench,0,sentinel);assert native.text(workbench)==before_title
                select_tab(native,workbench,1,expected)
                report['checks'].append({'name':'CLI-open-example-preserves-dirty-editor','entry':str(entry),'same_process_tab':True,'no_auto_execution_output':True})
                native.post(native.control(workbench,208),245)
                native.wait(lambda:native.message(tab_control,4868)==1 and native.text(editor)==sentinel,'CLI example tab closed normally')
            report['dirty_test_editor_cleanup']='owned Job termination; no save/discard modal'
        from verify_sh30_tabs import verify_tabs
        report['tabs']=verify_tabs(executable,cwd,environment,output/'tabs')
        report['status']='PASS'
    except BaseException as error:
        report['error']=repr(error);report['traceback']=traceback.format_exc();raise
    finally:
        for kernel,handle in watched:kernel.CloseHandle(handle)
        write_json(output/'gui.json',report)
    return report


def tui_worker(executable,output,topic,tail,example,alias,alias_anchor):
    """Runs inside the parent verifier's kill-on-close Job, including its GUI children."""
    from verify_sh28_workbench_tui import saved_source_frame
    output=Path(output);output.mkdir(parents=True,exist_ok=True)
    source=output/'preserved-世界.p';source.write_text('// SH29 preserved buffer 世界🙂\n',encoding='utf-8')
    k=C.WinDLL('kernel32',use_last_error=True)
    signatures={
        'CreatePipe':([C.POINTER(W.HANDLE),C.POINTER(W.HANDLE),C.c_void_p,W.DWORD],W.BOOL),
        'CreatePseudoConsole':([W.DWORD,W.HANDLE,W.HANDLE,W.DWORD,C.POINTER(W.HANDLE)],C.c_long),
        'ClosePseudoConsole':([W.HANDLE],None),
        'InitializeProcThreadAttributeList':([C.c_void_p,W.DWORD,W.DWORD,C.POINTER(C.c_size_t)],W.BOOL),
        'UpdateProcThreadAttribute':([C.c_void_p,W.DWORD,C.c_size_t,C.c_void_p,C.c_size_t,C.c_void_p,C.c_void_p],W.BOOL),
        'DeleteProcThreadAttributeList':([C.c_void_p],None),
        'CreateProcessW':([W.LPCWSTR,W.LPWSTR,C.c_void_p,C.c_void_p,W.BOOL,W.DWORD,C.c_void_p,W.LPCWSTR,C.c_void_p,C.c_void_p],W.BOOL),
        'ReadFile':([W.HANDLE,C.c_void_p,W.DWORD,C.POINTER(W.DWORD),C.c_void_p],W.BOOL),
        'WriteFile':([W.HANDLE,C.c_void_p,W.DWORD,C.POINTER(W.DWORD),C.c_void_p],W.BOOL),
        'CloseHandle':([W.HANDLE],W.BOOL),'WaitForSingleObject':([W.HANDLE,W.DWORD],W.DWORD),
        'TerminateProcess':([W.HANDLE,W.UINT],W.BOOL),'GetExitCodeProcess':([W.HANDLE,C.POINTER(W.DWORD)],W.BOOL),
        'GetStdHandle':([W.DWORD],W.HANDLE),'SetStdHandle':([W.DWORD,W.HANDLE],W.BOOL),
    }
    for name,(args,result) in signatures.items():
        function=getattr(k,name);function.argtypes=args;function.restype=result
    handles=[];pty=W.HANDLE();proc=None;attrs=None;read_thread=None;data=bytearray();failures=[]
    report={'status':'FAIL','checks':[],'source':str(source)}
    try:
        ir=W.HANDLE();iw=W.HANDLE();orr=W.HANDLE();ow=W.HANDLE()
        assert k.CreatePipe(C.byref(ir),C.byref(iw),None,65536);handles.extend([ir,iw])
        assert k.CreatePipe(C.byref(orr),C.byref(ow),None,65536);handles.extend([orr,ow])
        assert k.CreatePseudoConsole(100|(32<<16),ir,ow,0,C.byref(pty))==0
        size=C.c_size_t();k.InitializeProcThreadAttributeList(None,1,0,C.byref(size))
        attrs=C.create_string_buffer(size.value);assert k.InitializeProcThreadAttributeList(attrs,1,0,C.byref(size))
        assert k.UpdateProcThreadAttribute(attrs,0,0x20016,pty,8,None,None)
        si=C.create_string_buffer(112);pi=C.create_string_buffer(24)
        struct.pack_into('<I',si,0,112)
        struct.pack_into('<Q',si,104,C.addressof(attrs))
        command=C.create_unicode_buffer(subprocess.list2cmdline([str(executable),'tui',str(source)]))
        # This worker's CRT streams are captured files. Do not let their Win32
        # standard-handle entries override the child's new ConPTY console.
        standards=[(number,k.GetStdHandle(number)) for number in (-10,-11,-12)]
        try:
            for number,_ in standards:assert k.SetStdHandle(number,None)
            assert k.CreateProcessW(None,command,None,None,False,0x80000,None,str(output),si,pi)
        finally:
            for number,handle in standards:assert k.SetStdHandle(number,handle)
        report['parent_redirected_handles_not_inherited']=True
        proc,thread=struct.unpack_from('<QQ',pi);k.CloseHandle(thread)
        k.DeleteProcThreadAttributeList(attrs);attrs=None
        for handle in (ir,ow):k.CloseHandle(handle);handles.remove(handle)
        def reader():
            buffer=C.create_string_buffer(8192);count=W.DWORD()
            while k.ReadFile(orr,buffer,len(buffer),C.byref(count),None) and count.value:
                data.extend(buffer.raw[:count.value])
                if len(data)>16*1024*1024:failures.append('ConPTY output exceeds 16 MiB');return
        read_thread=threading.Thread(target=reader,daemon=True);read_thread.start()
        def send(value):
            raw=value.encode('utf-8') if isinstance(value,str) else value;count=W.DWORD()
            assert k.WriteFile(iw,raw,len(raw),C.byref(count),None) and count.value==len(raw)
        def wait(predicate,what):
            deadline=time.monotonic()+5
            while time.monotonic()<deadline:
                assert not failures,failures
                if predicate():return
                assert k.WaitForSingleObject(proc,0)!=0,('TUI exited',what)
                time.sleep(.005)
            raise AssertionError('Timed out: '+what)
        def clean(begin=0):return re.sub(rb'\x1b\[[0-?]*[ -/]*[@-~]',b'',bytes(data[begin:])).replace(b'\r',b'')
        wait(lambda:b'File: ' in data,'initial editor frame')
        expected=source.read_text(encoding='utf-8')
        witness=b'SH29-TERMINAL-WITNESS'
        begin=len(data);send(b'\x12');wait(lambda:b'REPL>' in clean(begin),'terminal witness REPL prompt')
        accepted=len(data);send('io.println("'+witness.decode()+'")\r')
        wait(lambda:b'completed' in clean(accepted) and witness in clean(accepted),'actual program terminal witness')
        for name,command in [('F1',None),('docs',':docs '+topic),('alias',':docs '+alias),('search',':search SH29-NO-MATCH-6a6cfecb'),('example',':example '+example)]:
            prefix='SH29-'+name+' '
            expected=prefix+expected
            send(b'\x1b[H');send(prefix)
            wait(lambda:expected.encode('utf-8') in clean(),name+' edited buffer')
            start=len(data)
            if command is None:send(b'\x1bOP')
            else:
                send(b'\x10');wait(lambda:b'Command>' in clean(start),'fresh command prompt')
                send(command+'\r')
            if name!='example':
                wait(lambda:b'OpenC reference' in clean(start),name+' full-screen reference')
                send('SH29_MUST_NOT_EDIT')
                if name=='docs':
                    def line_status(begin):
                        matches=re.findall(rb'Reference line (\d+) / (\d+)',clean(begin))
                        return tuple(map(int,matches[-1])) if matches else None
                    begin=len(data);send(b'\x1b[H')
                    wait(lambda:line_status(begin) is not None,'reader Home position')
                    home=line_status(begin)
                    down=len(data);send(b'\x1b[6~')
                    wait(lambda:line_status(down) is not None and line_status(down)[0]>home[0],'reader Page Down')
                    moved=line_status(down)
                    assert 0<moved[0]-home[0]<=28,('Page Down skipped a content line',home,moved)
                    report['checks'].append({'name':'TUI-long-page-paging','home':home,'page_down':moved,'visible_rows':28})
                    begin=len(data);send(b'\x1b[F')
                    wait(lambda:tail.encode('utf-8') in clean(begin) and line_status(begin) is not None and
                        line_status(begin)[0]+28>=line_status(begin)[1],'long-page End reaches canonical tail')
                    report['checks'].append({'name':'TUI-long-page-End','position':line_status(begin),'canonical_tail':tail})
                    send(b'\x1b[H')
                if name=='alias':wait(lambda:alias_anchor.encode('utf-8') in clean(start),'TUI alias displays exact anchor section')
                end_reader=len(data);send(b'\x1b')
                wait(lambda:b'File: ' in clean(end_reader),'Esc restores editor')
                wait(lambda:witness in clean(end_reader),'reference preserves existing program terminal output')
            else:
                scratch=Path(__import__('os').environ['LOCALAPPDATA'])/'OpenC/Scratch'
                wait(lambda:scratch.exists() and any(path.is_dir() for path in scratch.iterdir()),'TUI example exported')
            saved=len(data);send(b'\x13');wait(lambda:b'Save: ' in clean(saved),'save prompt after reference')
            accepted=len(data);send(b'\r')
            wait(lambda:saved_source_frame(bytes(data[accepted:])),'fresh save completion after reference')
            assert source.read_bytes()==expected.encode('utf-8'),(name,source.read_bytes())
            report['checks'].append({'name':name,'document_exact':True,'program_output_preserved':name!='example','transcript_start':start,'transcript_end':len(data)})
        send(b'\x11');assert k.WaitForSingleObject(proc,5000)==0
        code=W.DWORD();assert k.GetExitCodeProcess(proc,C.byref(code)) and code.value==0
        report['status']='PASS'
    except BaseException as error:
        report['error']=repr(error);raise
    finally:
        if proc is not None:
            if k.WaitForSingleObject(proc,0)!=0:k.TerminateProcess(proc,1);k.WaitForSingleObject(proc,5000)
        if attrs is not None:k.DeleteProcThreadAttributeList(attrs)
        if pty.value:k.ClosePseudoConsole(pty)
        for handle in handles:k.CloseHandle(handle)
        if proc is not None:k.CloseHandle(proc)
        if read_thread is not None:read_thread.join(timeout=2)
        (output/'transcript.bin').write_bytes(bytes(data));write_json(output/'tui.json',report)


def verify_tui(executable,cwd,environment,output,index,resources,examples):
    output=Path(output);topic=max((row for row in index if row[3]=='topic'),key=lambda row:len(resources[row[2]]))
    tail=next(line.strip() for line in reversed(resources[topic[2]].decode('utf-8').splitlines()) if line.strip())[:32]
    alias=max((row for row in index if row[3]=='alias' and row.offset>0),key=lambda row:row.offset)
    alias_anchor=resources[alias[2]][alias.offset:alias.offset+alias.length].decode('utf-8').splitlines()[0]
    with OwnedProcess([sys.executable,str(Path(__file__).resolve()),'--tui-worker',executable,str(output),topic[0],tail,examples['examples'][0]['id'],alias[0],alias_anchor],
                      cwd,environment,output/'proxy') as owner:
        assert owner.wait(60)==0,'Owned TUI worker failed; see retained stdout/stderr/transcript'
        report=json.loads((output/'tui.json').read_text(encoding='utf-8'));assert report['status']=='PASS'
        native=Windows(owner)
        opened=native.wait(lambda:next(iter(native.find(False)),None),'TUI example opened separate GUI editor')
        assert native.text(native.control(opened['hwnd'],200)).strip(),'TUI example editor empty'
    return report


def main():
    import argparse
    from contextlib import nullcontext
    from verify_sh29_reference import ROOT,Session,canonical_resources,reference_index,sha
    from sh28_offline import offline_copied_executable
    from verify_sh28_workbench_metrics import configure_utf8_output
    configure_utf8_output();parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--offline',action='store_true')
    parser.add_argument('--root',type=Path,default=ROOT)
    parser.add_argument('--manifest',type=Path,default=ROOT/'docs/reference/sh29_manifest.json')
    parser.add_argument('--examples-manifest',type=Path,default=ROOT/'docs/sh29_examples/manifest.json')
    args=parser.parse_args();session=None
    try:
        session=Session(args.executable,args.output,'gui.json');session.report['schema']='openc.sh29.gui.v1'
        publication,resources=canonical_resources(args.root,args.manifest)
        import hashlib
        session.report.update(reference_manifest_sha256=sha(args.manifest),examples_manifest_sha256=sha(args.examples_manifest),source_inputs=publication['inputs'],
            source_input_fingerprint=hashlib.sha256(json.dumps(publication['inputs'],sort_keys=True,separators=(',',':')).encode()).hexdigest(),
            verifier_sha256=sha(__file__))
        isolation={'status':'NOT_REQUESTED','network_isolation_asserted':False,'cleanup_verified':False}
        with (offline_copied_executable(session.exe,session.output/'offline') if args.offline else nullcontext(isolation)) as isolation:
            session.report['offline']=isolation
            examples=json.loads(args.examples_manifest.read_text(encoding='utf-8'))
            session.report['native']=verify_reader(session.exe,session.cwd,session.env,session.output/'native',
                reference_index(resources),resources,examples)
        assert sha(session.exe)==session.identity
        assert sha(args.manifest)==session.report['reference_manifest_sha256']
        assert sha(args.examples_manifest)==session.report['examples_manifest_sha256']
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


if __name__=='__main__':
    if len(sys.argv)==9 and sys.argv[1]=='--tui-worker':
        from verify_sh28_workbench_metrics import configure_utf8_output
        configure_utf8_output();tui_worker(*sys.argv[2:])
    else:raise SystemExit(main())
