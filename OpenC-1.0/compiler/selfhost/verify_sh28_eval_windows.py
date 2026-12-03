"""Same-compiler public Windows modules, ownership and private desktop checks.

An optional --component-probe retains the earlier isolated leaf harness. Default
qualification executes the supplied compiler as VM and native builder, including
a real MessageBoxW selection on a private desktop that is never activated.
"""
from __future__ import annotations

import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time
import uuid

from windows_process_measure import run_measured

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "compiler/selfhost/source"


def public_windows_inventory(rows):
    from verify_sh28_eval_hosted import runtime_abi_inventory
    sources = {module: (ROOT/f"standard_library/windows.{module}/source/{module}.p").read_text(encoding="utf-8")
               for module in ("foundation", "window")}
    required = {module: sorted(set(re.findall(r'\bexport\s+(?:unsafe\s+)?\w+\s+(\w+)\s*\(', source)))
                for module, source in sources.items()}
    paired = [row for row in rows if row.get("native") is not None]
    calls = {tuple(call) for row in paired if row["passed"] for call in row.get("public_calls", [])}
    abi = runtime_abi_inventory(sources, paired, [SOURCE/"sh28_eval_windows.p"])
    gaps = [f"windows.{module}.{name}" for module, names in required.items() for name in names if (module, name) not in calls]
    gaps += [row["name"] for row in rows if not row["passed"]]
    gaps += ["unsupported-abi:"+name for name in abi["unsupported"]]
    gaps += ["unexercised-abi:"+name for name in abi["unexercised"]]
    return required, abi, gaps


def direct_windows_abi_cases():
    # Each abi_probe is a real external call. The public wrappers remain the
    # independent integration gate; these rows remove overload/branch inference
    # from the ten-alias execution inventory.
    return [
        ('ocw_utf16_encode', '''ptr byte data; usize units; status got=abi_probe("A🙂",out data,out units); if !got.ok {return;}
foundation.Utf16 wide=foundation.Utf16{own data=data,units=units}; scope foundation.utf16_destroy(wide);
foundation.OwnedText value; status decoded=foundation.decode_utf16(wide,out value); if !decoded.ok {return;}
scope foundation.text_destroy(value); io.print(units); io.print(" "); unsafe {io.println(foundation.view(value));}''', '3 A🙂\n', False),
        ('ocw_utf16_decode', '''foundation.Utf16 wide; status encoded=foundation.encode_utf16("A🙂",out wide); if !encoded.ok {return;}
scope foundation.utf16_destroy(wide); ptr byte data; usize length;
status got=abi_probe(wide.data,wide.units,out data,out length); if !got.ok {return;}
foundation.OwnedText value=foundation.OwnedText{own data=data,length=length}; scope foundation.text_destroy(value);
io.print(length); io.print(" "); unsafe {io.println(foundation.view(value));}''', '5 A🙂\n', False),
        ('ocw_buffer_free', '''foundation.Utf16 wide; status encoded=foundation.encode_utf16("release 🙂",out wide); if !encoded.ok {return;}
abi_probe(wide.data); io.println("released");''', 'released\n', False),
        ('ocw_text_view', '''memory.Bytes bytes; status encoded=text.encode_utf8("view 🙂",out bytes); if !encoded.ok {return;}
unsafe {io.println(abi_probe(bytes.data,bytes.length));} memory.bytes_destroy(bytes);''', 'view 🙂\n', False),
        ('ocw_last_error', '''foundation.OwnedText message; status got=foundation.format_error(4294967295,out message);
io.print(!got.ok); io.print(" "); io.print(abi_probe()!=0); io.println("");''', 'true true\n', False),
        ('ocw_format_error', '''ptr byte data; usize length; status got=abi_probe(2,out data,out length); if !got.ok {return;}
foundation.OwnedText value=foundation.OwnedText{own data=data,length=length}; scope foundation.text_destroy(value);
unsafe {io.println(foundation.view(value));}''', ctypes.FormatError(2).rstrip('\r\n')+'\n', False),
        ('ocw_window_desktop', '''usize handle; status got=abi_probe(out handle); if !got.ok {return;}
io.print(window.valid(window.Window{value=handle})); io.println("");''', 'true\n', False),
        ('ocw_window_valid', '''window.Window value; status got=window.desktop(out value); if !got.ok {return;}
io.print(abi_probe(value.value)); io.print(" "); io.print(abi_probe(0)); io.println("");''', 'true false\n', False),
        ('ocw_message_box', '''foundation.Utf16 message; foundation.Utf16 title;
status a=foundation.encode_utf16("direct ABI 🙂",out message); if !a.ok {return;} scope foundation.utf16_destroy(message);
status b=foundation.encode_utf16("SH28 isolated parity",out title); if !b.ok {return;} scope foundation.utf16_destroy(title);
i32 selection; status got=abi_probe(0,message.data,title.data,0,out selection); if !got.ok {return;}
io.print(got.ok); io.print(" "); io.print(selection); io.println("");''', 'true 1\n', True),
    ]


def isolated_message_box(argv, cwd):
    """Complete a real public MessageBox on a private, never activated desktop."""
    user32 = ctypes.WinDLL("user32", use_last_error=True)
    user32.CreateDesktopW.argtypes = [wintypes.LPCWSTR, wintypes.LPCWSTR, ctypes.c_void_p,
                                    wintypes.DWORD, wintypes.DWORD, ctypes.c_void_p]
    user32.CreateDesktopW.restype = wintypes.HANDLE
    user32.CloseDesktop.argtypes = [wintypes.HANDLE]
    callback_type = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    user32.EnumDesktopWindows.argtypes = [wintypes.HANDLE, callback_type, wintypes.LPARAM]
    user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    user32.GetClassNameW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
    user32.GetWindowTextW.argtypes = [wintypes.HWND,wintypes.LPWSTR,ctypes.c_int]
    user32.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
    name = "sh28-parity-" + uuid.uuid4().hex
    desktop = user32.CreateDesktopW(name, None, None, 0, 0x10000000, None)
    if not desktop:
        return {"exit": None, "stdout": "", "stderr": f"CreateDesktopW failed: {ctypes.get_last_error()}",
                "private_desktop": False, "dialog_completed": False}
    # subprocess.STARTUPINFO does not expose lpDesktop to CreateProcess.
    # Use the actual Win32 structure so the dialog can never reach the input
    # desktop; the desktop is never activated with SwitchDesktop.
    class Startup(ctypes.Structure):
        _fields_ = [("cb",wintypes.DWORD),("reserved",wintypes.LPWSTR),("desktop",wintypes.LPWSTR),
            ("title",wintypes.LPWSTR),("x",wintypes.DWORD),("y",wintypes.DWORD),
            ("width",wintypes.DWORD),("height",wintypes.DWORD),("chars_x",wintypes.DWORD),
            ("chars_y",wintypes.DWORD),("fill",wintypes.DWORD),("flags",wintypes.DWORD),
            ("show",wintypes.WORD),("reserved_bytes",wintypes.WORD),("reserved_ptr",ctypes.c_void_p),
            ("stdin",wintypes.HANDLE),("stdout",wintypes.HANDLE),("stderr",wintypes.HANDLE)]
    class ProcessInfo(ctypes.Structure):
        _fields_ = [("process",wintypes.HANDLE),("thread",wintypes.HANDLE),
                    ("pid",wintypes.DWORD),("tid",wintypes.DWORD)]
    kernel=ctypes.WinDLL("kernel32",use_last_error=True)
    kernel.CreateProcessW.argtypes=[wintypes.LPCWSTR,wintypes.LPWSTR,ctypes.c_void_p,ctypes.c_void_p,
        wintypes.BOOL,wintypes.DWORD,ctypes.c_void_p,wintypes.LPCWSTR,ctypes.POINTER(Startup),ctypes.POINTER(ProcessInfo)]
    kernel.WaitForSingleObject.argtypes=[wintypes.HANDLE,wintypes.DWORD]
    kernel.GetExitCodeProcess.argtypes=[wintypes.HANDLE,ctypes.POINTER(wintypes.DWORD)]
    kernel.TerminateProcess.argtypes=[wintypes.HANDLE,wintypes.UINT]
    kernel.CloseHandle.argtypes=[wintypes.HANDLE]
    import msvcrt
    process=ProcessInfo(); completed=False; seen=set()
    try:
        with open(os.devnull,"rb") as stdin, tempfile.TemporaryFile() as stdout, tempfile.TemporaryFile() as stderr:
            handles=[msvcrt.get_osfhandle(stream.fileno()) for stream in (stdin,stdout,stderr)]
            for handle in handles:os.set_handle_inheritable(handle,True)
            startup=Startup();startup.cb=ctypes.sizeof(Startup);startup.flags=0x100
            startup.desktop="WinSta0\\"+name
            startup.stdin,startup.stdout,startup.stderr=handles
            line=ctypes.create_unicode_buffer(subprocess.list2cmdline([str(x) for x in argv]))
            created=kernel.CreateProcessW(str(argv[0]),line,None,None,True,subprocess.CREATE_NO_WINDOW,
                None,str(cwd),ctypes.byref(startup),ctypes.byref(process))
            for handle in handles:os.set_handle_inheritable(handle,False)
            if not created:
                return {"exit":None,"stdout":"","stderr":f"CreateProcessW failed: {ctypes.get_last_error()}",
                        "private_desktop":True,"dialog_completed":False}
            @callback_type
            def finish(window, unused):
                nonlocal completed
                owner=wintypes.DWORD();user32.GetWindowThreadProcessId(window,ctypes.byref(owner))
                kind=ctypes.create_unicode_buffer(128);user32.GetClassNameW(window,kind,len(kind))
                if owner.value==process.pid and kind.value=="#32770":
                    title=ctypes.create_unicode_buffer(512);user32.GetWindowTextW(window,title,len(title));seen.add(title.value)
                    if title.value=="SH28 isolated parity":
                        completed=bool(user32.PostMessageW(window,0x10,0,0)) or completed
                return True
            deadline=time.monotonic()+20
            while kernel.WaitForSingleObject(process.process,0)==258 and time.monotonic()<deadline:
                user32.EnumDesktopWindows(desktop,finish,0);time.sleep(.02)
            if kernel.WaitForSingleObject(process.process,0)==258:
                kernel.TerminateProcess(process.process,124);kernel.WaitForSingleObject(process.process,5000)
            code=wintypes.DWORD();kernel.GetExitCodeProcess(process.process,ctypes.byref(code))
            stdout.seek(0);stderr.seek(0)
            return {"exit":code.value,"stdout":stdout.read().decode("utf-8","replace").replace("\r\n","\n"),
                    "stderr":stderr.read().decode("utf-8","replace"),"private_desktop":True,"dialog_completed":completed,"dialog_titles":sorted(seen)}
    finally:
        if process.process:
            if kernel.WaitForSingleObject(process.process,0)==258:
                kernel.TerminateProcess(process.process,124);kernel.WaitForSingleObject(process.process,5000)
            kernel.CloseHandle(process.process);kernel.CloseHandle(process.thread)
        user32.CloseDesktop(desktop)


def public_module_checks(compiler: Path, output: Path):
    """Paired native/VM calls to every friendly public Windows function."""
    output.mkdir(parents=True, exist_ok=True)
    imports = "import system.io; import system.text; import system.memory; import windows.foundation; import windows.window;\n"
    modules = {f"system.{m}":[f"@openc/standard_library/system.{m}/source/{m}.p"]
               for m in ("file","memory","path","process","text","io")}
    modules.update({"windows.foundation":["@openc/standard_library/windows.foundation/source/foundation.p"],
                    "windows.window":["@openc/standard_library/windows.window/source/window.p"]})
    rows = []
    roundtrip = '''foundation.Utf16 wide; status encoded=foundation.encode_utf16(VALUE,out wide); if !encoded.ok {return;}
scope foundation.utf16_destroy(wide); foundation.OwnedText value; status decoded=foundation.decode_utf16(wide,out value); if !decoded.ok {return;}
scope foundation.text_destroy(value); io.print(wide.units); io.print(" "); unsafe {io.println(foundation.view(value));}'''
    cases = [("public-utf16-empty",roundtrip.replace("VALUE",'""'),"0 \n",False),
             ("public-utf16-unicode",roundtrip.replace("VALUE",'"Україна 世界 🙂"'),"13 Україна 世界 🙂\n",False),
             ("public-format-error",'''foundation.OwnedText message; status got=foundation.format_error(2,out message); if !got.ok {return;}
scope foundation.text_destroy(message); unsafe {io.println(foundation.view(message));}''',ctypes.FormatError(2).rstrip("\r\n")+"\n",False),
             ("public-format-error-unknown",'''foundation.OwnedText message; status got=foundation.format_error(4294967295,out message); io.print(!got.ok); io.println("");''',"true\n",False),
             ("public-last-error",'''foundation.OwnedText message; status got=foundation.format_error(4294967295,out message);
u32 error=foundation.last_error(); io.print(!got.ok); io.print(" "); io.print(error!=0); io.println("");''',"true true\n",False),
             ("public-desktop-valid",'''window.Window value; status got=window.desktop(out value); if !got.ok {return;}
io.print(window.valid(value)); io.println("");''',"true\n",False),
             ("public-invalid-window-title",'''window.Window value=window.Window{value=0}; foundation.OwnedText title;
status got=window.title(value,out title); io.print(got.code); io.print(" "); io.print(window.valid(value)); io.println("");''',"1400 false\n",False),
             ("public-message-box-selection",'''window.Window owner=window.Window{value=0}; i32 selected;
status got=window.message_box(owner,"SH28 message 🙂","SH28 isolated parity",0,out selected); if !got.ok {return;}
io.print(got.ok); io.print(" "); io.print(selected); io.println("");''',"true 1\n",True),
             ("public-invalid-utf16",'''foundation.Utf16 wide; status encoded=foundation.encode_utf16("A",out wide); if !encoded.ok {return;}
scope foundation.utf16_destroy(wide); unsafe {*wide.data=cast(byte,0); *(wide.data+1)=cast(byte,216);}
foundation.OwnedText decoded; status got=foundation.decode_utf16(wide,out decoded); io.print(got.code); io.println("");''',"1113\n",False),
             ("public-utf16-embedded-nul",'''memory.Bytes bytes; status allocated=memory.allocate(3,out bytes); if !allocated.ok {return;}
scope memory.bytes_destroy(bytes); foundation.Utf16 wide;
unsafe {*bytes.data=cast(byte,65); *(bytes.data+1)=cast(byte,0); *(bytes.data+2)=cast(byte,66);
status encoded=foundation.encode_utf16(text.from_utf8(bytes.data,3),out wide); if !encoded.ok {return;}}
scope foundation.utf16_destroy(wide); foundation.OwnedText decoded; status got=foundation.decode_utf16(wide,out decoded); if !got.ok {return;}
scope foundation.text_destroy(decoded); unsafe {text value=foundation.view(decoded); u8 octet; status at=text.byte_at(value,1,out octet); if !at.ok {return;}
io.print(wide.units); io.print(" "); io.print(text.byte_length(value)); io.print(" "); io.print(octet); io.println("");}''',"3 3 0\n",False)]
    user32 = ctypes.WinDLL("user32", use_last_error=True)
    user32.CreateWindowExW.argtypes = [wintypes.DWORD,wintypes.LPCWSTR,wintypes.LPCWSTR,wintypes.DWORD,
        ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.HWND,wintypes.HMENU,wintypes.HINSTANCE,wintypes.LPVOID]
    user32.CreateWindowExW.restype = wintypes.HWND
    user32.DestroyWindow.argtypes = [wintypes.HWND]
    def check(name, body, expected, private=False, declarations=''):
        folder = output/name; folder.mkdir(exist_ok=True)
        # A local declaration is hoisted by the script parser, and must be a
        # top-level declaration in the paired native program too.
        declaration = 'external(c,"SetLastError") void set(u32 code);\n' if 'external(c,"SetLastError")' in body else ""
        if declaration: body=body.replace(declaration.strip(),"")
        source=imports+declaration+declarations+"void probe(){\n"+body+"\n}\n"
        script=folder/"entry.p"; script.write_text(source+"probe();\n",encoding="utf-8")
        native=folder/"native.p"; native.write_text(source+"unsafe i32 main(){probe();return 0;}\n",encoding="utf-8")
        manifest=folder/"native.project.json"; manifest.write_text(json.dumps({"modules":{"app":["native.p"],**modules}}),encoding="utf-8")
        (folder/"openc.project.json").write_text(json.dumps({"modules":{"app":["entry.p"]}}),encoding="utf-8")
        executable=folder/"native.exe"
        build=run_measured([str(compiler),"build",f"--project={manifest}",f"--output={executable}","--no-cache"],
            cwd=ROOT, sample_interval=.01,max_private_bytes=256*1024*1024,max_working_set_bytes=64*1024*1024,
            max_captured_output_bytes=4*1024*1024,timeout_seconds=180)
        (folder/"build.json").write_text(json.dumps(build,indent=2)+"\n",encoding="utf-8")
        def execute(argv):
            if private:return isolated_message_box(argv,folder)
            result=command(argv,cwd=folder,timeout=30)
            return {"exit":result.returncode,"stdout":result.stdout.decode("utf-8","replace").replace("\r\n","\n"),"stderr":result.stderr.decode("utf-8","replace")}
        vm=execute([compiler,"script",script])
        native_result=execute([executable]) if build["exit_code"]==0 and executable.exists() else None
        def passed(result):
            return result is not None and result["exit"]==0 and result["stdout"]==expected and result["stderr"]=="" and (not private or result["private_desktop"] and result["dialog_completed"])
        guarded=not any(build[k] for k in ("memory_limit_exceeded","timed_out","stdout_truncated","stderr_truncated"))
        row={"name":name,"passed":passed(vm) and passed(native_result) and guarded,"vm":vm,"native":native_result,
             "build_exit":build["exit_code"],"build_guard_passed":guarded,"expected_stdout":expected,
             "public_calls":sorted(set(re.findall(r"\b(foundation|window)\.(\w+)\s*\(",body)))}
        from verify_sh28_eval_hosted import direct_runtime_aliases
        row['direct_runtime_aliases']=direct_runtime_aliases(declarations,body)
        rows.append(row); print(name,"PASS" if row["passed"] else "FAIL",flush=True)
        (output/"cases.json").write_text(json.dumps(rows,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    for item in cases:check(*item)
    from verify_sh28_eval_hosted import direct_abi_declaration
    abi_sources={m:(ROOT/f'standard_library/windows.{m}/source/{m}.p').read_text(encoding='utf-8')
                 for m in ('foundation','window')}
    for alias,body,expected,private in direct_windows_abi_cases():
        check('abi-'+alias,body,expected,private,direct_abi_declaration(alias,abi_sources))
    for index,title in enumerate(("","Imported Україна 世界 🙂","X"*4096)):
        handle=user32.CreateWindowExW(0,"STATIC",title,0,0,0,1,1,None,None,None,None)
        assert handle
        try:
            check(f"public-hidden-window-title-{index}",f'''window.Window value=window.Window{{value={handle}}}; foundation.OwnedText title;
status got=window.title(value,out title); if !got.ok {{return;}} scope foundation.text_destroy(title); unsafe {{io.println(foundation.view(title));}}''',title+"\n")
            if index==1:
                check('abi-ocw_window_title',f'''ptr byte data; usize length; status got=abi_probe({handle},out data,out length); if !got.ok {{return;}}
foundation.OwnedText value=foundation.OwnedText{{own data=data,length=length}}; scope foundation.text_destroy(value);
unsafe {{io.println(foundation.view(value));}}''',title+'\n',declarations=direct_abi_declaration('ocw_window_title',abi_sources))
        finally:user32.DestroyWindow(handle)
    # Keep a resource alive across source generations, then exercise both
    # explicit destruction and reset cleanup. No library source is flattened.
    cell='''import windows.foundation;
foundation.Utf16 held; status encoded=foundation.encode_utf16("retained 🙂",out held);
if encoded.ok {foundation.OwnedText value; status decoded=foundation.decode_utf16(held,out value); if decoded.ok {unsafe {io.println(foundation.view(value));} foundation.text_destroy(value);}}
:reset
import windows.foundation;
foundation.Utf16 reset_value; status reset_encoded=foundation.encode_utf16("reset 🙂",out reset_value); if reset_encoded.ok {foundation.utf16_destroy(reset_value); io.println("reset");}
:quit
'''
    result=command([compiler,"repl"],cwd=output,timeout=60,input=cell.encode("utf-8"))
    stdout=result.stdout.decode("utf-8","replace").replace("\r\n","\n"); stderr=result.stderr.decode("utf-8","replace")
    rows.append({"name":"public-windows-cross-cell-resource","passed":result.returncode==0 and stdout=="retained 🙂\nreset\n" and stderr=="",
                 "exit":result.returncode,"stdout":stdout,"stderr":stderr,"native_oracle":False,
                 "scope":"VM retained resource metadata across source generations; a live Utf16 allocation at reset; release after reset"})
    (output/"cases.json").write_text(json.dumps(rows,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    return rows

ENTRY = r'''import system.memory;
import system.text;
import system.process;
import system.io;
unsafe usize sh28_gui_window_proc(usize a, usize b, usize c, usize d) { return 0; }
unsafe void windows_arg(ref Sh28Session s, usize index, usize word) {
    ptr byte p = sh28_value(s, index); sh28_zero(p, 0); write_record_field(p, 0, 0, word);
}
unsafe void windows_out(ref Sh28Session s, usize index, usize target) {
    windows_arg(s, index, resolution_pointer_encode(sh28_value(s, target)));
    write_record_field(sh28_value(s, index), 0, 3, resolution_pointer_encode(sh28_value(s, target)));
}
unsafe bool windows_call(ref Sh28Session s, text name, usize count) {
    sh28_zero(sh28_value(s, 40), 777);
    write_record_field(sh28_value(s, 40), 0, 4, 778);
    return sh28_eval_windows(s, name, sh28_value(s, 1), count, sh28_value(s, 40));
}
unsafe usize windows_code(ref Sh28Session s) { return sh28_word(sh28_value(s, 40)); }
unsafe bool windows_tracked(ref Sh28Session s, usize address) {
    usize index = 0;
    while index < s.allocation_count {
        if read_usize(s.allocations, index * size_of(usize)) == address { return true; }
        index = index + 1;
    }
    return false;
}
unsafe i32 windows_roundtrip(ref Sh28Session s, text input, usize units) {
    sh28_zero(sh28_value(s, 1), semantic_type_text());
    sh28_set_text(s, sh28_value(s, 1), input);
    windows_out(s, 2, 20); windows_out(s, 3, 21);
    if !windows_call(s, "ocw_utf16_encode", 3) || windows_code(s) != 0 { return 1; }
    if read_record_field(sh28_value(s, 40), 0, 2) != 777 ||
        read_record_field(sh28_value(s, 40), 0, 4) != 778 { return 2; }
    usize wide = sh28_word(sh28_value(s, 20));
    if sh28_word(sh28_value(s, 21)) != units || !windows_tracked(s, wide) { return 3; }
    if sh28_eval_windows_read16(resolution_pointer_decode(wide), units) != 0 { return 4; }
    windows_arg(s, 1, wide); windows_arg(s, 2, units);
    windows_out(s, 3, 22); windows_out(s, 4, 23);
    if !windows_call(s, "win_foundation_decode_runtime", 4) || windows_code(s) != 0 { return 5; }
    usize data = sh28_word(sh28_value(s, 22)); usize length = sh28_word(sh28_value(s, 23));
    if !windows_tracked(s, data) || *(resolution_pointer_decode(data) + length) != cast(byte, 0) { return 6; }
    windows_arg(s, 1, data); windows_arg(s, 2, length);
    if !windows_call(s, "ocw_text_view", 2) { return 7; }
    if sh28_word(sh28_value(s, 40)) != data || sh28_text(sh28_value(s, 40)) != input { return 8; }
    windows_arg(s, 1, data);
    if !windows_call(s, "ocw_buffer_free", 1) || windows_tracked(s, data) { return 9; }
    windows_arg(s, 1, wide);
    if !windows_call(s, "win_foundation_free_runtime", 1) || windows_tracked(s, wide) { return 10; }
    return 0;
}
unsafe i32 windows_direct_body(ref Sh28Session s) {
    if windows_roundtrip(s, "", 0) != 0 { return 12; }
    if windows_roundtrip(s, "ASCII", 5) != 0 { return 13; }
    if windows_roundtrip(s, "Україна 世界 🙂", 13) != 0 { return 14; }
    ptr byte input = memory.alloc(4); scope memory.free(input);
    *input = cast(byte, 65); *(input + 1) = cast(byte, 0); *(input + 2) = cast(byte, 66);
    if windows_roundtrip(s, text.from_utf8(input, 3), 3) != 0 { return 15; }
    usize repeat = 0;
    while repeat < 100 { if windows_roundtrip(s, "repeat 🙂", 9) != 0 { return 16; } repeat = repeat + 1; }
    // Failed conversion must preserve both out records and the Win32 error.
    *input = cast(byte, 0); *(input + 1) = cast(byte, 216);
    windows_arg(s, 1, resolution_pointer_encode(input)); windows_arg(s, 2, 1);
    windows_arg(s, 22, 333); windows_arg(s, 23, 444);
    windows_out(s, 3, 22); windows_out(s, 4, 23);
    if !windows_call(s, "ocw_utf16_decode", 4) || windows_code(s) != 1113 { return 17; }
    if sh28_word(sh28_value(s, 22)) != 333 || sh28_word(sh28_value(s, 23)) != 444 { return 18; }
    if !windows_call(s, "ocw_last_error", 0) || windows_code(s) != 1113 { return 19; }
    windows_arg(s, 1, 0); windows_arg(s, 2, 2147483648);
    if !windows_call(s, "ocw_utf16_decode", 4) || windows_code(s) != 87 { return 20; }
    windows_arg(s, 1, 0);
    if !windows_call(s, "ocw_buffer_free", 1) { return 21; }
    // Ownership is session-local: an invalid free cannot corrupt another VM.
    Sh28Session other = sh28_session_create();
    ptr byte foreign = sh28_allocate(other, 8); *foreign = cast(byte, 123);
    windows_arg(s, 1, resolution_pointer_encode(foreign));
    bool wrong_free = windows_call(s, "ocw_buffer_free", 1);
    bool intact = *foreign == cast(byte, 123);
    sh28_session_destroy(other);
    if wrong_free || !intact { return 22; }
    // Bad MessageBox arity must reject before any DLL call / visible dialog.
    if windows_call(s, "ocw_message_box", 0) { return 23; }
    if windows_call(s, "unknown_windows_alias", 0) { return 24; }
    if s.output.length != 0 || s.error_output.length != 0 { return 25; }
    io.println("SH28-VM-WINDOWS-DIRECT PASS"); return 0;
}
unsafe i32 windows_direct() {
    Sh28Session s = sh28_session_create();
    i32 result = 11;
    if s.valid { result = windows_direct_body(s); }
    else { io.error(sh28_session_diagnostic(s)); }
    sh28_session_destroy(s);
    return result;
}
unsafe i32 main() {
    if process.argument(0) == "eval" { return sh28_eval_command(); }
    if process.argument(0) == "repl" { return sh28_repl_command(); }
    if process.argument(0) == "direct" { return windows_direct(); }
    return 2;
}
'''

FOUNDATION = '''external(c,"ocw_utf16_encode") status enc(text value,out own ptr byte data,out usize units);
external(c,"ocw_utf16_decode") status dec(ptr const byte data,usize units,out own ptr byte bytes,out usize length);
external(c,"ocw_buffer_free") void release(ptr byte data);
external(c,"ocw_text_view") unsafe text view(ptr byte data,usize length);
'''


def command(argv, *, cwd=ROOT, timeout=180, input=None):
    return subprocess.run([str(x) for x in argv], cwd=cwd, capture_output=True, timeout=timeout, input=input)


def build(compiler: Path, output: Path, base: Path) -> Path:
    snapshot = output / "source"
    snapshot.mkdir(parents=True, exist_ok=True)
    project = json.loads(base.read_text(encoding="utf-8"))
    paths = []
    for path in project["modules"]["openc.selfhost.main"]:
        source = (base.parent / path).resolve()
        if source.name == "main_driver.p":
            driver = source.read_text(encoding="utf-8")
            assert driver.count("unsafe i32 main() {") == 1
            copied = snapshot / source.name
            copied.write_text(driver.replace("unsafe i32 main() {", "unsafe i32 windows_oracle_main() {"), encoding="utf-8")
            source = copied
        paths.append(str(source))
    for pattern in ("sh28_eval*.p", "sh28_session*.p", "sh28_script*.p"):
        for source in sorted(SOURCE.glob(pattern)):
            copied = snapshot / source.name
            copied.write_bytes(source.read_bytes())
            paths.append(str(copied))
    # Satisfy the current intrinsic dispatcher if the chosen base needs it.
    if not any(Path(p).name == "sh28_content_backend.p" for p in paths):
        paths.append(str(SOURCE / "sh28_content_backend.p"))
    entry = output / "entry.p"
    entry.write_text(ENTRY, encoding="utf-8")
    paths.append(str(entry))
    project["modules"] = {"openc.selfhost.main": paths}
    project["output_directory"] = str(output / "objects")
    manifest = output / "openc.project.json"
    manifest.write_text(json.dumps(project, indent=2), encoding="utf-8")
    exe = output / "eval-windows.exe"
    print("Building isolated Windows VM harness", flush=True)
    result = command([compiler, "build", f"--project={manifest}", f"--output={exe}", "--no-cache"], timeout=900)
    (output / "build.stdout").write_bytes(result.stdout)
    (output / "build.stderr").write_bytes(result.stderr)
    assert result.returncode == 0, (result.stdout + result.stderr).decode("utf-8", "replace")[-8000:]
    return exe


def checks(exe: Path, cwd: Path, output: Path):
    rows = []
    def check(name, argv, expected, input=None):
        result = command([exe, *argv], cwd=cwd, timeout=30, input=input)
        observed = result.stdout.decode("utf-8", "replace").replace("\r\n", "\n")
        row = dict(name=name, exit=result.returncode, stdout=observed,
                   stderr=result.stderr.decode("utf-8", "replace"),
                   passed=result.returncode == 0 and observed == expected)
        rows.append(row)
        print(f"{name}: {'PASS' if row['passed'] else 'FAIL'}", flush=True)
    check("packed-values-owned-buffers", ["direct"], "SH28-VM-WINDOWS-DIRECT PASS\n")
    check("last-error-through-scalar-ffi", ["eval", '''external(c,"SetLastError") void set(u32 code);
external(c,"ocw_last_error") u32 get(); set(1234); get()'''], "1234\n")
    check("status-message-empty", ["eval", '''external(c,"ocw_window_desktop") status desktop(out usize value);
usize value; status got=desktop(out value); got.ok && got.message == ""'''], "true\n")
    check("desktop-and-valid", ["eval", '''external(c,"ocw_window_desktop") status desktop(out usize value);
external(c,"ocw_window_valid") bool valid(usize value);
usize value; status got=desktop(out value); if got.ok { io.println(valid(value)); } got.ok'''], "true\ntrue\n")
    check("invalid-window-title-status", ["eval", '''external(c,"ocw_window_title") status title(usize window,out own ptr byte data,out usize length);
ptr byte data; usize length; status got=title(0,out data,out length); got.code'''], "1400\n")
    check("unicode-resource-roundtrip", ["eval", FOUNDATION + '''ptr byte wide; usize units;
status encoded=enc("Україна 世界 🙂",out wide,out units);
if encoded.ok { ptr byte bytes; usize length; status decoded=dec(wide,units,out bytes,out length);
if decoded.ok { io.println(view(bytes,length)); release(bytes); } release(wide); } encoded.ok'''], "Україна 世界 🙂\ntrue\n")
    check("empty-resource-roundtrip", ["eval", FOUNDATION + '''ptr byte wide; usize units;
status encoded=enc("",out wide,out units);
if encoded.ok { ptr byte bytes; usize length; status decoded=dec(wide,units,out bytes,out length);
if decoded.ok { io.println(length); release(bytes); } release(wide); } encoded.ok'''], "0\ntrue\n")
    check("format-system-error", ["eval", FOUNDATION + '''external(c,"ocw_format_error") status format(u32 code,out own ptr byte data,out usize length);
ptr byte data; usize length; status got=format(2,out data,out length);
if got.ok { io.println(view(data,length)); release(data); } got.ok'''], ctypes.FormatError(2).rstrip("\r\n") + "\ntrue\n")
    check("unknown-system-error", ["eval", '''external(c,"ocw_format_error") status format(u32 code,out own ptr byte data,out usize length);
ptr byte data; usize length; status got=format(4294967295,out data,out length); !got.ok'''], "true\n")
    # Execute the shipped resource wrapper bodies inside one test cell. The VM
    # import resolver is a separate integration path; do not claim to test it.
    def public_body(module, filename):
        source = (ROOT / f"standard_library/windows.{module}/source/{filename}.p").read_text(encoding="utf-8")
        return "\n".join(line for line in source.splitlines() if not line.startswith("import ")).replace("export ", "")
    foundation = public_body("foundation", "foundation")
    window = public_body("window", "window").replace("foundation.", "")
    check("public-foundation-resource-wrappers", ["eval", foundation + '''
Utf16 wide; status encoded=encode_utf16("resource 🙂",out wide);
if encoded.ok { OwnedText result; status decoded=decode_utf16(wide,out result);
if decoded.ok { io.println(view(result)); text_destroy(result); } utf16_destroy(wide); } encoded.ok'''], "resource 🙂\ntrue\n")
    check("public-window-resource-wrappers", ["eval", foundation + window + '''
Window value; status got=desktop(out value); if got.ok { io.println(valid(value)); } got.ok'''], "true\ntrue\n")
    persistent = FOUNDATION + '''ptr byte wide; usize units; status encoded=enc("persistent 🙂",out wide,out units); ptr byte held=null; usize held_len=0; text borrowed="";
if encoded.ok { ptr byte bytes; usize length; status decoded=dec(wide,units,out bytes,out length); if decoded.ok { held=bytes; held_len=length; borrowed=view(bytes,length); } release(wide); }
io.println(borrowed);
release(held);
:reset
"reset"
:quit
'''
    check("cross-cell-borrowed-text-and-release", ["repl"], "persistent 🙂\nreset\n", input=persistent.encode("utf-8"))
    user32 = ctypes.WinDLL("user32", use_last_error=True)
    user32.CreateWindowExW.argtypes = [wintypes.DWORD, wintypes.LPCWSTR, wintypes.LPCWSTR,
        wintypes.DWORD, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int,
        wintypes.HWND, wintypes.HMENU, wintypes.HINSTANCE, wintypes.LPVOID]
    user32.CreateWindowExW.restype = wintypes.HWND
    user32.DestroyWindow.argtypes = [wintypes.HWND]
    user32.IsWindowVisible.argtypes = [wintypes.HWND]
    for index, title in enumerate(("", "VM Україна 世界 🙂", "X" * 4096)):
        handle = user32.CreateWindowExW(0, "STATIC", title, 0, 0, 0, 1, 1, None, None, None, None)
        assert handle and not user32.IsWindowVisible(handle)
        try:
            cell = FOUNDATION + f'''external(c,"ocw_window_title") status title(usize window,out own ptr byte data,out usize length);
ptr byte data; usize length; status got=title({handle},out data,out length);
if got.ok {{ io.println(view(data,length)); release(data); }} got.ok'''
            check(f"hidden-window-title-{index}", ["eval", cell], title + "\ntrue\n")
        finally:
            assert user32.DestroyWindow(handle)
    (output / "cases.json").write_text(json.dumps(rows, indent=2, ensure_ascii=False), encoding="utf-8")
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--base-project", type=Path, default=ROOT / "build-output/z28/platform/openc.project.json")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--component-probe", action="store_true", help="Explicit isolated leaf harness; never used by default qualification")
    parser.add_argument("--skip-build", action="store_true")
    args = parser.parse_args()
    output = args.output.resolve()
    if not args.component_probe:
        compiler=args.compiler.resolve(strict=True)
        digest=hashlib.sha256(compiler.read_bytes()).hexdigest()
        output.mkdir(parents=True,exist_ok=False)
        rows=public_module_checks(compiler,output)
        required, abi, gaps = public_windows_inventory(rows)
        same=hashlib.sha256(compiler.read_bytes()).hexdigest()==digest
        report={"schema":"openc.sh28.windows.public_parity.v2","status":"PASS" if not gaps and same else "FAIL",
            "same_binary":same,"sha256":digest,"executable_bytes":compiler.stat().st_size,
            "complete_windows_api_coverage":not gaps,"coverage_gaps":gaps,
            "windows_public_api_inventory":required,"runtime_abi_inventory":abi,
            "passed":sum(row["passed"] for row in rows),"total":len(rows),"message_box_private_desktop":True,
            "scope":"all eleven friendly public functions; actual embedded module graphs; paired native/VM plus cross-cell ownership/reset",
            "cases":rows}
        (output/"result.json").write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
        print(json.dumps({k:v for k,v in report.items() if k not in ("cases","runtime_abi_inventory")},indent=2),flush=True)
        return 0 if report["status"]=="PASS" else 1
    output.mkdir(parents=True, exist_ok=False)
    exe = output / "eval-windows.exe"
    if not args.skip_build:
        exe = build(args.compiler.resolve(), output, args.base_project.resolve())
    temporary = Path(tempfile.mkdtemp(prefix="sh28-vm-windows-alone-")).resolve()
    assert temporary.parent == Path(tempfile.gettempdir()).resolve()
    assert temporary.name.startswith("sh28-vm-windows-alone-")
    copied = temporary / "openc.exe"
    try:
        shutil.copyfile(exe, copied)
        rows = checks(copied, temporary, output)
        assert [p.name for p in temporary.iterdir()] == ["openc.exe"]
    finally:
        # Windows can briefly retain an image mapping after process exit.
        # Remove only our known file, then the empty directory; never recurse.
        for attempt in range(20):
            try:
                copied.unlink(missing_ok=True)
                temporary.rmdir()
                break
            except PermissionError:
                if attempt == 19:
                    raise
                time.sleep(.1)
    report = dict(status="PASS" if all(row["passed"] for row in rows) else "FAIL",
                  passed=sum(row["passed"] for row in rows), total=len(rows),
                  executable_bytes=exe.stat().st_size, sha256=hashlib.sha256(exe.read_bytes()).hexdigest(),
                  copied_alone=True, message_box_executed=False,
                  scope="10 runtime aliases; public module import loading is evaluator integration")
    (output / "result.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2), flush=True)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
