"""Own GUI processes and rendering on a desktop never switched onto the screen."""
import ctypes
from ctypes import wintypes
from pathlib import Path
import struct
import subprocess
import uuid
import os
import msvcrt
from verify_sh29_reference import OwnedProcess
from windows_process_measure import _job_api,_create_job
from verify_sh28_workbench_gui import install_scene_lookup

class DesktopProcess(OwnedProcess):
    def __init__(self,command,cwd,environment,evidence,desktop,debug=False,before_resume=None,real_console=False):
        super().__init__(command,cwd,environment,evidence)
        self.desktop_name=desktop
        self.debug=debug
        self.before_resume=before_resume
        self.real_console=real_console

    def __enter__(self):
        self.kernel=_job_api();self.job=_create_job(self.kernel,512*1024*1024);self.native_build=False
        self.kernel.CreateProcessW.argtypes=[wintypes.LPCWSTR,wintypes.LPWSTR,ctypes.c_void_p,ctypes.c_void_p,wintypes.BOOL,wintypes.DWORD,ctypes.c_void_p,wintypes.LPCWSTR,ctypes.c_void_p,ctypes.c_void_p]
        self.kernel.CreateProcessW.restype=wintypes.BOOL
        startup=ctypes.create_string_buffer(112);information=ctypes.create_string_buffer(24)
        desktop=ctypes.create_unicode_buffer(self.desktop_name)
        command=ctypes.create_unicode_buffer(subprocess.list2cmdline(self.command))
        environment=ctypes.create_unicode_buffer('\0'.join(key+'='+value for key,value in sorted(self.environment.items()))+'\0\0')
        self.streams=[open(os.devnull,'rb'),(self.evidence/'stdout.bin').open('wb'),(self.evidence/'stderr.bin').open('wb')]
        handles=[msvcrt.get_osfhandle(stream.fileno()) for stream in self.streams]
        for handle in handles:os.set_handle_inheritable(handle,True)
        self.kernel.InitializeProcThreadAttributeList.argtypes=[ctypes.c_void_p,wintypes.DWORD,wintypes.DWORD,ctypes.POINTER(ctypes.c_size_t)]
        self.kernel.UpdateProcThreadAttribute.argtypes=[ctypes.c_void_p,wintypes.DWORD,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_void_p]
        self.kernel.DeleteProcThreadAttributeList.argtypes=[ctypes.c_void_p]
        attribute_size=ctypes.c_size_t();self.kernel.InitializeProcThreadAttributeList(None,1,0,ctypes.byref(attribute_size))
        attributes=ctypes.create_string_buffer(attribute_size.value);assert self.kernel.InitializeProcThreadAttributeList(attributes,1,0,ctypes.byref(attribute_size))
        inherited=(wintypes.HANDLE*len(handles))(*handles);assert self.kernel.UpdateProcThreadAttribute(attributes,0,0x20002,inherited,ctypes.sizeof(inherited),None,None)
        struct.pack_into('<I',startup,0,112);struct.pack_into('<Q',startup,16,ctypes.addressof(desktop));struct.pack_into('<I',startup,60,257);struct.pack_into('<H',startup,64,4)
        struct.pack_into('<QQQ',startup,80,*handles);struct.pack_into('<Q',startup,104,ctypes.addressof(attributes))
        if self.real_console:
            struct.pack_into('<I',startup,60,1);struct.pack_into('<H',startup,64,1);struct.pack_into('<QQQ',startup,80,0,0,0)
        thread=0
        try:
            flags=4|(0x10 if self.real_console else 0x08000000)|0x400|0x80000|(2 if self.debug else 0)
            if not self.kernel.CreateProcessW(None,command,None,None,True,flags,environment,str(self.cwd),startup,information):raise ctypes.WinError(ctypes.get_last_error())
            self.handle,thread,self.pid,_=struct.unpack_from('<QQII',information)
            if not self.kernel.AssignProcessToJobObject(self.job,self.handle):raise ctypes.WinError(ctypes.get_last_error())
            if self.before_resume is not None:
                self.before_resume(self)
                self.record['observer_installed_before_execution']=True
            if self.kernel.ResumeThread(thread)!=1:raise RuntimeError('Primary GUI thread failed to resume')
            self.record.update(pid=self.pid,job_assigned_before_execution=True,private_desktop=self.desktop_name)
            return self
        except BaseException:
            if self.handle:self.kernel.TerminateProcess(self.handle,1)
            self.close();raise
        finally:
            if thread:self.kernel.CloseHandle(thread)
            for stream,handle in zip(self.streams,handles):
                if not stream.closed:os.set_handle_inheritable(handle,False)
            self.kernel.DeleteProcThreadAttributeList(attributes)

    def wait(self,timeout=30):
        result=self.kernel.WaitForSingleObject(self.handle,int(timeout*1000))
        if result==258:raise TimeoutError('Private desktop GUI did not exit')
        if result!=0:raise ctypes.WinError(ctypes.get_last_error())
        return self.poll()

class GuiDesktop:
    def __enter__(self):
        self.user=ctypes.WinDLL('user32',use_last_error=True);self.kernel=ctypes.WinDLL('kernel32',use_last_error=True)
        install_scene_lookup(self.user)
        self.user.CreateDesktopW.argtypes=[wintypes.LPCWSTR,wintypes.LPCWSTR,ctypes.c_void_p,wintypes.DWORD,wintypes.DWORD,ctypes.c_void_p];self.user.CreateDesktopW.restype=wintypes.HANDLE
        self.user.GetThreadDesktop.argtypes=[wintypes.DWORD];self.user.GetThreadDesktop.restype=wintypes.HANDLE
        self.user.SetThreadDesktop.argtypes=[wintypes.HANDLE];self.user.SetThreadDesktop.restype=wintypes.BOOL
        self.user.CloseDesktop.argtypes=[wintypes.HANDLE];self.user.CloseDesktop.restype=wintypes.BOOL
        self.user.SetThreadDpiAwarenessContext.argtypes=[ctypes.c_void_p];self.user.SetThreadDpiAwarenessContext.restype=ctypes.c_void_p
        self.original_dpi=self.user.SetThreadDpiAwarenessContext(ctypes.c_void_p(-4))
        self.kernel.GetCurrentThreadId.restype=wintypes.DWORD
        self.original=self.user.GetThreadDesktop(self.kernel.GetCurrentThreadId());self.name='OpenC.Design.Test.'+uuid.uuid4().hex
        self.handle=self.user.CreateDesktopW(self.name,None,None,0,0x00cf,None)
        if not self.handle:raise ctypes.WinError(ctypes.get_last_error())
        if not self.user.SetThreadDesktop(self.handle):self.user.CloseDesktop(self.handle);raise ctypes.WinError(ctypes.get_last_error())
        return self

    def process(self,command,cwd,environment,evidence,before_resume=None,real_console=False):return DesktopProcess(command,cwd,environment,evidence,self.name,before_resume=before_resume,real_console=real_console)

    def windows(self,owner):
        from verify_sh29_gui import Windows
        native=Windows(owner)
        native.user.EnumDesktopWindows.argtypes=[wintypes.HANDLE,native.callback,wintypes.LPARAM];native.user.EnumDesktopWindows.restype=wintypes.BOOL
        def enumerate_owned(callback,parameter):
            ctypes.set_last_error(0)
            result=native.user.EnumDesktopWindows(self.handle,callback,parameter)
            if not result and ctypes.get_last_error():raise ctypes.WinError(ctypes.get_last_error())
            return True
        native.user.EnumWindows=enumerate_owned
        return native

    def capture(self,native,window,path):
        from PIL import Image
        assert native.owns(window)
        graphics=ctypes.WinDLL('gdi32',use_last_error=True)
        for name,arguments,result in (
            ('CreateCompatibleDC',[wintypes.HDC],wintypes.HDC),('CreateCompatibleBitmap',[wintypes.HDC,ctypes.c_int,ctypes.c_int],wintypes.HBITMAP),
            ('SelectObject',[wintypes.HDC,wintypes.HANDLE],wintypes.HANDLE),('DeleteObject',[wintypes.HANDLE],wintypes.BOOL),('DeleteDC',[wintypes.HDC],wintypes.BOOL),
            ('BitBlt',[wintypes.HDC,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.HDC,ctypes.c_int,ctypes.c_int,wintypes.DWORD],wintypes.BOOL),
            ('GetDIBits',[wintypes.HDC,wintypes.HBITMAP,wintypes.UINT,wintypes.UINT,ctypes.c_void_p,ctypes.c_void_p,wintypes.UINT],ctypes.c_int)):
            function=getattr(graphics,name);function.argtypes=arguments;function.restype=result
        self.user.GetDC.argtypes=[wintypes.HWND];self.user.GetDC.restype=wintypes.HDC
        self.user.GetDCEx.argtypes=[wintypes.HWND,wintypes.HRGN,wintypes.DWORD];self.user.GetDCEx.restype=wintypes.HDC
        self.user.RedrawWindow.argtypes=[wintypes.HWND,ctypes.c_void_p,wintypes.HRGN,wintypes.UINT];self.user.RedrawWindow.restype=wintypes.BOOL
        self.user.GetWindowRect.argtypes=[wintypes.HWND,ctypes.POINTER(wintypes.RECT)];self.user.GetWindowRect.restype=wintypes.BOOL
        self.user.ReleaseDC.argtypes=[wintypes.HWND,wintypes.HDC];self.user.PrintWindow.argtypes=[wintypes.HWND,wintypes.HDC,wintypes.UINT];self.user.PrintWindow.restype=wintypes.BOOL
        bounds=wintypes.RECT();assert self.user.GetWindowRect(window,ctypes.byref(bounds));width,height=bounds.right-bounds.left,bounds.bottom-bounds.top
        native.message(window,0);assert self.user.RedrawWindow(window,None,None,384);native.message(window,0)
        screen=self.user.GetDCEx(window,None,3);memory=graphics.CreateCompatibleDC(screen);bitmap=graphics.CreateCompatibleBitmap(screen,width,height);previous=graphics.SelectObject(memory,bitmap)
        try:
            assert graphics.BitBlt(memory,0,0,width,height,screen,0,0,0x00cc0020),'Private native backing-frame copy failed'
            pixels=ctypes.create_string_buffer(width*height*4);info=ctypes.create_string_buffer(40);struct.pack_into('<IiiHH',info,0,40,width,-height,1,32)
            assert graphics.GetDIBits(memory,bitmap,0,height,pixels,info,0)==height
            image=Image.frombytes('RGB',(width,height),pixels.raw,'raw','BGRX');Path(path).parent.mkdir(parents=True,exist_ok=True);image.save(path)
        finally:graphics.SelectObject(memory,previous);graphics.DeleteObject(bitmap);graphics.DeleteDC(memory);self.user.ReleaseDC(window,screen)

    def __exit__(self,kind,error,trace):
        assert self.user.SetThreadDesktop(self.original),ctypes.get_last_error()
        assert self.user.CloseDesktop(self.handle),ctypes.get_last_error()
        if self.original_dpi:self.user.SetThreadDpiAwarenessContext(self.original_dpi)


def main():
    import argparse
    import json
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--timeout',type=int,default=300)
    parser.add_argument('command',nargs=argparse.REMAINDER)
    arguments=parser.parse_args()
    command=arguments.command
    if command[:1]==['--']:command=command[1:]
    if not command:parser.error('A verifier command is required')
    output=arguments.output.resolve();output.mkdir(parents=True)
    environment={**os.environ,'OPENC_PRIVATE_TEST_DESKTOP':'1'}
    with GuiDesktop() as desktop,desktop.process(command,Path.cwd(),environment,output/'owner') as owner:
        code=owner.wait(arguments.timeout)
    print(json.dumps({'exit_code':code,'private_desktop':True,'evidence':str(output)}))
    return code


if __name__=='__main__':raise SystemExit(main())
