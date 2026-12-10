"""Exercise public Unicode line input through dedicated hidden Windows consoles."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time

from verify_sh37_programs import project, command

SOURCE = '''import system.io;
import system.file;
import system.text;
import system.process;
i32 main() {
text first; status first_read = io.read_line(out first); if !first_read.ok { return 1; }
text second; status second_read = io.read_line(out second); if !second_read.ok { return 2; }
text third; status third_read = io.read_line(out third); if !third_read.ok { return 3; }
text value = text.concat(text.concat(first, "\\n"), text.concat(text.concat(second, "\\n"), third));
status written = file.write_text("console-result.txt", value); if !written.ok { return 4; }
return 0;
}
'''


class KeyEvent(ctypes.Structure):
    _fields_ = [('down', wintypes.BOOL), ('repeat', wintypes.WORD), ('key', wintypes.WORD),
                ('scan', wintypes.WORD), ('character', wintypes.WCHAR), ('control', wintypes.DWORD)]


class EventData(ctypes.Union):
    _fields_ = [('key', KeyEvent), ('padding', ctypes.c_byte * 16)]


class InputRecord(ctypes.Structure):
    _fields_ = [('kind', wintypes.WORD), ('event', EventData)]


def input_to_owned_console(process, value):
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    kernel.AttachConsole.argtypes = [wintypes.DWORD]
    kernel.AttachConsole.restype = wintypes.BOOL
    kernel.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, ctypes.c_void_p,
                                 wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
    kernel.CreateFileW.restype = wintypes.HANDLE
    kernel.WriteConsoleInputW.argtypes = [wintypes.HANDLE, ctypes.POINTER(InputRecord), wintypes.DWORD, ctypes.POINTER(wintypes.DWORD)]
    kernel.WriteConsoleInputW.restype = wintypes.BOOL
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    deadline = time.monotonic()+5
    handle = None
    kernel.FreeConsole()
    try:
        while not kernel.AttachConsole(process.pid):
            if process.poll() is not None or time.monotonic() > deadline:
                raise OSError(ctypes.get_last_error(), 'cannot attach owned hidden test console')
            time.sleep(.01)
        handle = kernel.CreateFileW('CONIN$', 0xC0000000, 3, None, 3, 0, None)
        if handle == ctypes.c_void_p(-1).value:
            raise OSError(ctypes.get_last_error(), 'cannot open owned console input')
        encoded = value.encode('utf-16-le')
        units = [int.from_bytes(encoded[index:index+2], 'little') for index in range(0, len(encoded), 2)]
        records = (InputRecord * (len(units)*2))()
        for index, unit in enumerate(units):
            for offset, down in ((0, True), (1, False)):
                record = records[index*2+offset]
                record.kind = 1
                record.event.key = KeyEvent(down, 1, 13 if unit == 13 else 0, 0, chr(unit), 0)
        written = wintypes.DWORD()
        if not kernel.WriteConsoleInputW(handle, records, len(records), ctypes.byref(written)) or written.value != len(records):
            raise OSError(ctypes.get_last_error(), 'owned console input was not written completely')
    finally:
        if handle is not None and handle != ctypes.c_void_p(-1).value:
            kernel.CloseHandle(handle)
        kernel.FreeConsole()


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    report = {'status': 'FAIL', 'sha256': digest, 'cases': [], 'visible_windows': False,
              'input_target': 'new hidden console belonging only to each test process'}
    try:
        for mode in ('native', 'script'):
            directory = output/mode
            directory.mkdir()
            source = directory/'main.p'
            source.write_text(SOURCE+('\nprocess.exit(main());\n' if mode == 'script' else ''), encoding='utf-8')
            manifest = project(directory, source, False)
            row = {'mode': mode}
            report['cases'].append(row)
            if mode == 'native':
                binary = directory/'program.exe'
                built, _ = command([executable, 'build', '--project='+str(manifest), '--output='+str(binary), '--no-cache'])
                row['build'] = {'exit': built.returncode, 'stderr': built.stderr.decode('utf-8', 'replace')}
                assert built.returncode == 0, row
                arguments = [str(binary)]
            else:
                arguments = [str(executable), 'script', str(source)]
            startup = subprocess.STARTUPINFO()
            startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
            startup.wShowWindow = subprocess.SW_HIDE
            helper = subprocess.Popen([sys.executable, '-c', 'import subprocess,sys; raise SystemExit(subprocess.call(sys.argv[1:]))', *arguments],
                cwd=directory, creationflags=subprocess.CREATE_NEW_CONSOLE, startupinfo=startup)
            try:
                input_to_owned_console(helper, 'Ada 世界🙂\r\rlast\r')
                row['exit'] = helper.wait(timeout=20)
                result = directory/'console-result.txt'
                row['result'] = result.read_text(encoding='utf-8') if result.exists() else None
                assert row['exit'] == 0 and row['result'] == 'Ada 世界🙂\n\nlast', row
                row['status'] = 'PASS'
            finally:
                if helper.poll() is None:
                    subprocess.run(['taskkill', '/PID', str(helper.pid), '/T', '/F'], capture_output=True,
                                   creationflags=subprocess.CREATE_NO_WINDOW, timeout=10)
                    helper.wait(timeout=10)
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == digest
        report['status'] = 'PASS'
    except Exception as error:
        report['error'] = str(error)
        raise
    finally:
        (output/'report.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = verify(args.executable.resolve(strict=True), args.output.resolve())
    print(json.dumps({'status': result['status'], 'cases': len(result['cases'])}))
