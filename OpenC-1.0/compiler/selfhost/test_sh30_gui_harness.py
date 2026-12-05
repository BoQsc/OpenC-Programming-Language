"""Queued-command, owned-button and quiet-startup regressions; no user input."""
import ctypes as C
import hashlib
import json
from ctypes import wintypes as W
import os
from pathlib import Path
import tempfile
import time
import unittest
from unittest.mock import Mock, patch

from verify_sh28_workbench_gui import (gui_startup, post_owned_button,
    read_gui_export, submit_gui_command, fresh_gui_result, install_scene_lookup)
from verify_sh28_workbench_metrics import OwnedMetrics, owned_lineage
from benchmark_sh27_production import copy_compiler_project


class SceneLookupTests(unittest.TestCase):
    def test_direct_and_nested_controls_use_their_real_handles(self):
        class Lookup:
            def __init__(self):self.calls=[]
            def __call__(self,window,identifier):
                self.calls.append((window,identifier))
                return {(100,107):1070,(100,299):2990,(2990,200):2000}.get((window,identifier))
        user=type('User',(),{})();original=Lookup();user.GetDlgItem=original
        install_scene_lookup(user)
        self.assertEqual(user.GetDlgItem(100,107),1070)
        self.assertEqual(original.calls,[(100,107)])
        self.assertEqual(user.GetDlgItem(100,200),2000)
        self.assertEqual(user.GetDlgItem(100,299),2990)
        self.assertIsNone(user.GetDlgItem(100,114))
        wrapped=user.GetDlgItem;install_scene_lookup(user)
        self.assertIs(user.GetDlgItem,wrapped)
        self.assertEqual(user.GetDlgItem(500,200),None)


class SnapshotManifestTests(unittest.TestCase):
    def test_explicit_compiler_snapshot_carries_manifest_and_identity(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source=root/'input';source.mkdir()
            (source/'main.p').write_text('i32 main() {return 0;}')
            payload=b'<assembly manifestVersion="1.0"/>'
            (source/'app.manifest').write_bytes(payload)
            descriptor=source/'openc.project.json'
            descriptor.write_text(json.dumps({'modules':{'probe':['main.p']},'windows_manifest':'app.manifest'}))
            project,provenance=copy_compiler_project(descriptor,root/'copy')
            self.assertEqual(project['windows_manifest'],'windows.manifest')
            self.assertEqual((root/'copy/windows.manifest').read_bytes(),payload)
            self.assertEqual(provenance['windows_manifest']['sha256'],hashlib.sha256(payload).hexdigest())
            self.assertEqual(provenance['windows_manifest']['input'],str((source/'app.manifest').resolve()))


class OwnershipTests(unittest.TestCase):
    def test_idle_console_bootstrap_does_not_require_busy_loop_cpu(self):
        metrics=OwnedMetrics.__new__(OwnedMetrics)
        metrics.pid=10
        executable=Path('idle-openc.exe').resolve()
        metrics._inventory=lambda:({10,20},{20:executable.name.lower()},{10:100,20:110})
        def image_name(handle,flags,image,size):
            image.value=str(executable)
            return True
        def process_times(handle,creation,exit_time,kernel,user):
            creation._obj.dwLowDateTime=110
            user._obj.dwLowDateTime=0
            return True
        def exit_code(handle,code):
            code._obj.value=259
            return True
        metrics.kernel=Mock(OpenProcess=lambda *arguments:123,
                            QueryFullProcessImageNameW=image_name,GetProcessTimes=process_times,
                            GetExitCodeProcess=exit_code,WaitForSingleObject=lambda *arguments:258)
        self.assertIsNone(metrics.running_program(executable,set()))
        metrics.kernel.CloseHandle.assert_called_once_with(123)
        candidate=metrics.running_program(executable,set(),require_user_cpu=False)
        self.assertEqual(candidate['pid'],20)
        self.assertTrue(candidate['verified_running'])
        self.assertEqual(candidate['user_cpu_before_cancel_100ns'],0)
        metrics.kernel.CloseHandle.assert_called_once_with(123)

    def test_includes_live_descendants_and_console_hosts(self):
        parents={10:1,20:10,30:20,40:10}
        creation={10:100,20:110,30:120,40:115}
        self.assertEqual(owned_lineage(10,100,parents,creation.get),creation)

    def test_reused_child_pid_does_not_adopt_older_orphan_or_its_children(self):
        parents={10:1,20:10,30:20,40:30,50:20}
        creation={10:100,20:200,30:150,40:250,50:210}
        self.assertEqual(owned_lineage(10,100,parents,creation.get),{10:100,20:200,50:210})

    def test_reused_root_pid_is_not_the_owned_process(self):
        self.assertEqual(owned_lineage(10,100,{20:10},{10:200,20:210}.get),{})

    def test_disappearing_process_does_not_adopt_its_descendants(self):
        self.assertEqual(owned_lineage(10,100,{20:10,30:20},{10:100,30:120}.get),{10:100})


class CommandQueue:
    """An Enter consumes the field later; its result arrives in a separate tick."""
    def __init__(self):
        self.field="";self.queue=[];self.consumed=[];self.result="old completed"
        self.writes=[];self.posts=0;self.blocked=False

    def write(self,value):
        self.writes.append(value);self.field=value

    def enter(self):
        self.posts+=1
        def consume():
            value=self.field;self.consumed.append(value);self.field=""
            self.queue.append(lambda:setattr(self,"result",value+" completed"))
        self.queue.append(consume)
        return True

    def wait(self,predicate,what):
        for _ in range(6):
            if predicate():return
            if self.queue and not self.blocked:self.queue.pop(0)()
        raise AssertionError("Timed out: "+what)

    def submit(self,value,record=None,completion=None):
        submit_gui_command(value,self.write,self.enter,lambda:self.field,self.wait,completion,record)


class CommandTests(unittest.TestCase):
    def test_discovery_reads_captions_without_messaging_auxiliary_threads(self):
        from verify_sh29_gui import Windows
        native=Windows.__new__(Windows)
        native.owner=Mock(record={})
        native.dwm=Mock(DwmGetWindowAttribute=lambda window,key,value,size:0)
        native.callback=lambda function:function
        native.job_pids=lambda:[123]
        native.identity=lambda hwnd:{'hwnd':hwnd,'pid':123,'thread':42,'is_window':True}
        native.owns=lambda hwnd:True
        native.message=Mock(side_effect=AssertionError('auxiliary thread need not pump messages'))
        native.text=Mock(side_effect=AssertionError('discovery must not query control contents'))
        class User:
            def IsWindowVisible(self,hwnd):return True
            def EnumWindows(self,visit,_):
                visit(17,0);visit(18,0);return True
            def GetClassNameW(self,hwnd,data,size):
                data.value='IME' if hwnd==17 else 'OpenC.SH28.Workbench.v1';return len(data.value)
            def GetWindowTextW(self,hwnd,data,size):
                data.value='Default IME' if hwnd==17 else 'OpenC Editor - hello.p';return len(data.value)
        native.user=User()
        self.assertEqual(native.find(False)[0]['hwnd'],18)
        native.message.assert_not_called();native.text.assert_not_called()
        self.assertEqual(native.owner.record['last_discovery']['caption_method'],'GetWindowTextW')

    def test_discovery_waits_for_hidden_and_cloaked_startup(self):
        from verify_sh29_gui import Windows
        native=Windows.__new__(Windows)
        native.windows=lambda:[{'hwnd':17,'class':'OpenC.SH28.Workbench.v1','title':'OpenC Editor - initialized'},
                               {'hwnd':18,'class':'OpenC.SH28.Workbench.v1','title':'OpenC reference'}]
        visible=set()
        cloaked=set()
        def attribute(window,key,value,size):
            self.assertEqual(key,14)
            value._obj.value=1 if window in cloaked else 0
            return 0
        native.dwm=Mock(DwmGetWindowAttribute=attribute)
        native.user=Mock(IsWindowVisible=lambda window:window in visible)
        self.assertEqual(native.find(False),[])
        self.assertEqual(native.find(True),[])
        visible.add(17)
        cloaked.add(17)
        self.assertEqual(native.find(False),[])
        cloaked.remove(17)
        self.assertEqual([row['hwnd'] for row in native.find(False)],[17])
        visible.add(18)
        self.assertEqual([row['hwnd'] for row in native.find(True)],[18])

    def test_old_sleep_and_status_can_overwrite_a_queued_command(self):
        queue=CommandQueue()
        queue.write(":browse A");queue.enter()
        # A previous completion remains true, regardless of an arbitrary sleep.
        self.assertIn("completed",queue.result)
        queue.write(":open B");queue.enter()
        queue.wait(lambda:len(queue.consumed)==2,"both old Enter messages")
        self.assertEqual(queue.consumed,[":open B",""])

    def test_new_submit_consumes_each_request_before_reusing_field(self):
        queue=CommandQueue();first={};second={}
        queue.submit(":browse A",first)
        queue.submit(":open B",second)
        self.assertEqual(queue.consumed,[":browse A",":open B"])
        self.assertTrue(first["consumed"] and second["consumed"])
        self.assertEqual(queue.posts,2)

    def test_existing_pending_command_is_consumed_before_write(self):
        queue=CommandQueue();queue.write("previous");queue.enter()
        queue.submit("new")
        self.assertEqual(queue.consumed,["previous","new"])

    def test_old_completed_status_cannot_acknowledge_unconsumed_enter(self):
        queue=CommandQueue();queue.blocked=True;record={}
        with self.assertRaisesRegex(AssertionError,"command consumed"):
            queue.submit("new",record,lambda:"completed" in queue.result)
        self.assertFalse(record["consumed"])
        self.assertFalse(record["completed"])
        self.assertEqual(queue.posts,1) # no repeated action on timeout

    def test_new_result_must_arrive_after_consumption(self):
        queue=CommandQueue();record={}
        queue.submit("unique result",record,lambda:queue.result=="unique result completed")
        self.assertEqual(queue.result,"unique result completed")
        self.assertTrue(record["consumed"] and record["completed"])

    def test_missing_result_fails_without_reposting(self):
        queue=CommandQueue();record={}
        with self.assertRaisesRegex(AssertionError,"command result"):
            queue.submit("new",record,lambda:False)
        self.assertTrue(record["consumed"])
        self.assertFalse(record["completed"])
        self.assertEqual(queue.posts,1)

    def test_rejected_post_fails_immediately(self):
        queue=CommandQueue()
        with self.assertRaisesRegex(AssertionError,"Post command Enter"):
            submit_gui_command("new",queue.write,lambda:False,lambda:queue.field,queue.wait)
        self.assertEqual(queue.consumed,[])


class ResultTests(unittest.TestCase):
    def test_existing_result_cannot_acknowledge_new_request(self):
        with self.assertRaisesRegex(AssertionError,"already visible"):
            fresh_gui_result("42",lambda:"42\n",lambda:"Cell completed")

    def test_new_result_and_completed_status_are_both_required(self):
        output="40\n";status="Cell completed; session retained"
        done=fresh_gui_result("42",lambda:output,lambda:status)
        self.assertFalse(done())
        output="40\n42\n";status="Evaluating (F8 cancels and resets session)"
        self.assertFalse(done())
        status="Cell completed; session retained"
        self.assertTrue(done())

    def test_result_witness_is_a_whole_line(self):
        output="142\n"
        done=fresh_gui_result("42",lambda:output,lambda:"Cell completed")
        self.assertFalse(done())
        output=" 42 \n"
        self.assertTrue(done())


class ButtonTests(unittest.TestCase):
    def user(self,pid=123,ancestor=10,enabled=True):
        user=Mock()
        user.GetDlgItem.return_value=11
        user.GetWindowThreadProcessId.side_effect=lambda hwnd,out:setattr(out._obj,"value",pid)
        user.GetAncestor.return_value=ancestor
        user.IsWindowEnabled.return_value=enabled
        user.PostMessageW.return_value=True
        return user

    def test_one_button_click_not_a_posted_parent_command(self):
        user=self.user();record={}
        post_owned_button(user,10,110,123,record)
        user.PostMessageW.assert_called_once_with(11,245,0,0)
        self.assertEqual(record["attempts"],1)
        self.assertEqual(record["control"],110)

    def test_wrong_owner_ancestor_or_disabled_button_never_posts(self):
        for args in ({"pid":999},{"ancestor":999},{"enabled":False}):
            with self.subTest(args=args):
                user=self.user(**args)
                with self.assertRaises(AssertionError):post_owned_button(user,10,110,123,{})
                user.PostMessageW.assert_not_called()

    def test_failed_button_post_is_not_retried(self):
        user=self.user();user.PostMessageW.return_value=False
        with self.assertRaisesRegex(AssertionError,"Post BM_CLICK"):
            post_owned_button(user,10,110,123,{})
        self.assertEqual(user.PostMessageW.call_count,1)


@unittest.skipUnless(os.name=="nt","Windows startup flags")
class StartupTests(unittest.TestCase):
    def test_local_default_is_minimized_without_activation(self):
        with patch.dict(os.environ,{},clear=True):
            startup=gui_startup()
        self.assertEqual(startup.wShowWindow,7)
        self.assertTrue(startup.dwFlags&1)

    def test_hosted_default_is_shown_without_activation(self):
        with patch.dict(os.environ,{"GITHUB_ACTIONS":"true"}):
            self.assertEqual(gui_startup().wShowWindow,4)

    def test_explicit_quiet_overrides_hosted_visibility(self):
        with patch.dict(os.environ,{"GITHUB_ACTIONS":"true"}):
            self.assertEqual(gui_startup(True).wShowWindow,7)

    def test_false_actions_value_still_uses_local_policy(self):
        with patch.dict(os.environ,{"GITHUB_ACTIONS":"false"}):
            self.assertEqual(gui_startup().wShowWindow,7)


class ExportTests(unittest.TestCase):
    def wait(self,predicate,what):
        for _ in range(4):
            if predicate():return
        raise AssertionError("Timed out: "+what)

    def test_file_creation_does_not_mean_exclusive_writer_has_closed(self):
        path=Mock();path.read_text.side_effect=[FileNotFoundError(),PermissionError(),"i32 x=40;\n"]
        record={}
        self.assertEqual(read_gui_export(path,self.wait,record),"i32 x=40;\n")
        self.assertEqual(record["observations"],["FileNotFoundError","PermissionError","readable"])

    def test_permanent_lock_fails_bounded_observation(self):
        path=Mock();path.read_text.side_effect=PermissionError();record={}
        with self.assertRaisesRegex(AssertionError,"closed, readable session export"):
            read_gui_export(path,self.wait,record)
        self.assertEqual(record["observations"],["PermissionError"]*4)

    def test_readable_wrong_content_is_not_retried_or_replaced(self):
        path=Mock();path.read_text.return_value="wrong content";record={}
        self.assertEqual(read_gui_export(path,self.wait,record),"wrong content")
        self.assertEqual(path.read_text.call_count,1)

    def test_invalid_utf8_is_not_a_pending_writer(self):
        path=Mock();path.read_text.side_effect=UnicodeDecodeError("utf-8",b"\xff",0,1,"invalid")
        with self.assertRaises(UnicodeDecodeError):read_gui_export(path,self.wait,{})
        self.assertEqual(path.read_text.call_count,1)


@unittest.skipUnless(os.name=="nt","Windows exclusive file writer")
class NativeExportTests(unittest.TestCase):
    def test_existing_export_is_unreadable_until_owned_writer_closes(self):
        kernel=C.WinDLL("kernel32",use_last_error=True)
        kernel.CreateFileW.argtypes=[W.LPCWSTR,W.DWORD,W.DWORD,C.c_void_p,W.DWORD,W.DWORD,W.HANDLE]
        kernel.CreateFileW.restype=W.HANDLE
        kernel.WriteFile.argtypes=[W.HANDLE,C.c_void_p,W.DWORD,C.POINTER(W.DWORD),C.c_void_p]
        kernel.CloseHandle.argtypes=[W.HANDLE]
        with tempfile.TemporaryDirectory(prefix="sh30-export-") as directory:
            path=Path(directory)/"session.p"
            handle=kernel.CreateFileW(str(path),0x40000000,0,None,2,128,None)
            self.assertNotIn(handle,(None,C.c_void_p(-1).value))
            try:
                payload=b"i32 x=40;\n";written=W.DWORD()
                self.assertTrue(kernel.WriteFile(handle,payload,len(payload),C.byref(written),None))
                self.assertEqual(written.value,len(payload))
                self.assertTrue(path.exists())
                with self.assertRaises(PermissionError):path.read_text(encoding="utf-8")
                def wait(predicate,what):
                    nonlocal handle
                    self.assertFalse(predicate())
                    self.assertTrue(kernel.CloseHandle(handle));handle=None
                    self.assertTrue(predicate(),what)
                record={}
                self.assertEqual(read_gui_export(path,wait,record),payload.decode())
                self.assertEqual(record["observations"],["PermissionError","readable"])
            finally:
                if handle:kernel.CloseHandle(handle)


@unittest.skipUnless(os.name=="nt","Native minimized control fixture")
class MinimizedNativeTests(unittest.TestCase):
    """Exercise the native message route in a minimized verifier-owned window."""
    def setUp(self):
        self.user=C.WinDLL("user32",use_last_error=True)
        user=self.user
        user.CreateWindowExW.argtypes=[W.DWORD,W.LPCWSTR,W.LPCWSTR,W.DWORD,C.c_int,C.c_int,
            C.c_int,C.c_int,W.HWND,W.HMENU,W.HINSTANCE,C.c_void_p]
        user.CreateWindowExW.restype=W.HWND
        user.SendMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM];user.SendMessageW.restype=W.LPARAM
        user.PostMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM]
        user.GetDlgItem.argtypes=[W.HWND,C.c_int];user.GetDlgItem.restype=W.HWND
        user.GetWindowThreadProcessId.argtypes=[W.HWND,C.POINTER(W.DWORD)]
        user.GetAncestor.argtypes=[W.HWND,W.UINT];user.GetAncestor.restype=W.HWND
        user.IsWindowEnabled.argtypes=[W.HWND];user.IsIconic.argtypes=[W.HWND]
        user.ShowWindow.argtypes=[W.HWND,C.c_int];user.DestroyWindow.argtypes=[W.HWND]
        user.PeekMessageW.argtypes=[C.POINTER(W.MSG),W.HWND,W.UINT,W.UINT,W.UINT]
        user.TranslateMessage.argtypes=[C.POINTER(W.MSG)];user.DispatchMessageW.argtypes=[C.POINTER(W.MSG)]
        user.SetWindowLongPtrW.argtypes=[W.HWND,C.c_int,C.c_void_p];user.SetWindowLongPtrW.restype=C.c_void_p
        user.CallWindowProcW.argtypes=[C.c_void_p,W.HWND,W.UINT,W.WPARAM,W.LPARAM];user.CallWindowProcW.restype=W.LPARAM
        self.window=user.CreateWindowExW(0,"STATIC","SH30 minimized owned harness fixture",0x00cf0000,
            0,0,400,200,None,None,None,None)
        self.assertTrue(self.window)
        self.addCleanup(lambda:user.DestroyWindow(self.window))
        self.command=user.CreateWindowExW(0,"EDIT","",0x50000000,0,0,300,30,self.window,202,None,None)
        self.button=user.CreateWindowExW(0,"BUTTON","Save As fixture",0x50000000,0,40,120,30,self.window,110,None,None)
        self.assertTrue(self.command and self.button)
        self.commands=[];self.notifications=[]
        callback=C.WINFUNCTYPE(W.LPARAM,W.HWND,W.UINT,W.WPARAM,W.LPARAM)
        def parent(hwnd,message,first,second):
            if message==273:self.notifications.append((first,second))
            return user.CallWindowProcW(self.original_proc,hwnd,message,first,second)
        self.callback=callback(parent)
        self.original_proc=user.SetWindowLongPtrW(self.window,-4,C.cast(self.callback,C.c_void_p))
        self.assertTrue(self.original_proc)
        user.ShowWindow(self.window,7)
        self.wait(lambda:bool(user.IsIconic(self.window)),"minimized fixture")

    def wait(self,predicate,what):
        deadline=time.monotonic()+1
        while time.monotonic()<deadline:
            if predicate():return
            message=W.MSG()
            if self.user.PeekMessageW(C.byref(message),None,0,0,1):
                if message.hWnd==self.command and message.message==256 and message.wParam==13:
                    self.commands.append(self.read())
                    self.write("")
                else:
                    self.user.TranslateMessage(C.byref(message));self.user.DispatchMessageW(C.byref(message))
            time.sleep(.001)
        self.fail(what)

    def write(self,value):
        data=C.create_unicode_buffer(value)
        self.user.SendMessageW(self.command,12,0,C.addressof(data))

    def read(self):
        data=C.create_unicode_buffer(256)
        self.user.SendMessageW(self.command,13,len(data),C.addressof(data))
        return data.value

    def test_queued_requests_are_distinct_while_window_stays_minimized(self):
        for value in (":browse A",":open B"):
            submit_gui_command(value,self.write,
                lambda:self.user.PostMessageW(self.command,256,13,0),self.read,self.wait)
        self.assertEqual(self.commands,[":browse A",":open B"])
        self.assertTrue(self.user.IsIconic(self.window))

    def test_real_button_emits_one_owned_parent_notification_while_minimized(self):
        post_owned_button(self.user,self.window,110,os.getpid(),{})
        self.wait(lambda:bool(self.notifications),"native button notification")
        self.assertEqual(self.notifications,[(110,self.button)])
        self.assertTrue(self.user.IsIconic(self.window))


if __name__=="__main__":unittest.main()
