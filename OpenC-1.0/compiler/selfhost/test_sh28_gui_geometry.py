"""Mock Win32 monitor/track limits, including the actual 1024x768 CI clamp."""
import unittest
from unittest.mock import patch
import os
from pathlib import Path
import subprocess
import sys
import ctypes as C
from ctypes import wintypes as W
import time
import struct

from verify_sh28_workbench_gui import (geometry_rectangles, native_geometry_plan,
    configure_mouse_api, owned_mouse_click, GuiThreadInfo, native_range_color, observe_marker_color)


class Win32Geometry:
    def __init__(self, work=(0,0,1024,728), maximum=(1044,788), minimum=(112,39), dpi=96):
        self.work,self.maximum,self.minimum,self.dpi=work,maximum,minimum,dpi

    def MonitorFromWindow(self,window,flags):
        return 1

    def GetMonitorInfoW(self,monitor,pointer):
        info=pointer._obj
        info.work.left,info.work.top,info.work.right,info.work.bottom=self.work
        return True

    def GetDpiForWindow(self,window):
        return self.dpi

    def GetSystemMetricsForDpi(self,index,dpi):
        return {59:self.maximum[0],60:self.maximum[1],34:self.minimum[0],35:self.minimum[1]}[index]

    def apply_window_bounds(self,request):
        left,top,right,bottom=request
        return (left,top,left+min(right-left,self.maximum[0]),top+min(bottom-top,self.maximum[1]))


class GeometryTests(unittest.TestCase):
    def check_plan(self,user):
        plan=native_geometry_plan(user,42)
        first,second=plan["resize_bounds"],plan["dpi_bounds"]
        self.assertNotEqual(first,second)
        self.assertNotEqual(first[2]-first[0],second[2]-second[0])
        self.assertNotEqual(first[3]-first[1],second[3]-second[1])
        for request in (first,second):
            self.assertEqual(user.apply_window_bounds(request),request)
            self.assertGreaterEqual(request[0],user.work[0])
            self.assertGreaterEqual(request[1],user.work[1])
            self.assertLessEqual(request[2],user.work[2])
            self.assertLessEqual(request[3],user.work[3])
            self.assertGreaterEqual(request[2]-request[0],user.minimum[0])
            self.assertGreaterEqual(request[3]-request[1],user.minimum[1])
        return plan

    def test_ci_1024x768_reproduces_old_clamp_and_keeps_both_new_requests_exact(self):
        user=Win32Geometry()
        self.assertEqual(user.apply_window_bounds((90,90,1290,890)),(90,90,1134,878))
        plan=self.check_plan(user)
        self.assertEqual(plan["resize_bounds"],(16,16,1008,712))
        self.assertEqual(plan["dpi_bounds"],(24,24,952,672))

    def test_larger_monitor_retains_large_resize_coverage(self):
        plan=self.check_plan(Win32Geometry(work=(0,0,1920,1040),maximum=(1940,1100)))
        first=plan["resize_bounds"]
        self.assertEqual((first[2]-first[0],first[3]-first[1]),(1320,880))

    def test_negative_monitor_origin_and_dpi_are_preserved(self):
        plan=self.check_plan(Win32Geometry(work=(-1280,0,0,984),maximum=(1300,1060),dpi=144))
        self.assertEqual(plan["monitor_dpi"],144)
        self.assertLess(plan["dpi_bounds"][0],0)

    def test_native_max_track_limits_are_respected(self):
        self.check_plan(Win32Geometry(work=(0,0,1920,1040),maximum=(1000,700),minimum=(600,500)))

    def test_unrepresentable_environment_fails_instead_of_skipping_resize(self):
        with self.assertRaisesRegex(ValueError,"two distinct"):
            geometry_rectangles((0,0,100,100),(120,120),(112,39))

    def test_gui_unicode_argument_errors_are_strict_utf8_under_cp1252_startup(self):
        environment=os.environ.copy()
        environment["PYTHONUTF8"]="0";environment["PYTHONIOENCODING"]="cp1252"
        result=subprocess.run([sys.executable,str(Path(__file__).with_name("verify_sh28_workbench_gui.py")),
            "--executable","unopened-test.exe","--unknown-世界"],capture_output=True,env=environment,timeout=10)
        self.assertEqual(result.returncode,2)
        self.assertIn("--unknown-世界",result.stderr.decode("utf-8",errors="strict"))


class ColorEpochTests(unittest.TestCase):
    def wait(self,test,what,timeout=5):
        self.assertEqual(timeout,5)
        for _ in range(4):
            if test():return
        self.fail(what)
    def test_shifted_viewport_recomputes_marker_and_retains_both_epochs(self):
        old="x"*120+"WORKBENCH-RUN";new="x"*105+"WORKBENCH-RUN"
        texts=iter([old,new,new,new]);ranges=[];record={}
        def query(window,start,end):
            ranges.append([start,end]);return {"text":"W","COLORREF":0xCD}
        observe_marker_color(1,lambda:next(texts),self.wait,record,query)
        self.assertEqual(ranges,[[120,121],[105,106]])
        self.assertEqual(len(record["attempts"]),2)
        self.assertEqual(record["attempts"][0]["text_before"],old)
        self.assertEqual(record["attempts"][0]["text_after"],new)
        self.assertEqual(record["accepted_attempt"],2)
    def test_persistent_black_or_automatic_never_passes_bounded_wait(self):
        for result in ({"text":"W","COLORREF":0},{"text":"W","COLORREF":-9999997}):
            with self.subTest(result=result):
                record={}
                with self.assertRaises(AssertionError):
                    observe_marker_color(1,lambda:"WORKBENCH-RUN",self.wait,record,lambda *args:result)
                self.assertEqual(len(record["attempts"]),4)
                self.assertNotIn("accepted_attempt",record)
    def test_pending_format_then_explicit_red_retains_every_observation(self):
        values=iter([0,-9999997,0xCD]);record={}
        observe_marker_color(1,lambda:"WORKBENCH-RUN",self.wait,record,
            lambda *args:{"text":"W","COLORREF":next(values)})
        self.assertEqual([row["native_range"]["COLORREF"] for row in record["attempts"]],[0,-9999997,0xCD])
        self.assertEqual(record["accepted_attempt"],3)
    def test_stable_wrong_character_fails_immediately(self):
        record={}
        with self.assertRaises(AssertionError):
            observe_marker_color(1,lambda:"WORKBENCH-RUN",self.wait,record,
                lambda *args:{"text":"x","COLORREF":0xCD})
        self.assertEqual(len(record["attempts"]),1)
        self.assertNotIn("accepted_attempt",record)
    def test_utf16_range_accounts_for_astral_prefix(self):
        record={};ranges=[]
        def query(window,start,end):
            ranges.append([start,end]);return {"text":"W","COLORREF":0xCD}
        observe_marker_color(1,lambda:"🙂WORKBENCH-RUN",self.wait,record,query)
        self.assertEqual(ranges,[[2,3]])
    def test_red_returning_at_deadline_is_rejected(self):
        record={}
        with patch("verify_sh28_workbench_gui.time.monotonic",side_effect=[0,5]):
            with self.assertRaisesRegex(AssertionError,"five-second deadline"):
                observe_marker_color(1,lambda:"WORKBENCH-RUN",self.wait,record,
                    lambda *args:{"text":"W","COLORREF":0xCD})
        self.assertNotIn("accepted_attempt",record)


class MouseApi:
    def __init__(self):
        self.cursor=(900,700);self.foreground=1;self.capture=0
        self.enabled=True;self.allow_activation=True;self.hit=2
        self.lost_capture=False;self.user_moved=False;self.messages=[];self.clicks=0
    def GetWindowThreadProcessId(self,window,pointer):pointer._obj.value=42;return 7
    def GetAncestor(self,window,kind):return 1
    def GetCursorPos(self,pointer):pointer._obj.x,pointer._obj.y=self.cursor;return 1
    def SetCursorPos(self,x,y):self.cursor=(x,y);return 1
    def GetGUIThreadInfo(self,thread,pointer):
        info=pointer._obj;info.active=1;info.focus=2;info.capture=self.capture;return 1
    def GetForegroundWindow(self):return self.foreground
    def SetForegroundWindow(self,window):
        if self.allow_activation:self.foreground=window
        return self.allow_activation
    def PeekMessageW(self,*arguments):return 0
    def AttachThreadInput(self,*arguments):return 1
    def BringWindowToTop(self,window):return 1
    def SetActiveWindow(self,window):return 1
    def IsWindowEnabled(self,window):return self.enabled
    def IsWindowVisible(self,window):return 1
    def WindowFromPoint(self,point):return self.hit
    def GetClientRect(self,window,pointer):
        pointer._obj.left=pointer._obj.top=0;pointer._obj.right=100;pointer._obj.bottom=30;return 1
    def ClientToScreen(self,window,pointer):pointer._obj.x+=100;pointer._obj.y+=100;return 1
    def PostMessageW(self,window,message,wparam,lparam):
        self.messages.append(message)
        if message==513:self.capture=0 if self.lost_capture else 2
        if message==514:
            if self.capture==2:self.clicks+=1
            self.capture=0
            if self.user_moved:self.cursor=(300,400)
        return 1
    def SendMessageW(self,window,message,wparam,lparam):
        if message==31:self.capture=0
        return 0


class MouseTests(unittest.TestCase):
    def wait(self,test,what,timeout=5):
        self.assertEqual(timeout,5)
        self.assertTrue(test(),what)
    def test_one_pair_capture_release_and_cursor_restore(self):
        api=MouseApi();record={}
        owned_mouse_click(api,1,2,42,self.wait,record)
        self.assertEqual(api.messages,[513,514]);self.assertEqual(api.clicks,1)
        self.assertEqual(api.cursor,(900,700));self.assertTrue(record['cursor_restored'])
        self.assertEqual(api.capture,0)
    def test_denied_foreground_sends_no_click(self):
        api=MouseApi();api.foreground=9;api.allow_activation=False;record={}
        with self.assertRaisesRegex(AssertionError,'foreground'):
            owned_mouse_click(api,1,2,42,self.wait,record)
        self.assertEqual(api.messages,[]);self.assertEqual(api.clicks,0)
    def test_disabled_target_sends_no_click(self):
        api=MouseApi();api.enabled=False;record={}
        with self.assertRaisesRegex(AssertionError,'disabled/hidden'):
            owned_mouse_click(api,1,2,42,self.wait,record)
        self.assertEqual(api.messages,[])
    def test_missing_capture_releases_once_without_retry(self):
        api=MouseApi();api.lost_capture=True;record={}
        with self.assertRaisesRegex(AssertionError,'press capture'):
            owned_mouse_click(api,1,2,42,self.wait,record)
        self.assertEqual(api.messages,[513,514]);self.assertEqual(api.capture,0)
        self.assertEqual(api.clicks,0);self.assertTrue(record['cleanup_up_posted'])
    def test_pointer_hit_failure_sends_no_click(self):
        api=MouseApi();api.hit=3;record={}
        with self.assertRaisesRegex(AssertionError,'hit-test'):
            owned_mouse_click(api,1,2,42,self.wait,record)
        self.assertEqual(api.messages,[]);self.assertEqual(api.cursor,(900,700))
    def test_user_cursor_movement_is_preserved(self):
        api=MouseApi();api.user_moved=True;record={}
        owned_mouse_click(api,1,2,42,self.wait,record)
        self.assertEqual(api.cursor,(300,400));self.assertFalse(record['cursor_restored'])
        self.assertEqual(api.messages,[513,514]);self.assertEqual(api.capture,0)


class NativeMouseTests(unittest.TestCase):
    """Real stock BUTTON capture cancellation and single-pair positive control."""
    @classmethod
    def setUpClass(cls):
        cls.fixture=cls("test_real_capture_cancellation_prevents_old_pair_from_clicking")
        cls.fixture.create_fixture()

    @classmethod
    def tearDownClass(cls):
        cls.fixture.destroy_fixture()

    def setUp(self):
        self.__dict__.update(self.fixture.__dict__)
        self.state["clicks"]=0
        self.user.EnableWindow.argtypes=[W.HWND,W.BOOL]
        self.user.EnableWindow(self.button,True)
        self.pump()

    @property
    def clicks(self):return self.state["clicks"]

    def create_fixture(self):
        self.user=C.WinDLL("user32",use_last_error=True)
        configure_mouse_api(self.user)
        self.user.CreateWindowExW.argtypes=[W.DWORD,W.LPCWSTR,W.LPCWSTR,W.DWORD,
            C.c_int,C.c_int,C.c_int,C.c_int,W.HWND,W.HMENU,W.HINSTANCE,C.c_void_p]
        self.user.CreateWindowExW.restype=W.HWND
        self.user.SendMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM]
        self.user.SendMessageW.restype=W.LPARAM
        self.user.PostMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM]
        self.user.GetClientRect.argtypes=[W.HWND,C.POINTER(W.RECT)]
        self.user.PeekMessageW.argtypes=[C.POINTER(W.MSG),W.HWND,W.UINT,W.UINT,W.UINT]
        self.user.DispatchMessageW.argtypes=[C.POINTER(W.MSG)]
        self.user.DestroyWindow.argtypes=[W.HWND]
        self.user.DefWindowProcW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM]
        self.user.DefWindowProcW.restype=W.LPARAM
        self.state={"clicks":0}
        callback=C.WINFUNCTYPE(W.LPARAM,W.HWND,W.UINT,W.WPARAM,W.LPARAM)
        @callback
        def procedure(hwnd,message,wparam,lparam):
            if message==273 and wparam==100 and lparam==self.button:self.state["clicks"]+=1
            return self.user.DefWindowProcW(hwnd,message,wparam,lparam)
        self.procedure=procedure
        class WindowClass(C.Structure):
            _fields_=[("style",W.UINT),("procedure",callback),("class_extra",C.c_int),
                ("window_extra",C.c_int),("instance",W.HINSTANCE),("icon",W.HICON),
                ("cursor",W.HANDLE),("background",W.HBRUSH),("menu",W.LPCWSTR),("name",W.LPCWSTR)]
        self.class_name="OpenC.MouseRegression."+str(time.monotonic_ns())
        spec=WindowClass();spec.procedure=procedure;spec.name=self.class_name
        self.user.RegisterClassW.argtypes=[C.POINTER(WindowClass)]
        self.user.UnregisterClassW.argtypes=[W.LPCWSTR,W.HINSTANCE]
        self.assertTrue(self.user.RegisterClassW(C.byref(spec)))
        self.window=self.user.CreateWindowExW(0,self.class_name,"Owned GUI mouse regression",0x10cf0000,
            180,180,400,240,None,None,None,None)
        self.assertTrue(self.window)
        self.button=self.user.CreateWindowExW(0,"BUTTON","New",0x50010000,
            30,30,120,40,self.window,100,None,None)
        self.assertTrue(self.button)
        self.user.SetForegroundWindow(self.window)
        self.pump()

    def pump(self):
        message=W.MSG()
        while self.user.PeekMessageW(C.byref(message),None,0,0,1):
            self.user.TranslateMessage(C.byref(message));self.user.DispatchMessageW(C.byref(message))

    def wait(self,test,what,timeout=5):
        deadline=time.monotonic()+timeout
        while time.monotonic()<deadline:
            self.pump()
            if test():return
            time.sleep(.001)
        self.fail("Timed out: "+what)

    def destroy_fixture(self):
        self.user.SendMessageW(self.button,31,0,0)
        self.user.DestroyWindow(self.window)
        self.user.UnregisterClassW(self.class_name,None)
        self.pump()

    def test_real_capture_cancellation_prevents_old_pair_from_clicking(self):
        point=W.POINT(60,20);self.user.ClientToScreen(self.button,C.byref(point))
        original=W.POINT();self.user.GetCursorPos(C.byref(original))
        try:
            self.user.SetCursorPos(point.x,point.y);self.pump()
            packed=(20<<16)|60
            self.user.SendMessageW(self.button,513,1,packed)
            thread=self.user.GetWindowThreadProcessId(self.button,None)
            info=GuiThreadInfo();info.size=C.sizeof(info)
            self.assertTrue(self.user.GetGUIThreadInfo(thread,C.byref(info)))
            self.assertEqual(info.capture,self.button)
            self.user.SendMessageW(self.button,31,0,0) # deterministic capture loss
            self.user.SendMessageW(self.button,514,0,packed)
            self.pump();self.assertEqual(self.clicks,0)
            self.assertTrue(self.user.GetGUIThreadInfo(thread,C.byref(info)))
            self.assertFalse(info.capture)
        finally:
            current=W.POINT();self.user.GetCursorPos(C.byref(current))
            if (current.x,current.y)==(point.x,point.y):self.user.SetCursorPos(original.x,original.y)

    def test_native_color_range_survives_renderer_collapsing_live_selection(self):
        rich_edit=C.WinDLL("Msftedit")
        control=self.user.CreateWindowExW(0,"RICHEDIT50W","",0x50000004,
            30,90,280,60,self.window,201,None,None)
        self.assertTrue(control)
        content=C.create_unicode_buffer("Wtail")
        self.user.SendMessageW(control,12,0,C.addressof(content))
        color=C.create_string_buffer(116)
        struct.pack_into("<II",color,0,116,0x40000000)
        struct.pack_into("<I",color,20,0xCD)
        self.user.SendMessageW(control,177,0,1)
        self.user.SendMessageW(control,1092,1,C.addressof(color))
        self.user.SendMessageW(control,177,5,5) # actual renderer's final collapsed selection
        old_query=C.create_string_buffer(116);struct.pack_into("<I",old_query,0,116)
        self.user.SendMessageW(control,1082,1,C.addressof(old_query))
        self.assertEqual(struct.unpack_from("<I",old_query,20)[0],0) # reproduces B's wrong observer
        observed=native_range_color(control,0,1)
        self.assertEqual(observed["text"],"W")
        self.assertEqual(observed["COLORREF"],0xCD)
        self.assertEqual(self.user.SendMessageW(control,176,0,0),(5<<16)|5)
        self.user.SendMessageW(control,177,0,1)
        struct.pack_into("<I",color,20,0)
        self.user.SendMessageW(control,1092,1,C.addressof(color))
        self.user.SendMessageW(control,177,5,5)
        self.assertEqual(native_range_color(control,0,1)["COLORREF"],0) # no fabricated red
        self.user.SendMessageW(control,177,0,1)
        struct.pack_into("<I",color,8,0x40000000) # CFE_AUTOCOLOR, with a stale red field
        struct.pack_into("<I",color,20,0xCD)
        self.user.SendMessageW(control,1092,1,C.addressof(color))
        self.user.SendMessageW(control,177,5,5)
        self.assertNotEqual(native_range_color(control,0,1)["COLORREF"],0xCD)


if __name__=="__main__":
    unittest.main()
