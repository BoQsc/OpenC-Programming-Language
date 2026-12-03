"""Mock Win32 monitor/track limits, including the actual 1024x768 CI clamp."""
import unittest
import os
from pathlib import Path
import subprocess
import sys

from verify_sh28_workbench_gui import geometry_rectangles, native_geometry_plan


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


if __name__=="__main__":
    unittest.main()
